import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:eventpro/features/whatsapp/onboarding/data/whatsapp_onboarding_client.dart';
import 'package:eventpro/features/whatsapp/onboarding/loopback_signup_launcher.dart';
import 'package:eventpro/features/whatsapp/onboarding/models/whatsapp_onboarding_state.dart';
import 'package:eventpro/features/whatsapp/onboarding/models/whatsapp_signup_config.dart';
import 'package:eventpro/features/whatsapp/onboarding/models/whatsapp_signup_result.dart';
import 'package:eventpro/features/whatsapp/onboarding/models/whatsapp_signup_state.dart';
import 'package:eventpro/features/whatsapp/onboarding/whatsapp_embedded_signup_flow.dart';
import 'package:eventpro/features/whatsapp/onboarding/whatsapp_onboarding_controller.dart';
import 'package:eventpro/features/whatsapp/onboarding/whatsapp_registration_guard.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// D1.3 — ponta a ponta do retorno: página estática → loopback → fluxo → tela.
///
/// Reproduz **exatamente** o corpo que a página hospedada envia
/// (`POST /callback` com `state`, `code` e `sessionInfo`) e prova que o
/// aplicativo só avança com origem, `state` e sessão válidos.
///
/// Rede: somente `127.0.0.1`. Meta e Supabase são dublês.
const _origin = 'https://signup.exemplo.test';
const _wabaId = '1804723044302346';
const _phoneNumberId = '1287165577816965';

const _config = WhatsAppSignupConfig(
  appId: '1061129130067263',
  configId: '1122334455667788',
  returnPageUrl: 'https://signup.exemplo.test/whatsapp/callback',
);

String _sessionJson({bool isOnBizApp = true}) => jsonEncode({
  'waba_id': _wabaId,
  'phone_number_id': _phoneNumberId,
  'is_on_biz_app': isOnBizApp,
  'is_embedded_signup': true,
});

class _Harness {
  _Harness() {
    launcher = LoopbackSignupLauncher(
      openBrowser: (url) async {
        if (!opened.isCompleted) opened.complete(url);
      },
      allowedRelayOrigin: _origin,
    );
  }

  final Completer<Uri> opened = Completer<Uri>();
  http.Client? _httpClient;
  late final LoopbackSignupLauncher launcher;
  int serverCalls = 0;

  WhatsAppOnboardingController controller() => WhatsAppOnboardingController(
    flow: WhatsAppEmbeddedSignupFlow(config: _config),
    launcher: launcher,
    client: WhatsAppOnboardingClient(
      httpClient:
          _httpClient ??
          MockClient((_) async {
            serverCalls++;
            return http.Response(
              jsonEncode({
                'ok': true,
                'dryRun': true,
                'steps': [
                  {'stage': 'exchange', 'ok': true},
                ],
              }),
              200,
            );
          }),
      endpoint: 'https://projeto.supabase.co/functions/v1/whatsapp-onboarding',
      apiKey: 'chave-de-teste',
    ),
    guard: const WhatsAppRegistrationGuard(buildAllowsRegistration: false),
    onStateChanged: (_) {},
  );
}

Future<HttpClientResponse> _relay(
  int port,
  Map<String, String> body, {
  String origin = _origin,
}) async {
  final client = HttpClient();
  try {
    final request = await client.postUrl(
      Uri.parse('http://127.0.0.1:$port/callback'),
    );
    request.headers.set('origin', origin);
    // A página usa text/plain de propósito: evita preflight.
    request.headers.contentType = ContentType(
      'text',
      'plain',
      charset: 'utf-8',
    );
    request.write(jsonEncode(body));
    return await request.close();
  } finally {
    client.close(force: true);
  }
}

void main() {
  group('D1.3 — retorno da página estática', () {
    test('abre a página HTTPS com state e porta do loopback', () async {
      final harness = _Harness();
      final controller = harness.controller();
      final running = controller.start();

      final opened = await harness.opened.future;
      final port = harness.launcher.debugPort!;

      // B2/B3: o navegador abre a página estática, não facebook.com.
      expect(opened.host, 'signup.exemplo.test');
      expect(opened.queryParameters['app_id'], _config.appId);
      expect(opened.queryParameters['config_id'], _config.configId);
      expect(opened.queryParameters['loopback_port'], '$port');

      final state = opened.queryParameters['state']!;
      final decoded = WhatsAppSignupState.tryDecode(state)!;
      expect(decoded.loopbackPort, port);

      final response = await _relay(port, {
        'state': state,
        'code': 'code-1',
        'sessionInfo': _sessionJson(),
      });
      expect(response.statusCode, HttpStatus.ok);
      await running;

      expect(controller.state.phase, WhatsAppOnboardingPhase.readyToSubmit);
      expect(controller.state.sessionInfo?.wabaId, _wabaId);
      expect(controller.state.sessionInfo?.phoneNumberId, _phoneNumberId);
    });

    test('relay de origem estranha não conclui; o legítimo conclui', () async {
      final harness = _Harness();
      final controller = harness.controller();
      final running = controller.start();

      final opened = await harness.opened.future;
      final port = harness.launcher.debugPort!;
      final state = opened.queryParameters['state']!;

      // Página hospedada em outro domínio não fala com o loopback.
      final forged = await _relay(port, {
        'state': state,
        'code': 'code-atacante',
        'sessionInfo': _sessionJson(),
      }, origin: 'https://evil.test');
      expect(forged.statusCode, HttpStatus.forbidden);

      final legit = await _relay(port, {
        'state': state,
        'code': 'code-real',
        'sessionInfo': _sessionJson(),
      });
      expect(legit.statusCode, HttpStatus.ok);
      await running;

      expect(controller.state.phase, WhatsAppOnboardingPhase.readyToSubmit);
    });

    test('state de outra tentativa não conclui', () async {
      final harness = _Harness();
      final controller = harness.controller();
      final running = controller.start();

      final opened = await harness.opened.future;
      final port = harness.launcher.debugPort!;
      final state = opened.queryParameters['state']!;

      final forged = await _relay(port, {
        'state': WhatsAppSignupState(
          nonce: 'zyxwvutsrqponmlkjihgfedcba987654',
          loopbackPort: port,
        ).encode(),
        'code': 'code-atacante',
        'sessionInfo': _sessionJson(),
      });
      expect(forged.statusCode, HttpStatus.badRequest);

      await _relay(port, {
        'state': state,
        'code': 'code-real',
        'sessionInfo': _sessionJson(),
      });
      await running;
      expect(controller.state.phase, WhatsAppOnboardingPhase.readyToSubmit);
    });

    test('retorno sem session_info não chama o servidor', () async {
      final harness = _Harness();
      final controller = harness.controller();
      final running = controller.start();

      final opened = await harness.opened.future;
      final port = harness.launcher.debugPort!;

      await _relay(port, {
        'state': opened.queryParameters['state']!,
        'code': 'code-1',
        'sessionInfo': '',
      });
      await running;

      expect(controller.state.phase, WhatsAppOnboardingPhase.failed);
      expect(controller.state.failure, WhatsAppSignupFailure.invalidSession);
      expect(harness.serverCalls, 0);
    });

    test('cancelamento na página vira falha explícita, não sucesso', () async {
      final harness = _Harness();
      final controller = harness.controller();
      final running = controller.start();

      final opened = await harness.opened.future;
      final port = harness.launcher.debugPort!;

      await _relay(port, {
        'state': opened.queryParameters['state']!,
        'error': 'user_cancelled',
        'errorDescription': 'Usuário fechou a janela',
      });
      await running;

      expect(controller.state.phase, WhatsAppOnboardingPhase.failed);
      expect(controller.state.failure, WhatsAppSignupFailure.missingCode);
      expect(harness.serverCalls, 0);
    });

    test('número fora do Business App para antes do servidor', () async {
      final harness = _Harness();
      final controller = harness.controller();
      final running = controller.start();

      final opened = await harness.opened.future;
      final port = harness.launcher.debugPort!;

      await _relay(port, {
        'state': opened.queryParameters['state']!,
        'code': 'code-1',
        'sessionInfo': _sessionJson(isOnBizApp: false),
      });
      await running;

      expect(controller.state.failure, WhatsAppSignupFailure.notOnBusinessApp);
      expect(harness.serverCalls, 0);
    });
  });
}
