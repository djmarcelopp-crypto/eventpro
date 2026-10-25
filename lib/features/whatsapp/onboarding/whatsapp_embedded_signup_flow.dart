import 'dart:math';

import 'models/whatsapp_signup_config.dart';
import 'models/whatsapp_signup_result.dart';
import 'models/whatsapp_signup_session_info.dart';
import 'models/whatsapp_signup_state.dart';

/// D1.2 — estado de uma tentativa de Embedded Signup em andamento.
///
/// Guarda o `state` (anti-CSRF) e o instante de início. A tentativa expira:
/// um `code` de Embedded Signup é de uso único e curto.
class WhatsAppSignupAttempt {
  const WhatsAppSignupAttempt({
    required this.state,
    required this.signupState,
    required this.launchUrl,
    required this.authorizationUrl,
    required this.startedAt,
  });

  static const maxAge = Duration(minutes: 15);

  /// O `state` como vai e volta pela Meta (codificado).
  final String state;

  /// O mesmo `state` já interpretado (nonce + porta do loopback).
  final WhatsAppSignupState signupState;

  /// URL que o navegador deve abrir.
  ///
  /// Com página de retorno configurada é a **página estática** (ela inicia o
  /// `FB.login` e recebe o `postMessage`); sem ela, o diálogo direto da Meta —
  /// caminho legado em que só o `code` volta e o `session_info` se perde.
  final Uri launchUrl;

  /// URL do diálogo da Meta (usada no caminho legado e nos testes).
  final Uri authorizationUrl;

  final DateTime startedAt;

  bool isExpired(DateTime now) => now.difference(startedAt) > maxAge;

  /// `true` quando a porta do loopback já está embutida no `state`.
  bool get hasLoopbackPort => signupState.loopbackPort != null;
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

  /// Comprimento do `nonce` dentro do `state`.
  static const stateLength = WhatsAppSignupState.nonceLength;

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
  ///
  /// [loopbackPort] é a porta **já vinculada** pelo `LoopbackSignupLauncher`.
  /// Ela entra no `state` para que a página estática de retorno saiba para
  /// onde devolver o `session_info` — é isso que corrige a ordem de
  /// inicialização (bind antes de montar a URL).
  WhatsAppSignupAttempt begin({int? loopbackPort}) {
    if (!config.isReady) {
      throw StateError('Embedded Signup sem appId/configId configurados');
    }
    final signupState = WhatsAppSignupState(
      nonce: _randomState(stateLength),
      loopbackPort: loopbackPort,
    );
    final state = signupState.encode();
    final authorizationUrl = config.authorizationUrl(state: state);
    return WhatsAppSignupAttempt(
      state: state,
      signupState: signupState,
      // B2: com página de retorno, quem abre o diálogo é a página (JS SDK).
      // Sem ela, abre-se o diálogo direto — caminho legado, sem session_info.
      launchUrl: config.canReceiveSessionInfo
          ? config.returnPageUri(state: state)
          : authorizationUrl,
      authorizationUrl: authorizationUrl,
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
    if (!attempt.signupState.matches(returnedState) ||
        attempt.isExpired(_now())) {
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
