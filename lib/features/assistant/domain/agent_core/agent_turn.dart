import 'agent_session.dart';

/// FASE 1 — one user turn delivered to the Agent Core, plus the conversation it
/// belongs to.
class AgentTurn {
  const AgentTurn({
    required this.text,
    required this.session,
    this.userConfirmed = false,
    this.correlationId = '',
  });

  final String text;
  final AgentSession session;

  /// True only when the caller already collected an explicit confirmation
  /// (used by non-interactive callers, e.g. a batch job). The interactive
  /// WhatsApp/Play path leaves it false and relies on the Write Guard.
  final bool userConfirmed;

  final String correlationId;
}
