/// FASE 3 — structured preview of a write that has **not** happened yet.
///
/// This is the machine-readable form of "o que vai mudar": the human sentence
/// the user reads comes from `AgentWritePreparation.summary`, while this value
/// is what a surface (and the tests) can render as a diff / impact list.
///
/// Producing a preview never writes anything: it is built by the same
/// validation pass the Write Guard already runs before asking for confirmation.
class AgentWritePreview {
  const AgentWritePreview({
    required this.operation,
    required this.module,
    this.targetId,
    this.parameters = const {},
    this.changes = const [],
  });

  /// Wire-name style operation (`create_client`, `update_client`).
  final String operation;

  /// Owning ERP module (`clients`, `equipment`, …).
  final String module;

  /// Record the operation targets, when it is an update on an existing record.
  final String? targetId;

  /// Exact payload that would be committed (same map the execute stage gets).
  final Map<String, Object?> parameters;

  /// Human-readable "what changes", one line per change.
  final List<String> changes;

  Map<String, Object?> toDeterministicMap() => {
    'operation': operation,
    'module': module,
    'hasTargetId': (targetId ?? '').trim().isNotEmpty,
    'parameterKeys': parameters.keys.toList()..sort(),
    'changes': List<String>.from(changes),
  };
}
