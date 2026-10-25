import 'whatsapp_signup_session_info.dart';

/// D1.2 — por que uma tentativa de Embedded Signup não pode seguir adiante.
enum WhatsAppSignupFailure {
  /// `state` de volta diferente do enviado (resposta forjada ou sessão velha).
  invalidState,

  /// Sem `code`: o usuário cancelou ou a Meta recusou o diálogo.
  missingCode,

  /// `sessionInfo` ausente, truncado ou sem `waba_id`/`phone_number_id`.
  invalidSession,

  /// O número não está no WhatsApp Business App: não é Coexistence.
  ///
  /// Seguir por aqui registraria o número no caminho destrutivo — por isso o
  /// fluxo para e pede revisão humana.
  notOnBusinessApp,

  /// Não foi possível abrir/preparar o retorno local (porta, navegador).
  ///
  /// Distinto dos demais: nada chegou da Meta, então não há o que validar.
  launchFailed,
}

/// D1.2 — desfecho de uma tentativa de Embedded Signup.
class WhatsAppSignupResult {
  const WhatsAppSignupResult._({
    required this.ok,
    this.failure,
    this.sessionInfo,
    this.code,
  });

  const WhatsAppSignupResult.success({
    required WhatsAppSignupSessionInfo sessionInfo,
    required String code,
  }) : this._(ok: true, sessionInfo: sessionInfo, code: code);

  const WhatsAppSignupResult.failed(WhatsAppSignupFailure failure)
    : this._(ok: false, failure: failure);

  final bool ok;
  final WhatsAppSignupFailure? failure;
  final WhatsAppSignupSessionInfo? sessionInfo;

  /// Authorization code — trocado por token **somente** na Edge Function.
  final String? code;

  /// `true` quando há tudo para pedir o onboarding ao servidor.
  bool get isReadyToOnboard => ok && code != null && sessionInfo != null;
}
