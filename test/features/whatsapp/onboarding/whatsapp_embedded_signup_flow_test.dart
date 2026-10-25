import 'dart:convert';

import 'package:eventpro/features/whatsapp/onboarding/models/whatsapp_signup_config.dart';
import 'package:eventpro/features/whatsapp/onboarding/models/whatsapp_signup_result.dart';
import 'package:eventpro/features/whatsapp/onboarding/models/whatsapp_signup_session_info.dart';
import 'package:eventpro/features/whatsapp/onboarding/models/whatsapp_signup_state.dart';
import 'package:eventpro/features/whatsapp/onboarding/whatsapp_embedded_signup_flow.dart';
import 'package:flutter_test/flutter_test.dart';

const _config = WhatsAppSignupConfig(
  appId: '1061129130067263',
  configId: '1122334455667788',
);

String _sessionJson({
  bool isOnBizApp = true,
  String wabaId = '1804723044302346',
  String phoneNumberId = '1287165577816965',
}) {
  return jsonEncode({
    'waba_id': wabaId,
    'phone_number_id': phoneNumberId,
    'business_id': '2272243830260561',
    'is_on_biz_app': isOnBizApp,
    'is_embedded_signup': true,
  });
}

class _Clock {
  _Clock(this.now);
  DateTime now;
  DateTime call() => now;
}

void main() {
  group('D1.2 — WhatsAppSignupConfig', () {
    test('só está pronta com appId e configId', () {
      expect(_config.isReady, isTrue);
      const empty = WhatsAppSignupConfig(appId: '', configId: '');
      expect(empty.isReady, isFalse);
    });

    test('URL de autorização leva os parâmetros que a Meta exige', () {
      final url = _config.authorizationUrl(state: 'abc123');
      final params = url.queryParameters;

      expect(url.host, 'www.facebook.com');
      expect(url.path, '/dialog/oauth');
      expect(params['client_id'], '1061129130067263');
      expect(params['config_id'], '1122334455667788');
      expect(params['response_type'], 'code');
      expect(params['override_default_response_type'], 'true');
      expect(params['state'], 'abc123');

      final extras = jsonDecode(params['extras']!) as Map<String, dynamic>;
      expect(
        extras['featureType'],
        WhatsAppSignupConfig.coexistenceFeatureType,
      );
      expect(extras['sessionInfoVersion'], '3');
    });

    test('não embute redirect_uri vazio', () {
      final url = _config.authorizationUrl(state: 's');
      expect(url.queryParameters.containsKey('redirect_uri'), isFalse);
    });

    test('embute redirect_uri quando configurado', () {
      const withRedirect = WhatsAppSignupConfig(
        appId: '1061129130067263',
        configId: '1122334455667788',
        redirectUri: 'https://exemplo.test/whatsapp/signup-callback',
      );
      final url = withRedirect.authorizationUrl(state: 's');
      expect(
        url.queryParameters['redirect_uri'],
        'https://exemplo.test/whatsapp/signup-callback',
      );
    });

    test('a página de retorno serve como redirect_uri quando não há explícito', () {
      const onlyPage = WhatsAppSignupConfig(
        appId: '1061129130067263',
        configId: '1122334455667788',
        returnPageUrl: 'https://signup.exemplo.test/',
      );

      expect(onlyPage.effectiveRedirectUri, 'https://signup.exemplo.test/');
      expect(
        onlyPage.authorizationUrl(state: 's').queryParameters['redirect_uri'],
        'https://signup.exemplo.test/',
      );
      // Uma única URL registrada no App Dashboard. Sem query: a Meta anexa
      // `?code=...` e uma query pré-existente geraria URL inválida.
      expect(
        onlyPage.returnPageUri(state: 's').queryParameters['redirect_uri'],
        'https://signup.exemplo.test/',
      );
    });

    test('redirect_uri explícito tem precedência sobre a página', () {
      const both = WhatsAppSignupConfig(
        appId: '1061129130067263',
        configId: '1122334455667788',
        redirectUri: 'https://exemplo.test/cb',
        returnPageUrl: 'https://signup.exemplo.test/',
      );
      expect(both.effectiveRedirectUri, 'https://exemplo.test/cb');
    });
  });

  group('D1.2 — WhatsAppSignupSessionInfo', () {
    test('interpreta o payload v3 em snake_case', () {
      final info = WhatsAppSignupSessionInfo.tryParse(_sessionJson())!;
      expect(info.wabaId, '1804723044302346');
      expect(info.phoneNumberId, '1287165577816965');
      expect(info.businessId, '2272243830260561');
      expect(info.isOnBizApp, isTrue);
      expect(info.isComplete, isTrue);
    });

    test('interpreta camelCase e ids numéricos', () {
      final info = WhatsAppSignupSessionInfo.tryParse(
        jsonEncode({
          'wabaId': 1804723044302346,
          'phoneNumberId': 1287165577816965,
          'isOnBizApp': true,
        }),
      )!;
      expect(info.wabaId, '1804723044302346');
      expect(info.phoneNumberId, '1287165577816965');
    });

    test('aceita payload aninhado em data', () {
      final info = WhatsAppSignupSessionInfo.tryParse(
        jsonEncode({
          'type': 'WA_EMBEDDED_SIGNUP',
          'data': jsonDecode(_sessionJson()),
        }),
      )!;
      expect(info.wabaId, '1804723044302346');
    });

    test('recusa JSON inválido, truncado ou sem ids numéricos', () {
      expect(WhatsAppSignupSessionInfo.tryParse(''), isNull);
      expect(WhatsAppSignupSessionInfo.tryParse('{"waba_id":'), isNull);
      expect(WhatsAppSignupSessionInfo.tryParse('[]'), isNull);
      expect(
        WhatsAppSignupSessionInfo.tryParse(
          jsonEncode({'waba_id': 'abc', 'phone_number_id': 'x'}),
        ),
        isNull,
      );
      expect(
        WhatsAppSignupSessionInfo.tryParse(
          jsonEncode({'phone_number_id': '1287165577816965'}),
        ),
        isNull,
      );
    });
  });

  group('D1.2 — WhatsAppEmbeddedSignupFlow', () {
    late _Clock clock;
    late WhatsAppEmbeddedSignupFlow flow;

    setUp(() {
      clock = _Clock(DateTime(2026, 10, 25, 10));
      flow = WhatsAppEmbeddedSignupFlow(config: _config, now: clock.call);
    });

    test('begin gera nonce imprevisível de 32 caracteres dentro do state', () {
      final first = flow.begin();
      final second = flow.begin();

      final firstState = WhatsAppSignupState.tryDecode(first.state)!;
      expect(
        firstState.nonce,
        hasLength(WhatsAppEmbeddedSignupFlow.stateLength),
      );
      expect(
        firstState.nonce,
        isNot(WhatsAppSignupState.tryDecode(second.state)!.nonce),
      );
      expect(first.authorizationUrl.queryParameters['state'], first.state);
    });

    test('begin sem porta mantém o caminho por redirect', () {
      final attempt = flow.begin();
      expect(attempt.hasLoopbackPort, isFalse);
      expect(attempt.launchUrl, attempt.authorizationUrl);
      expect(attempt.launchUrl.host, 'www.facebook.com');
    });

    test('begin com porta usa a página estática e codifica a porta', () {
      const config = WhatsAppSignupConfig(
        appId: '1061129130067263',
        configId: '1122334455667788',
        returnPageUrl: 'https://signup.exemplo.test/whatsapp/callback',
      );
      final flowWithPage = WhatsAppEmbeddedSignupFlow(config: config);
      final attempt = flowWithPage.begin(loopbackPort: 51234);

      expect(attempt.hasLoopbackPort, isTrue);
      expect(WhatsAppSignupState.tryDecode(attempt.state)!.loopbackPort, 51234);
      // O navegador abre a página estática, que é quem roda o JS SDK.
      expect(attempt.launchUrl.host, 'signup.exemplo.test');
      expect(attempt.launchUrl.queryParameters['app_id'], config.appId);
      expect(attempt.launchUrl.queryParameters['config_id'], config.configId);
      expect(attempt.launchUrl.queryParameters['state'], attempt.state);
      expect(attempt.launchUrl.queryParameters['loopback_port'], '51234');
      // Coexistence precisa viajar para a página: sem este valor o diálogo
      // não é a variação do Business App.
      expect(
        attempt.launchUrl.queryParameters['feature_type'],
        WhatsAppSignupConfig.coexistenceFeatureType,
      );
      expect(attempt.launchUrl.queryParameters['session_info_version'], '3');
      // Nada secreto na URL que o navegador vê.
      expect(attempt.launchUrl.toString(), isNot(contains('secret')));
      expect(attempt.launchUrl.toString(), isNot(contains('token')));
    });

    test('begin falha cedo quando a configuração está incompleta', () {
      final broken = WhatsAppEmbeddedSignupFlow(
        config: const WhatsAppSignupConfig(appId: '', configId: ''),
      );
      expect(broken.begin, throwsStateError);
    });

    test('state divergente é recusado', () {
      final attempt = flow.begin();
      final result = flow.complete(
        attempt: attempt,
        returnedState: 'state-forjado',
        code: 'code-1',
        rawSessionInfo: _sessionJson(),
      );
      expect(result.ok, isFalse);
      expect(result.failure, WhatsAppSignupFailure.invalidState);
    });

    test('state com nonce correto e porta trocada é recusado', () {
      final attempt = flow.begin(loopbackPort: 40000);
      final forged = WhatsAppSignupState(
        nonce: attempt.signupState.nonce,
        loopbackPort: 40001,
      ).encode();

      final result = flow.complete(
        attempt: attempt,
        returnedState: forged,
        code: 'code-1',
        rawSessionInfo: _sessionJson(),
      );
      expect(result.failure, WhatsAppSignupFailure.invalidState);
    });

    test('tentativa expirada é recusada mesmo com state correto', () {
      final attempt = flow.begin();
      clock.now = clock.now.add(
        WhatsAppSignupAttempt.maxAge + const Duration(seconds: 1),
      );
      final result = flow.complete(
        attempt: attempt,
        returnedState: attempt.state,
        code: 'code-1',
        rawSessionInfo: _sessionJson(),
      );
      expect(result.failure, WhatsAppSignupFailure.invalidState);
    });

    test('sem code (usuário cancelou) não segue', () {
      final attempt = flow.begin();
      final result = flow.complete(
        attempt: attempt,
        returnedState: attempt.state,
        code: '   ',
        rawSessionInfo: _sessionJson(),
      );
      expect(result.failure, WhatsAppSignupFailure.missingCode);
    });

    test('sessionInfo inválido não vira request', () {
      final attempt = flow.begin();
      final result = flow.complete(
        attempt: attempt,
        returnedState: attempt.state,
        code: 'code-1',
        rawSessionInfo: '{"waba_id":',
      );
      expect(result.failure, WhatsAppSignupFailure.invalidSession);
    });

    test('número que não está no Business App é recusado', () {
      final attempt = flow.begin();
      final result = flow.complete(
        attempt: attempt,
        returnedState: attempt.state,
        code: 'code-1',
        rawSessionInfo: _sessionJson(isOnBizApp: false),
      );
      expect(result.failure, WhatsAppSignupFailure.notOnBusinessApp);
      expect(result.isReadyToOnboard, isFalse);
    });

    test('fluxo válido produz payload sem segredo e sem confirm', () {
      final attempt = flow.begin();
      final result = flow.complete(
        attempt: attempt,
        returnedState: attempt.state,
        code: ' code-1 ',
        rawSessionInfo: _sessionJson(),
      );

      expect(result.ok, isTrue);
      expect(result.isReadyToOnboard, isTrue);

      final payload = flow.buildOnboardingPayload(result, pin: '123456')!;
      expect(payload, {
        'code': 'code-1',
        'wabaId': '1804723044302346',
        'phoneNumberId': '1287165577816965',
        'pin': '123456',
      });
      // Invariante: o app nunca envia segredo nem executa por padrão.
      expect(payload.containsKey('confirm'), isFalse);
      final asText = jsonEncode(payload);
      expect(asText.contains('appSecret'), isFalse);
      expect(asText.contains('access_token'), isFalse);
    });

    test('confirm explícito é propagado quando pedido', () {
      final attempt = flow.begin();
      final result = flow.complete(
        attempt: attempt,
        returnedState: attempt.state,
        code: 'code-1',
        rawSessionInfo: _sessionJson(),
      );
      final payload = flow.buildOnboardingPayload(
        result,
        pin: '123456',
        confirm: 'EXCHANGE',
      )!;
      expect(payload['confirm'], 'EXCHANGE');
    });

    test('resultado inválido não gera payload', () {
      final attempt = flow.begin();
      final result = flow.complete(
        attempt: attempt,
        returnedState: attempt.state,
        code: '',
        rawSessionInfo: _sessionJson(),
      );
      expect(flow.buildOnboardingPayload(result, pin: '123456'), isNull);
    });
  });
}
