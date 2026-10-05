/// FASE 1 — structured observation returned by a tool execution.
///
/// This is the **Result Arena** contract: the reasoner receives [data] as data
/// (a JSON value), never as prose that was re-parsed back into facts. [ok] is
/// the only flag allowed to justify a success sentence, and [mutatesErp] is
/// only true after a real write really happened.
class AgentToolResult {
  const AgentToolResult({
    required this.callId,
    required this.name,
    required this.ok,
    this.data,
    this.error,
    this.verified = false,
    this.mutatesErp = false,
    this.requiresUserInput = false,
    this.question,
    this.missingSlots = const [],
    this.conflicts = const [],
  });

  final String callId;
  final String name;
  final bool ok;

  /// Allowlisted structured payload (already JSON-safe).
  final Object? data;

  /// Why the tool did not produce a result. Never rendered as success.
  final String? error;

  /// True only after WRITE → EXECUTE → READ-BACK → VALIDATE succeeded.
  final bool verified;

  /// True only when the ERP was really changed by this execution.
  final bool mutatesErp;

  /// True when the agent cannot proceed without more user input.
  final bool requiresUserInput;
  final String? question;
  final List<String> missingSlots;
  final List<String> conflicts;

  bool get isBlocked => !ok;

  factory AgentToolResult.failure({
    required String callId,
    required String name,
    required String error,
    Object? data,
  }) => AgentToolResult(
    callId: callId,
    name: name,
    ok: false,
    data: data,
    error: error,
  );

  factory AgentToolResult.needsInput({
    required String callId,
    required String name,
    required String question,
    List<String> missingSlots = const [],
    List<String> conflicts = const [],
    Object? data,
  }) => AgentToolResult(
    callId: callId,
    name: name,
    ok: false,
    data: data,
    requiresUserInput: true,
    question: question,
    missingSlots: missingSlots,
    conflicts: conflicts,
  );

  /// The exact JSON the reasoner reads. Deterministic key order.
  Map<String, Object?> toDataMap() => {
    'tool': name,
    'ok': ok,
    if (data != null) 'data': data,
    if (error != null) 'error': error,
    'verified': verified,
    'mutatesErp': mutatesErp,
    if (requiresUserInput) 'requiresUserInput': true,
    if (question != null) 'question': question,
    if (missingSlots.isNotEmpty) 'missingSlots': missingSlots,
    if (conflicts.isNotEmpty) 'conflicts': conflicts,
  };

  Map<String, Object?> toDeterministicMap() => {
    'tool': name,
    'ok': ok,
    'verified': verified,
    'mutatesErp': mutatesErp,
    'requiresUserInput': requiresUserInput,
    'missingSlots': missingSlots,
    'conflicts': conflicts,
  };
}
