/// C5.10 — deterministic classification of a short user turn against the
/// operational conversation state.
enum OperationalContinuationKind {
  /// Not a short continuation — the pipeline runs the normal flow.
  none,

  /// User granted the outstanding authorization (e.g. "autorizado").
  authorizationGranted,

  /// User denied the outstanding authorization (e.g. "não precisa").
  authorizationDenied,

  /// User affirmed a pending confirmation ("sim", "pode").
  confirmationAffirmed,

  /// User denied a pending confirmation ("não").
  confirmationDenied,

  /// Temporal continuity over the current module ("e amanhã?").
  temporalShift,

  /// Entity continuity over the current anchor ("qual o status dele?").
  entityContinuation,

  /// Explicit correction of the previous context ("não, é o outro evento").
  explicitCorrection,

  /// Reference without an anchor — the pipeline must not invent; it preserves
  /// the normal flow so the assistant asks for clarification.
  ambiguousReference,
}

/// C5.10 — outcome of [LocalOperationalConversationMemory.detectContinuation].
///
/// Always deterministic. When [rewrittenText] is set, the pipeline processes
/// that text instead of the raw user turn; otherwise the raw turn flows.
class OperationalContinuation {
  const OperationalContinuation({
    this.kind = OperationalContinuationKind.none,
    this.rewrittenText,
    this.rewriteReason,
    this.shiftDateFrom,
    this.shiftDateTo,
    this.shiftDateLabel,
  });

  final OperationalContinuationKind kind;
  final String? rewrittenText;
  final String? rewriteReason;
  final DateTime? shiftDateFrom;
  final DateTime? shiftDateTo;
  final String? shiftDateLabel;

  bool get detected => kind != OperationalContinuationKind.none;

  Map<String, Object?> toDeterministicMap() => {
    'kind': kind.name,
    'hasRewrittenText': rewrittenText != null,
    'rewriteReason': rewriteReason,
    'shiftDateFrom': shiftDateFrom?.toIso8601String(),
    'shiftDateTo': shiftDateTo?.toIso8601String(),
    'shiftDateLabel': shiftDateLabel,
    'altersErp': false,
    'executesActions': false,
  };
}
