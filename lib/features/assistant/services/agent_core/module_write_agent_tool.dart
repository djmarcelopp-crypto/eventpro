import '../../domain/agent_core/agent_core.dart';

/// FASE 3 — the single generic bridge between a module write port and the
/// Agent Core.
///
/// One instance per write tool, created from the single catalogue. It adds no
/// business rule: [prepare] delegates to the module port's safe stage (which
/// validates and resolves references without writing) and [handle] delegates to
/// the port's execute stage, which is the only place allowed to read the record
/// back.
///
/// The invariant this class enforces is the one the whole phase is about:
/// **a success result exists only when the port reports `succeeded && verified`**.
/// A write that changed the ERP but could not be read back is reported as an
/// unverified mutation, never as success.
class ModuleWriteAgentTool extends AgentWriteToolHandler {
  ModuleWriteAgentTool(this.port);

  final AgentModuleWritePort port;

  @override
  String get name => port.operation;

  @override
  Future<AgentWritePreparation> prepare(
    AgentToolCall call,
    AgentToolContext context,
  ) {
    return port.prepare(call.arguments);
  }

  @override
  Future<AgentToolResult> handle(
    AgentToolCall call,
    AgentToolContext context,
  ) async {
    final AgentWriteOutcome outcome;
    try {
      outcome = await port.execute(call.arguments);
    } catch (_) {
      return AgentToolResult.failure(
        callId: call.id,
        name: name,
        error: 'write_failed',
      );
    }

    final baseData = <String, Object?>{
      'operation': port.operation,
      'module': port.module,
      ...outcome.toDataMap(),
    };

    if (!outcome.succeeded) {
      return AgentToolResult.failure(
        callId: call.id,
        name: name,
        error: outcome.failureReason ?? 'write_not_completed',
        data: baseData,
      );
    }

    if (!outcome.verified) {
      // The ERP may have changed, but the read-back did not confirm it. Never
      // report success in this state: the reasoner must say so honestly.
      return AgentToolResult(
        callId: call.id,
        name: name,
        ok: false,
        error: outcome.failureReason ?? 'write_not_verified',
        data: baseData,
        mutatesErp: true,
      );
    }

    return AgentToolResult(
      callId: call.id,
      name: name,
      ok: true,
      verified: true,
      mutatesErp: true,
      data: baseData,
    );
  }
}
