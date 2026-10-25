import 'dart:convert';

import 'package:eventpro/features/whatsapp/onboarding/data/whatsapp_onboarding_client.dart';
import 'package:eventpro/features/whatsapp/onboarding/models/whatsapp_onboarding_state.dart';
import 'package:eventpro/features/whatsapp/onboarding/models/whatsapp_signup_config.dart';
import 'package:eventpro/features/whatsapp/onboarding/models/whatsapp_signup_result.dart';
import 'package:eventpro/features/whatsapp/onboarding/whatsapp_embedded_signup_flow.dart';
import 'package:eventpro/features/whatsapp/onboarding/whatsapp_onboarding_controller.dart';
import 'package:eventpro/features/whatsapp/onboarding/whatsapp_registration_guard.dart';
import 'package:eventpro/features/whatsapp/onboarding/whatsapp_signup_launcher.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _config = WhatsAppSignupConfig(
  appId: '1061129130067263',
  configId: '1122334455667788',
);
const _phoneNumberId = '1287165577816965';
const _wabaId = '1804723044302346';

String _sessionJson({bool isOnBizApp = true}) => jsonEncode({
  'waba_id': _wabaId,
  'phone_number_id': _phoneNumberId,
  'business_id': '2272243830260561',
  'is_on_biz_app': isOnBizApp,
});

/// Launcher que atrasa antes de responder, para exercitar a expiração.
class _SlowLauncher implements WhatsAppSignupLauncher {
  _SlowLauncher(this._onLaunch);

  final void Function() _onLaunch;

  @override
  Future<int?> prepare() async => 54321;

  @override
  Future<WhatsAppSignupCallback> launch(Uri url) async {
    final state = url.queryParameters['state']!;
    _onLaunch();
    return WhatsAppSignupCallback(
      state: state,
      code: 'code-tardio',
      rawSessionInfo: _sessionJson(),
    );
  }

  @override
  Future<void> dispose() async {}
}

/// Launcher falso: devolve o retorno que o teste quiser.
class _FakeLauncher implements WhatsAppSignupLauncher {
  _FakeLauncher(this._callback) : _error = null;

  _FakeLauncher.throwing(Object error)
    : _callback = null,
      _error = error;

  final WhatsAppSignupCallback? _callback;
  final Object? _error;

  Uri? lastUrl;
  int disposeCalls = 0;

  @override
  Future<int?> prepare() async => 54321;

  @override
  Future<WhatsAppSignupCallback> launch(Uri authorizationUrl) async {
    lastUrl = authorizationUrl;
    if (_error case final Object error) throw error;
    return _callback!;
  }

  @override
  Future<void> dispose() async {
    disposeCalls++;
  }
}

/// Launcher que responde com `state` correto já conhecido.
class _EchoStateLauncher implements WhatsAppSignupLauncher {
  int disposeCalls = 0;

  _EchoStateLauncher({
    this.code,
    String? sessionInfo,
  }) : sessionInfo = sessionInfo ?? _sessionJson();

  final String? code;
  final String sessionInfo;

  @override
  Future<int?> prepare() async => 54321;

  @override
  Future<WhatsAppSignupCallback> launch(Uri url) async {
    return WhatsAppSignupCallback(
      state: url.queryParameters['state']!,
      code: code,
      rawSessionInfo: sessionInfo,
    );
  }

  @override
  Future<void> dispose() async {
    disposeCalls++;
  }
}

WhatsAppOnboardingController _controller({
  required WhatsAppSignupLauncher launcher,
  WhatsAppRegistrationGuard? guard,
  http.Client? httpClient,
  void Function(WhatsAppOnboardingState)? onState,
}) {
  return WhatsAppOnboardingController(
    flow: WhatsAppEmbeddedSignupFlow(config: _config),
    launcher: launcher,
    client: WhatsAppOnboardingClient(
      httpClient: httpClient ??
          MockClient((_) async => http.Response(jsonEncode({
                'ok': true,
                'dryRun': true,
                'steps': [
                  {'stage': 'exchange', 'ok': true},
                  {'stage': 'register', 'ok': true},
                ],
              }), 200)),
      endpoint: 'https://projeto.supabase.co/functions/v1/whatsapp-onboarding',
      apiKey: 'chave-de-teste',
    ),
    guard: guard ??
        const WhatsAppRegistrationGuard(buildAllowsRegistration: false),
    onStateChanged: onState ?? (_) {},
  );
}

void main() {
  group('D1.2 — cancelamento e erro', () {
    test('cancelamento no diálogo não vira sucesso', () async {
      final controller = _controller(
        launcher: _FakeLauncher(
          const WhatsAppSignupCallback(
            state: '',
            code: null,
            rawSessionInfo: '',
            error: 'access_denied',
          ),
        ),
      );
      await controller.start();

      expect(controller.state.phase, WhatsAppOnboardingPhase.failed);
      expect(controller.state.failure, WhatsAppSignupFailure.missingCode);
    });

    test('timeout do launcher deixa o fluxo em failed', () async {
      final controller = _controller(
        launcher: _FakeLauncher.throwing(const WhatsAppSignupTimeout()),
      );
      await controller.start();

      expect(controller.state.phase, WhatsAppOnboardingPhase.failed);
    });

    test('erro ao abrir navegador não deixa a tela travada', () async {
      final controller = _controller(
        launcher: _FakeLauncher.throwing(
          const WhatsAppSignupLaunchError('browser_unavailable'),
        ),
      );
      await controller.start();

      expect(controller.state.phase, WhatsAppOnboardingPhase.failed);
      expect(controller.state.isBusy, isFalse);
    });
  });

  group('D1.2 — state/CSRF e expiração', () {
    test('state forjado é recusado', () async {
      final controller = _controller(
        launcher: _FakeLauncher(
          WhatsAppSignupCallback(
            state: 'state-forjado',
            code: 'code-1',
            rawSessionInfo: _sessionJson(),
          ),
        ),
      );
      await controller.start();

      expect(controller.state.failure, WhatsAppSignupFailure.invalidState);
      expect(controller.state.phase, WhatsAppOnboardingPhase.failed);
    });

    test('sem tentativa ativa, callback avulso é recusado', () {
      final controller = _controller(
        launcher: _EchoStateLauncher(code: 'code-1'),
      );
      controller.applyCallback(
        returnedState: 'qualquer',
        code: 'code-1',
        rawSessionInfo: _sessionJson(),
      );
      expect(controller.state.failure, WhatsAppSignupFailure.invalidState);
    });

    test('tentativa expirada é recusada mesmo com state correto', () async {
      var now = DateTime(2026, 10, 25, 10);
      // O launcher simula o usuário demorando 20 min: a tentativa nasce num
      // instante e o retorno chega depois do limite de 15 min.
      final slowLauncher = _SlowLauncher(() => now = now.add(const Duration(minutes: 20)));
      final controller = WhatsAppOnboardingController(
        flow: WhatsAppEmbeddedSignupFlow(config: _config, now: () => now),
        launcher: slowLauncher,
        client: WhatsAppOnboardingClient(
          httpClient: MockClient((_) async => http.Response('{}', 200)),
          endpoint: 'https://x/y',
          apiKey: 'k',
        ),
        guard: const WhatsAppRegistrationGuard(buildAllowsRegistration: false),
        onStateChanged: (_) {},
      );
      await controller.start();

      expect(controller.state.failure, WhatsAppSignupFailure.invalidState);
    });
  });

  group('D1.2 — retorno da Meta', () {
    test('retorno válido leva a readyToSubmit com os ativos', () async {
      final controller = _controller(
        launcher: _EchoStateLauncher(code: 'code-1'),
      );
      await controller.start();

      expect(controller.state.phase, WhatsAppOnboardingPhase.readyToSubmit);
      expect(controller.state.sessionInfo?.wabaId, _wabaId);
      expect(controller.state.sessionInfo?.phoneNumberId, _phoneNumberId);
      expect(controller.state.canRequestPlan, isTrue);
    });

    test('número fora do Business App é recusado antes do servidor', () async {
      var serverCalls = 0;
      final controller = _controller(
        launcher: _EchoStateLauncher(
          code: 'code-1',
          sessionInfo: _sessionJson(isOnBizApp: false),
        ),
        httpClient: MockClient((_) async {
          serverCalls++;
          return http.Response('{}', 200);
        }),
      );
      await controller.start();

      expect(
        controller.state.failure,
        WhatsAppSignupFailure.notOnBusinessApp,
      );
      expect(serverCalls, 0);
    });

    test('sessionInfo truncado não chama o servidor', () async {
      var serverCalls = 0;
      final controller = _controller(
        launcher: _EchoStateLauncher(code: 'code-1', sessionInfo: '{"waba'),
        httpClient: MockClient((_) async {
          serverCalls++;
          return http.Response('{}', 200);
        }),
      );
      await controller.start();

      expect(controller.state.failure, WhatsAppSignupFailure.invalidSession);
      expect(serverCalls, 0);
    });

    test('plano sem confirm não pede registro e mostra as etapas', () async {
      Map<String, dynamic>? sentBody;
      final controller = _controller(
        launcher: _EchoStateLauncher(code: 'code-1'),
        httpClient: MockClient((request) async {
          sentBody = jsonDecode(request.body) as Map<String, dynamic>;
          return http.Response(
            jsonEncode({
              'ok': true,
              'dryRun': true,
              'steps': [
                {'stage': 'exchange', 'ok': true, 'message': 'planejado'},
                {'stage': 'subscribe', 'ok': true},
              ],
            }),
            200,
          );
        }),
      );
      await controller.start();
      await controller.requestPlan(pin: '123456');

      expect(controller.state.phase, WhatsAppOnboardingPhase.planReady);
      expect(controller.state.plan, hasLength(2));
      expect(sentBody!.containsKey('confirm'), isFalse);
      expect(sentBody!['wabaId'], _wabaId);
      expect(sentBody!['pin'], '123456');
    });

    test('servidor indisponível retorna código e não trava a tela', () async {
      final controller = _controller(
        launcher: _EchoStateLauncher(code: 'code-1'),
        httpClient: MockClient((_) async => http.Response('{}', 503)),
      );
      await controller.start();
      await controller.requestPlan(pin: '123456');

      expect(controller.state.phase, WhatsAppOnboardingPhase.failed);
      expect(controller.state.isBusy, isFalse);
    });
  });

  group('D1.2 — proteção contra registro acidental', () {
    test('build sem a flag nunca registra, mesmo com confirmação correta',
        () async {
      var serverCalls = 0;
      final controller = _controller(
        launcher: _EchoStateLauncher(code: 'code-1'),
        httpClient: MockClient((_) async {
          serverCalls++;
          return http.Response('{}', 200);
        }),
      );
      await controller.start();

      final registered = await controller.registerRealtime(
        typedConfirmation: WhatsAppRegistrationGuard.requiredConfirmation,
        pin: '123456',
      );

      expect(registered, isFalse);
      expect(serverCalls, 0);
      expect(controller.state.registrationRejection, 'build_flag_off');
    });

    test('com a flag, confirmação errada ainda bloqueia', () async {
      var serverCalls = 0;
      final controller = _controller(
        launcher: _EchoStateLauncher(code: 'code-1'),
        guard: const WhatsAppRegistrationGuard(
          buildAllowsRegistration: true,
          expectedPhoneNumberId: _phoneNumberId,
        ),
        httpClient: MockClient((_) async {
          serverCalls++;
          return http.Response('{}', 200);
        }),
      );
      await controller.start();

      final registered = await controller.registerRealtime(
        typedConfirmation: 'registrar',
        pin: '123456',
      );

      expect(registered, isFalse);
      expect(serverCalls, 0);
      expect(controller.state.registrationRejection, 'confirmation_mismatch');
    });

    test('com a flag, número diferente do esperado bloqueia', () async {
      var serverCalls = 0;
      final controller = _controller(
        launcher: _EchoStateLauncher(code: 'code-1'),
        guard: const WhatsAppRegistrationGuard(
          buildAllowsRegistration: true,
          expectedPhoneNumberId: '999999999999999',
        ),
        httpClient: MockClient((_) async {
          serverCalls++;
          return http.Response('{}', 200);
        }),
      );
      await controller.start();

      final registered = await controller.registerRealtime(
        typedConfirmation: WhatsAppRegistrationGuard.requiredConfirmation,
        pin: '123456',
      );

      expect(registered, isFalse);
      expect(serverCalls, 0);
      expect(controller.state.registrationRejection, 'phone_number_mismatch');
    });

    test('as três travas juntas liberam e enviam confirm=REGISTER', () async {
      Map<String, dynamic>? sentBody;
      final controller = _controller(
        launcher: _EchoStateLauncher(code: 'code-1'),
        guard: const WhatsAppRegistrationGuard(
          buildAllowsRegistration: true,
          expectedPhoneNumberId: _phoneNumberId,
        ),
        httpClient: MockClient((request) async {
          sentBody = jsonDecode(request.body) as Map<String, dynamic>;
          return http.Response(
            jsonEncode({
              'ok': true,
              'dryRun': false,
              'steps': [
                {'stage': 'register', 'ok': true},
              ],
            }),
            200,
          );
        }),
      );
      await controller.start();
      controller.updateConfirmation(
        WhatsAppRegistrationGuard.requiredConfirmation,
      );
      expect(controller.state.canRegisterRealtime, isTrue);

      final registered = await controller.registerRealtime(
        typedConfirmation: WhatsAppRegistrationGuard.requiredConfirmation,
        pin: '123456',
      );

      expect(registered, isTrue);
      expect(sentBody!['confirm'], 'REGISTER');
    });

    test('reset descarta a tentativa e limpa o estado', () async {
      final launcher = _EchoStateLauncher(code: 'code-1');
      final controller = _controller(launcher: launcher);
      await controller.start();

      await controller.reset();

      expect(controller.state.phase, WhatsAppOnboardingPhase.idle);
      expect(controller.state.sessionInfo, isNull);
      expect(launcher.disposeCalls, 1);
    });
  });
}
