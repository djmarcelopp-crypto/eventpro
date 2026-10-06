import '../model_provider/assistant_model.dart';
import '../model_provider/assistant_model_message.dart';
import 'agent_intent_memory.dart';
import 'agent_message.dart';
import 'agent_mission.dart';
import 'agent_tool.dart';
import 'agent_tool_call.dart';

/// FASE 1 — one reasoner call: the conversation, the tools and the current
/// intent state.
///
/// [memory] is passed separately from [messages] so local reasoners can decide
/// deterministically, while the remote reasoner relies on the state block the
/// engine renders into the system message.
class AgentReasonerRequest {
  const AgentReasonerRequest({
    required this.messages,
    required this.tools,
    this.memory,
    this.mission,
    this.modelId,
    this.temperature,
  });

  final List<AgentMessage> messages;
  final List<AgentTool> tools;
  final AgentIntentMemory? memory;

  /// FASE 4A — the open mission, when one is in progress. Passed by reference so
  /// the reasoner reads the facts discovered so far (and, for local reasoners,
  /// advances the state in place).
  final AgentMission? mission;

  final String? modelId;
  final double? temperature;

  /// The most recent user turn.
  String get lastUserText {
    for (var i = messages.length - 1; i >= 0; i--) {
      if (messages[i].role.name == 'user') return messages[i].content;
    }
    return '';
  }

  bool get hasToolResults => messages.any((m) => m.role.isTool);
}

/// FASE 1 — one reasoner answer: either a final text or a set of tool calls.
class AgentReasonerResponse {
  const AgentReasonerResponse({
    this.content = '',
    this.toolCalls = const [],
    this.error,
    this.finishReason,
    this.usage = AssistantModelUsage.zero,
    this.mission,
    this.diagnostics = const [],
  });

  final String content;
  final List<AgentToolCall> toolCalls;
  final AssistantModelError? error;
  final String? finishReason;
  final AssistantModelUsage usage;

  /// FASE 4A — when non-null, the reasoner opened (or re-opened) an
  /// investigation mission. The engine adopts it as the conversation's mission
  /// and keeps consolidating facts into it.
  final AgentMission? mission;

  /// FASE 4D — sanitized, secret-free facts about the **boundary** of this call
  /// (`http:200`, `toolChannel:present`, `toolCalls:0`, …). They never change a
  /// decision: they exist so "o modelo não escolheu uma ferramenta" can be told
  /// apart from "o backend não devolveu o canal de ferramentas". Without them
  /// both collapse into the same silent chatbox.
  final List<String> diagnostics;

  bool get isFailure => error != null;

  bool get hasToolCalls => toolCalls.isNotEmpty;
}

/// FASE 1 — the "brain" port. Implemented by the DeepSeek adapter (native tool
/// calling) and by the deterministic offline reasoner.
abstract class AgentReasoner {
  Future<AgentReasonerResponse> complete(AgentReasonerRequest request);
}
