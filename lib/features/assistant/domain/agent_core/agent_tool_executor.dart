import '../../services/assistant_capabilities.dart';
import 'agent_session.dart';
import 'agent_tool.dart';
import 'agent_tool_call.dart';
import 'agent_tool_result.dart';
import 'agent_write_preview.dart';

/// FASE 1 — everything a tool handler needs from the current turn.
class AgentToolContext {
  const AgentToolContext({
    required this.session,
    required this.userText,
    this.userConfirmed = false,
    this.capabilities,
  });

  final AgentSession session;
  final String userText;

  /// True only when the user explicitly confirmed the pending write.
  final bool userConfirmed;

  final AssistantCapabilities? capabilities;
}

/// FASE 1 — a tool implementation. One handler per wire name.
abstract class AgentToolHandler {
  String get name;
  AgentToolKind get kind;

  Future<AgentToolResult> handle(AgentToolCall call, AgentToolContext context);
}

/// FASE 1 — result of the **safe** stage of a write: validate the payload and
/// check the ERP for conflicts, without writing anything.
///
/// FASE 3 — carries the structured [preview] (what would change) alongside the
/// human [summary], so a surface can render the impact without a second
/// mechanism and without writing.
class AgentWritePreparation {
  const AgentWritePreparation({
    required this.canProceed,
    this.summary = '',
    this.question,
    this.missingSlots = const [],
    this.conflicts = const [],
    this.preview,
  });

  /// True when everything checked out and the user may confirm.
  final bool canProceed;

  /// The sentence the user reads before confirming (the exact payload).
  final String summary;

  /// What to ask when the flow cannot proceed.
  final String? question;
  final List<String> missingSlots;
  final List<String> conflicts;

  /// FASE 3 — structured description of the pending change (null when blocked).
  final AgentWritePreview? preview;

  factory AgentWritePreparation.blocked({
    required String question,
    List<String> missingSlots = const [],
    List<String> conflicts = const [],
  }) => AgentWritePreparation(
    canProceed: false,
    question: question,
    missingSlots: missingSlots,
    conflicts: conflicts,
  );
}

/// FASE 1 — a write tool, split in two stages so the Write Guard can be
/// enforced by the engine: [prepare] never writes, [handle] commits.
abstract class AgentWriteToolHandler implements AgentToolHandler {
  @override
  AgentToolKind get kind => AgentToolKind.write;

  Future<AgentWritePreparation> prepare(
    AgentToolCall call,
    AgentToolContext context,
  );
}

/// FASE 1 — executes tool calls against the real ERP services.
abstract class AgentToolExecutor {
  bool hasHandler(String name);

  AgentWriteToolHandler? writeHandlerFor(String name);

  Future<AgentToolResult> execute(
    AgentToolCall call,
    AgentToolContext context,
  );
}
