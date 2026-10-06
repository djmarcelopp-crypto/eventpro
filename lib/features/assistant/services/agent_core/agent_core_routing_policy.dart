import '../../domain/agent_core/agent_core.dart';
import '../../domain/tool_registry/play_conversational_fallback.dart';

/// FASE 2.1 / FASE 4C — who owns the reply: the Agent Core or the legacy path.
///
/// The decision is **structural**, read from the Agent Core's own outcome — not
/// from a phrase list: did the brain actually run the ERP? An operational turn
/// (one the reasoner answered by calling at least one tool — a read or a write)
/// belongs to the Agent Core, no matter how many tools it took. A single
/// `search_quotes` is still an operation of the agent, not a reason to hand the
/// turn back to the legacy chatbox.
///
/// The number of tools is therefore **not** a routing criterion any more; it is
/// only used to describe a mission ([isMission]/[missionModules]) for
/// traceability. The legacy pipeline stays reachable as a controlled fallback
/// for turns the reasoner answered without consulting the ERP (casual talk) or
/// when it is not wired at all.
class AgentCoreRoutingPolicy {
  const AgentCoreRoutingPolicy({this.toolModules = const {}});

  /// wireName → module name, built from `PlayToolRegistry.tools` (the single
  /// catalogue). Used only to name the modules a mission touched.
  final Map<String, String> toolModules;

  /// Whether a completed Agent Core turn must own the reply instead of the
  /// legacy pipeline.
  ///
  /// [hasGroundedContext] is the conversation's own structural state: it is
  /// true when the brain already *read real ERP data* in this thread
  /// (`AgentSession.recentObservations`). It exists for FASE 4D — a follow-up
  /// like "qual desses orçamentos tem o maior valor?" is answered from the
  /// records the previous turn discovered, without a new tool call. Discarding
  /// that answer handed the user a fallback sentence ("não consegui montar a
  /// resposta") for a question the brain had answered correctly with real
  /// values.
  bool ownsReply(AgentRunResult result, {bool hasGroundedContext = false}) {
    if (result.executes || result.altersErp) return true;
    switch (result.stopReason) {
      case AgentStopReason.needsConfirmation:
      case AgentStopReason.needsInput:
      case AgentStopReason.refused:
      case AgentStopReason.stepLimit:
        return true;
      case AgentStopReason.error:
        // A provider failure with no ERP operation keeps the legacy fallback:
        // it may still answer, and owning an error would only surface a
        // technical sentence to the user.
        return result.calledTools.isNotEmpty || isMission(result);
      case AgentStopReason.completed:
        // Any turn the brain answered by operating the ERP (one tool or many)
        // is owned by the brain — and so is a continuity turn that reports a
        // mission conclusion it already reached. A turn with neither is pure
        // conversation and keeps the legacy path — unless it is a follow-up
        // answered from data this conversation already observed.
        if (result.calledTools.isNotEmpty || isMission(result)) return true;
        return _ownsContinuation(result, hasGroundedContext);
    }
  }

  /// FASE 4D — a follow-up answered from records the conversation already read.
  ///
  /// Deliberately conservative: only when the thread has real observed data AND
  /// the model produced an actual answer. A non-answer
  /// ([PlayConversationalFallback.isFallback]) stays on the legacy path, which
  /// phrases it better and knows what else it can consult.
  bool _ownsContinuation(AgentRunResult result, bool hasGroundedContext) {
    if (!hasGroundedContext) return false;
    final reply = result.replyText.trim();
    if (reply.isEmpty) return false;
    return !PlayConversationalFallback.isFallback(reply);
  }

  /// The structural signature of a mission: the turn needed more than one tool,
  /// or tools from more than one module — or a FASE 4A mission ran, which is the
  /// mission's own declaration.
  bool isMission(AgentRunResult result) {
    if (result.mission != null) return true;
    final tools = result.calledTools.toSet();
    if (tools.length >= 2) return true;
    return missionModules(result).length >= 2;
  }

  /// Modules the mission touched, named by the catalogue. Unknown tool names
  /// are ignored rather than invented.
  Set<String> missionModules(AgentRunResult result) => {
    for (final tool in result.calledTools)
      if (toolModules[tool] != null) toolModules[tool]!,
  };
}
