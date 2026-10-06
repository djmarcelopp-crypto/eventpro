import 'agent_mission.dart';
import 'agent_tool_call.dart';
import 'agent_tool_result.dart';

/// FASE 1 — why the loop stopped. Every value maps to a distinct, safe action.
enum AgentStopReason {
  /// The reasoner produced a final answer.
  completed,

  /// A write is staged and waiting for an explicit "sim".
  needsConfirmation,

  /// The flow needs more information the user has not given yet.
  needsInput,

  /// The step budget was exhausted before completion.
  stepLimit,

  /// The reasoner failed (provider error, invalid response).
  error,

  /// The user declined the pending write.
  refused,
}

/// FASE 1 — one iteration of the reasoning loop, kept for traceability/tests.
class AgentStep {
  const AgentStep({
    required this.index,
    this.calls = const [],
    this.results = const [],
    this.content = '',
  });

  final int index;
  final List<AgentToolCall> calls;
  final List<AgentToolResult> results;
  final String content;

  Map<String, Object?> toDeterministicMap() => {
    'index': index,
    'calls': [for (final call in calls) call.toDeterministicMap()],
    'results': [for (final result in results) result.toDeterministicMap()],
    'contentLength': content.length,
  };
}

/// FASE 1 — outcome of one Agent Core turn.
///
/// [altersErp] / [executes] are only true when a write really happened and was
/// verified. The reply text is never the source of truth for success.
class AgentRunResult {
  const AgentRunResult({
    required this.replyText,
    required this.stopReason,
    this.steps = const [],
    this.altersErp = false,
    this.executes = false,
    this.verified = false,
    this.intent,
    this.mission,
    this.diagnostics = const [],
  });

  final String replyText;
  final AgentStopReason stopReason;
  final List<AgentStep> steps;
  final bool altersErp;
  final bool executes;
  final bool verified;

  /// Wire name of the tool the turn was about, when known.
  final String? intent;

  /// FASE 4A — the structured conclusion of the mission this turn ran, when one
  /// did. The textual reply is derived from it, never the other way around.
  final AgentMissionResult? mission;

  /// FASE 4D — sanitized boundary facts collected from the reasoner calls of
  /// this turn (`http:200`, `toolChannel:present`, `toolCalls:0`, …). Evidence
  /// for homologation; never a decision input.
  final List<String> diagnostics;

  List<AgentToolResult> get toolResults => [
    for (final step in steps) ...step.results,
  ];

  List<String> get calledTools => [
    for (final step in steps) for (final call in step.calls) call.name,
  ];

  Map<String, Object?> toDeterministicMap() => {
    'stopReason': stopReason.name,
    'replyLength': replyText.length,
    'altersErp': altersErp,
    'executes': executes,
    'verified': verified,
    'intent': intent,
    if (mission != null) 'mission': mission!.toDeterministicMap(),
    if (diagnostics.isNotEmpty) 'diagnostics': diagnostics,
    'steps': [for (final step in steps) step.toDeterministicMap()],
  };
}
