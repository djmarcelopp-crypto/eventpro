import 'dart:math';

import 'models/whatsapp_signup_config.dart';
import 'models/whatsapp_signup_result.dart';
import 'models/whatsapp_signup_session_info.dart';

/// D1.2 — estado de uma tentativa de Embedded Signup em andamento.
///
/// Guarda o `state` (anti-CSRF) e o instante de início. A tentativa expira:
/// um `code` de Embedded Signup é de uso único e curto.
class WhatsAppSignupAttempt {
  const WhatsAppSignupAttempt({
    required this.state,
    required this.authorizationUrl,
    required this.startedAt,
  });

  static const maxAge = Duration(minutes: 15);

  final String state;
  final Uri authorizationUrl;
  final DateTime startedAt;

  bool isExpired(DateTime now) => now.difference(startedAt) > maxAge;
}

/// D1.2 — orquestra o Embedded Signup v4 sem falar com a Meta diretamente.
///
/// Responsabilidades (todas puras, testáveis sem rede):
///   1. montar a URL do diálogo com `state` imprevisível;
///   2. validar a volta (`state`, `code`, `sessionInfo`);
///   3. recusar caminhos que destruiriam o número;
///   4. produzir o payload que a Edge Function usa para trocar o `code`.
///
/// O token da Meta e o `APP_SECRET` nunca passam por aqui.
class WhatsAppEmbeddedSignupFlow {
  WhatsAppEmbeddedSignupFlow({
    required this.config,
    DateTime Function()? now,
    String Function(int length)? randomState,
  }) : _now = now ?? DateTime.now,
       _randomState = randomState ?? _defaultState;

  final WhatsAppSignupConfig config;
  final DateTime Function() _now;
  final String Function(int length) _randomState;

  /// Comprimento do `state`: 32 caracteres alfanuméricos (~190 bits).
  static const stateLength = 32;

  static String _defaultState(int length) {
    const alphabet =
        'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    final random = Random.secure();
    return List.generate(
      length,
      (_) => alphabet[random.nextInt(alphabet.length)],
    ).join();
  }

  /// Abre uma tentativa nova. Lança [StateError] se a configuração estiver
  /// incompleta: melhor falhar cedo do que abrir um diálogo que a Meta recusa.
  WhatsAppSignupAttempt begin() {
    if (!config.isReady) {
      throw StateError('Embedded Signup sem appId/configId configurados');
    }
    final state = _randomState(stateLength);
    return WhatsAppSignupAttempt(
      state: state,
      authorizationUrl: config.authorizationUrl(state: state),
      startedAt: _now(),
    );
  }

  /// Valida a volta do diálogo e decide se o onboarding pode continuar.
  ///
  /// [rawSessionInfo] é o JSON recebido por `postMessage`. Um payload que não
  /// declare `is_on_biz_app: true` é recusado: sem o app no celular não há
  /// Coexistence, e o registro seria o caminho destrutivo.
  WhatsAppSignupResult complete({
    required WhatsAppSignupAttempt attempt,
    required String returnedState,
    required String? code,
    required String rawSessionInfo,
  }) {
    if (returnedState != attempt.state || attempt.isExpired(_now())) {
      return const WhatsAppSignupResult.failed(
        WhatsAppSignupFailure.invalidState,
      );
    }
    final trimmedCode = code?.trim() ?? '';
    if (trimmedCode.isEmpty) {
      return const WhatsAppSignupResult.failed(
        WhatsAppSignupFailure.missingCode,
      );
    }
    final sessionInfo = WhatsAppSignupSessionInfo.tryParse(rawSessionInfo);
    if (sessionInfo == null) {
      return const WhatsAppSignupResult.failed(
        WhatsAppSignupFailure.invalidSession,
      );
    }
    // Coexistence exige o número vivo no WhatsApp Business App. `null` é
    // aceito como "não informado" (v2 do payload), mas `false` é recusado.
    if (sessionInfo.isOnBizApp == false) {
      return const WhatsAppSignupResult.failed(
        WhatsAppSignupFailure.notOnBusinessApp,
      );
    }
    return WhatsAppSignupResult.success(
      sessionInfo: sessionInfo,
      code: trimmedCode,
    );
  }

  /// Payload para `POST /functions/v1/whatsapp-onboarding/onboard`.
  ///
  /// [confirm] é `null` por padrão: a Edge Function então **apenas planeja**,
  /// sem tocar a Meta. Só um `confirm` explícito executa.
  Map<String, dynamic>? buildOnboardingPayload(
    WhatsAppSignupResult result, {
    required String pin,
    String? confirm,
  }) {
    if (!result.isReadyToOnboard) return null;
    final sessionInfo = result.sessionInfo!;
    return {
      'code': result.code,
      'wabaId': sessionInfo.wabaId,
      'phoneNumberId': sessionInfo.phoneNumberId,
      'pin': pin,
      'confirm': ?confirm,
    };
  }
}
