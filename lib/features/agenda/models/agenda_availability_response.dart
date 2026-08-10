/// Outcome of `AgendaAvailabilityAssistantService.ask` — always
/// [AgendaAvailabilityResponseKind.success] once a phrase was understood;
/// otherwise carries a clear, Portuguese request to rephrase.
enum AgendaAvailabilityResponseKind { success, ambiguous, unsupported }

/// Deterministic, PT-BR textual response produced by
/// `AgendaAvailabilityResponseFormatter` from already-computed structured
/// results (`AgendaAvailabilityResult` / `AgendaQueryResult`). Carries no
/// availability logic of its own.
class AgendaAvailabilityResponse {
  const AgendaAvailabilityResponse({
    required this.kind,
    required this.message,
    this.noteText,
  });

  final AgendaAvailabilityResponseKind kind;

  /// Ready-to-display Portuguese (pt-BR) text.
  final String message;

  /// PLAY 024 §5 — quando [kind] é `success` e o pedido era uma NOTA RÁPIDA,
  /// carrega o texto a ser persistido. Nulo nos demais casos.
  final String? noteText;

  bool get isError => kind != AgendaAvailabilityResponseKind.success;

  /// True quando o pedido era a criação de uma Nota Rápida (§5).
  bool get isQuickNote => noteText != null;
}
