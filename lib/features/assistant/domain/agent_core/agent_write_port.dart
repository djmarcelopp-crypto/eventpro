import 'agent_tool_executor.dart';

export 'agent_write_preview.dart';

/// FASE 3 — outcome of the **execute** stage of a module write.
///
/// [succeeded] means the ERP accepted the operation; [verified] means the
/// record was read back from the same persistence and matched. Only a
/// `succeeded && verified` outcome may justify a success sentence — a write
/// that "did not throw" is not a verified write.
class AgentWriteOutcome {
  const AgentWriteOutcome({
    required this.succeeded,
    this.verified = false,
    this.recordId,
    this.data,
    this.failureReason,
  });

  /// The ERP did **not** change (or could not be confirmed as changed).
  factory AgentWriteOutcome.failure(String reason, {bool written = false}) =>
      AgentWriteOutcome(
        succeeded: written,
        verified: false,
        failureReason: reason,
      );

  factory AgentWriteOutcome.verified({
    required String recordId,
    Map<String, Object?> data = const {},
  }) => AgentWriteOutcome(
    succeeded: true,
    verified: true,
    recordId: recordId,
    data: data,
  );

  /// True when the write really changed the ERP.
  final bool succeeded;

  /// True only after WRITE → READ-BACK → VALIDATE matched.
  final bool verified;

  /// Real identifier of the written record (internal — never invented).
  final String? recordId;

  /// The record as it really is after the write (read back).
  final Map<String, Object?>? data;

  /// Why the operation did not complete (or was not verified). Never a success.
  final String? failureReason;

  /// What the reasoner reads. Deterministic key order.
  Map<String, Object?> toDataMap() => {
    'succeeded': succeeded,
    'verified': verified,
    if (recordId != null) 'recordId': recordId,
    if (data != null) 'record': data,
    if (failureReason != null) 'failureReason': failureReason,
  };
}

/// FASE 3 — a module's real write surface.
///
/// One implementation per operation, owned by the ERP module (not by the
/// assistant). The Agent Core only decides **which** operation to run; how the
/// operation is validly performed stays in the module's existing services, so
/// no business rule is duplicated in the brain.
///
/// [prepare] is always safe to call (validate + resolve references + conflict
/// check, never writes). [execute] may only be called after confirmation and
/// must read the record back before reporting success.
abstract class AgentModuleWritePort {
  /// Wire name of the operation (`create_client`).
  String get operation;

  /// Owning module (`clients`).
  String get module;

  Future<AgentWritePreparation> prepare(Map<String, Object?> parameters);

  Future<AgentWriteOutcome> execute(Map<String, Object?> parameters);
}
