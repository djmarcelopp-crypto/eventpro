import 'safe_action_status.dart';

/// CP-6 — policy gate checks before creating a SafeActionRequest.
class SafeActionPolicyResult {
  const SafeActionPolicyResult({
    required this.severity,
    required this.confirmationRequired,
    required this.capabilityEnabled,
    required this.draftValid,
    required this.planValid,
    required this.decisionAvailable,
    this.messages = const [],
  });

  final SafeActionValidationSeverity severity;
  final bool confirmationRequired;
  final bool capabilityEnabled;
  final bool draftValid;
  final bool planValid;
  final bool decisionAvailable;
  final List<String> messages;

  bool get isOk => severity == SafeActionValidationSeverity.ok;
  bool get hasError => severity == SafeActionValidationSeverity.error;

  Map<String, Object?> toDeterministicMap() => {
    'severity': severity.labelPt,
    'confirmationRequired': confirmationRequired,
    'capabilityEnabled': capabilityEnabled,
    'draftValid': draftValid,
    'planValid': planValid,
    'decisionAvailable': decisionAvailable,
    'messages': messages,
    'executes': false,
  };
}

/// Inputs evaluated by [LocalSafeActionPolicy].
class SafeActionPolicyInput {
  const SafeActionPolicyInput({
    required this.capabilityEnabled,
    required this.hasPlan,
    required this.hasDecision,
    required this.hasEvidence,
    required this.draftValid,
    required this.planValid,
    this.confirmationRequired = true,
  });

  final bool capabilityEnabled;
  final bool hasPlan;
  final bool hasDecision;
  final bool hasEvidence;
  final bool draftValid;
  final bool planValid;
  final bool confirmationRequired;
}

/// CP-6 — validates readiness for orchestration (never executes).
abstract class SafeActionPolicy {
  SafeActionPolicyResult evaluate(SafeActionPolicyInput input);
}

class LocalSafeActionPolicy implements SafeActionPolicy {
  const LocalSafeActionPolicy();

  @override
  SafeActionPolicyResult evaluate(SafeActionPolicyInput input) {
    final messages = <String>[];
    var severity = SafeActionValidationSeverity.ok;

    if (!input.capabilityEnabled) {
      messages.add('canSafeActionOrchestration=false');
      severity = SafeActionValidationSeverity.error;
    }
    if (!input.hasPlan || !input.planValid) {
      messages.add('Plano inválido ou ausente.');
      severity = SafeActionValidationSeverity.error;
    }
    if (!input.hasDecision || !input.hasEvidence) {
      messages.add('Explicação/evidências indisponíveis.');
      severity = SafeActionValidationSeverity.error;
    }
    if (!input.draftValid) {
      messages.add('Draft inválido.');
      severity = SafeActionValidationSeverity.error;
    }
    if (!input.confirmationRequired) {
      messages.add('Confirmação obrigatória não marcada.');
      severity = SafeActionValidationSeverity.error;
    }

    if (severity == SafeActionValidationSeverity.ok &&
        input.confirmationRequired) {
      messages.add('Apto para confirmação (sem execução).');
    }

    return SafeActionPolicyResult(
      severity: severity,
      confirmationRequired: input.confirmationRequired,
      capabilityEnabled: input.capabilityEnabled,
      draftValid: input.draftValid,
      planValid: input.planValid,
      decisionAvailable: input.hasDecision && input.hasEvidence,
      messages: List.unmodifiable(messages),
    );
  }
}
