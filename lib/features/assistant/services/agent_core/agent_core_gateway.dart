import '../../domain/agent_core/agent_core.dart';
import 'agent_core_routing_policy.dart';

/// FASE 2.5 — how far the brain owns the reply for a given surface.
///
/// This is a **presentation** decision (who gets to say the answer), not a
/// business rule: it is derived from what the brain actually did.
enum AgentCoreReplyScope {
  /// Every answered turn is owned by the brain.
  allTurns,

  /// Operational turns are owned by the brain: writes/actions, confirmations
  /// and **any turn the reasoner answered by calling a tool** (a single read
  /// included). Only a turn with no tool call — pure conversation — falls back
  /// to the surface's fast path.
  routed,

  /// Only command turns (writes and their confirmations/slot questions) own the
  /// reply. Legacy FASE 1 behaviour, kept for compatibility.
  actionsOnly,
}

/// FASE 2.5 — the single, surface-neutral door to the Agent Core brain.
///
/// PLAY, WhatsApp (future) and any other surface open a conversation here. The
/// gateway owns the one brain — engine (reasoner + tools) and the routing
/// policy — so every surface talks to **the same intelligence** and none of them
/// re-implements it. The gateway decides no business rule: it only runs the
/// brain and reports whether the brain's outcome should own the reply.
class AgentCoreGateway {
  const AgentCoreGateway({
    required this.engine,
    this.scope = AgentCoreReplyScope.routed,
    this.routing = const AgentCoreRoutingPolicy(),
  });

  /// The brain. Shared by every conversation this gateway opens.
  final AgentCoreEngine engine;

  /// How far a conversation may own the reply.
  final AgentCoreReplyScope scope;

  /// Structural routing rule fed by the single tool catalogue.
  final AgentCoreRoutingPolicy routing;

  /// Opens an isolated conversation for a surface. `surfaceId` identifies the
  /// thread (e.g. `play`, `whatsapp:+5511...`); the brain is the same instance,
  /// the session is not.
  AgentCoreConversation open(String surfaceId) => AgentCoreConversation(
    engine: engine,
    scope: scope,
    routing: routing,
    surfaceId: surfaceId,
  );
}

/// FASE 2.5 — one surface's thread over the shared brain.
///
/// Owns only the session (transcript + generic intent memory) and the
/// presentation decision of whether the brain's outcome owns the reply. It
/// queries nothing, decides no business rule and writes nothing on its own: a
/// write only happens through the engine's Write Guard.
class AgentCoreConversation {
  AgentCoreConversation({
    required this.engine,
    this.scope = AgentCoreReplyScope.routed,
    this.routing = const AgentCoreRoutingPolicy(),
    this.surfaceId = '',
  }) : session = AgentSession(id: surfaceId);

  final AgentCoreEngine engine;
  final AgentCoreReplyScope scope;
  final AgentCoreRoutingPolicy routing;

  /// Which surface this thread belongs to (debug/traceability only).
  final String surfaceId;

  final AgentSession session;

  Future<AgentRunResult> run(String text, {String correlationId = ''}) {
    return engine.run(
      AgentTurn(text: text, session: session, correlationId: correlationId),
    );
  }

  /// True when the brain's outcome must own the reply instead of the surface's
  /// fallback path.
  bool ownsReply(AgentRunResult result) {
    if (scope == AgentCoreReplyScope.allTurns) {
      return _ownsWhenAllTurns(result);
    }
    if (scope == AgentCoreReplyScope.actionsOnly) {
      return _ownsWhenActionsOnly(result);
    }
    // FASE 4D — the thread's own state travels with the decision: a follow-up
    // answered from data this conversation already read is an operational
    // answer even when the model needed no new tool call.
    return routing.ownsReply(
      result,
      hasGroundedContext: session.recentObservations.isNotEmpty,
    );
  }

  /// Compatibility alias for the FASE 1 name.
  bool isDecisive(AgentRunResult result) => ownsReply(result);

  /// Operational scope: terminal states, writes and any turn that called a tool
  /// own the reply. Only a completed turn with no tool call (pure conversation)
  /// stays on the surface's fallback path.
  bool _ownsWhenAllTurns(AgentRunResult result) {
    if (result.executes || result.altersErp) return true;
    switch (result.stopReason) {
      case AgentStopReason.needsConfirmation:
      case AgentStopReason.needsInput:
      case AgentStopReason.refused:
      case AgentStopReason.stepLimit:
        return true;
      case AgentStopReason.error:
      case AgentStopReason.completed:
        return result.calledTools.isNotEmpty;
    }
  }

  /// Legacy FASE 1 scope: only turns that really mutate the ERP.
  bool _ownsWhenActionsOnly(AgentRunResult result) {
    if (result.executes || result.altersErp) return true;
    switch (result.stopReason) {
      case AgentStopReason.needsConfirmation:
      case AgentStopReason.needsInput:
      case AgentStopReason.refused:
      case AgentStopReason.stepLimit:
        return true;
      case AgentStopReason.error:
        return result.calledTools.isNotEmpty;
      case AgentStopReason.completed:
        return result.toolResults.any((r) => r.mutatesErp);
    }
  }

  void clear() => session.clear();
}
