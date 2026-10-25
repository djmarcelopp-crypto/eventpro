import 'whatsapp_signup_result.dart';
import 'whatsapp_signup_session_info.dart';

/// D1.2 — fase visível do onboarding.
enum WhatsAppOnboardingPhase {
  /// Nada iniciado.
  idle,

  /// Diálogo da Meta aberto, aguardando o retorno.
  awaitingReturn,

  /// Retorno recebido e validado: `code` + `sessionInfo` prontos.
  readyToSubmit,

  /// Plano (dry-run) ou envio em andamento.
  submitting,

  /// Plano retornado — nada foi registrado.
  planReady,

  /// Falha que impede continuar.
  failed,
}

/// D1.2 — estado da tela de Embedded Signup.
///
/// Imutável de propósito: cada transição devolve um estado novo, o que torna
/// cancelamento, erro e expiração testáveis sem `setState` escondido.
class WhatsAppOnboardingState {
  const WhatsAppOnboardingState({
    this.phase = WhatsAppOnboardingPhase.idle,
    this.sessionInfo,
    this.plan,
    this.failure,
    this.registrationRejection,
    this.isRegistering = false,
  });

  final WhatsAppOnboardingPhase phase;
  final WhatsAppSignupSessionInfo? sessionInfo;

  /// Passos devolvidos pela Edge Function (sempre sem token).
  final List<WhatsAppOnboardingStep>? plan;

  final WhatsAppSignupFailure? failure;

  /// Por que o registro real está bloqueado agora (`null` = liberado).
  final String? registrationRejection;

  final bool isRegistering;

  bool get isBusy =>
      phase == WhatsAppOnboardingPhase.awaitingReturn ||
      phase == WhatsAppOnboardingPhase.submitting;

  bool get canRequestPlan =>
      phase == WhatsAppOnboardingPhase.readyToSubmit ||
      phase == WhatsAppOnboardingPhase.planReady;

  /// Registro real nunca é liberado por padrão.
  bool get canRegisterRealtime => registrationRejection == null;

  WhatsAppOnboardingState copyWith({
    WhatsAppOnboardingPhase? phase,
    WhatsAppSignupSessionInfo? sessionInfo,
    List<WhatsAppOnboardingStep>? plan,
    WhatsAppSignupFailure? failure,
    String? registrationRejection,
    bool? isRegistering,
    bool clearFailure = false,
    bool clearRegistrationRejection = false,
  }) {
    return WhatsAppOnboardingState(
      phase: phase ?? this.phase,
      sessionInfo: sessionInfo ?? this.sessionInfo,
      plan: plan ?? this.plan,
      failure: clearFailure ? null : (failure ?? this.failure),
      registrationRejection: clearRegistrationRejection
          ? null
          : (registrationRejection ?? this.registrationRejection),
      isRegistering: isRegistering ?? this.isRegistering,
    );
  }
}

/// D1.2 — um passo do plano/resposta da Edge Function.
class WhatsAppOnboardingStep {
  const WhatsAppOnboardingStep({
    required this.stage,
    required this.ok,
    this.status,
    this.code,
    this.message,
  });

  final String stage;
  final bool ok;
  final int? status;
  final String? code;
  final String? message;

  static WhatsAppOnboardingStep? tryParse(Object? raw) {
    if (raw is! Map<String, dynamic>) return null;
    final stage = raw['stage'];
    if (stage is! String) return null;
    return WhatsAppOnboardingStep(
      stage: stage,
      ok: raw['ok'] == true,
      status: raw['status'] is int ? raw['status'] as int : null,
      code: raw['code']?.toString(),
      message: raw['message'] is String ? raw['message'] as String : null,
    );
  }
}

/// D1.2 — resposta da Edge Function.
class WhatsAppOnboardingResponse {
  const WhatsAppOnboardingResponse({
    required this.ok,
    required this.dryRun,
    required this.steps,
    this.errorCode,
  });

  final bool ok;
  final bool dryRun;
  final List<WhatsAppOnboardingStep> steps;
  final String? errorCode;
}
