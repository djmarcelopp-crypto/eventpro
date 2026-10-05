import '../../domain/agent_core/agent_core.dart';

/// FASE 2.1 — who owns the reply: the Agent Core or the legacy fast path.
///
/// The decision is **structural**, read from the Agent Core's own outcome — not
/// from a phrase list. A turn the agent answered with a single tool is a simple
/// read the fast legacy path can serve; a turn that required chaining tools (in
/// one or more modules), or a write, is a mission only the reasoning loop can
/// own. An ambiguous turn that ends up needing several sources therefore takes
/// over on its own, because the agent is the one that discovers how many tools
/// the answer needs.
class AgentCoreRoutingPolicy {
  const AgentCoreRoutingPolicy({this.toolModules = const {}});

  /// wireName → module name, built from `PlayToolRegistry.tools` (the single
  /// catalogue). Used only to name the modules a mission touched; the ownership
  /// rule itself needs nothing but the tool count.
  final Map<String, String> toolModules;

  /// Whether a completed Agent Core turn must own the reply instead of the
  /// legacy pipeline.
  bool ownsReply(AgentRunResult result) {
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
        return isMission(result);
    }
  }

  /// The structural signature of a mission: the turn needed more than one tool,
  /// or tools from more than one module. A single-tool read is not a mission.
  bool isMission(AgentRunResult result) {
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
