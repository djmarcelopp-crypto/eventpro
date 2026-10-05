import '../model_provider/assistant_model.dart';
import '../model_provider/assistant_model_message.dart';
import 'agent_intent_memory.dart';
import 'agent_message.dart';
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
    this.modelId,
    this.temperature,
  });

  final List<AgentMessage> messages;
  final List<AgentTool> tools;
  final AgentIntentMemory? memory;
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
  });

  final String content;
  final List<AgentToolCall> toolCalls;
  final AssistantModelError? error;
  final String? finishReason;
  final AssistantModelUsage usage;

  bool get isFailure => error != null;

  bool get hasToolCalls => toolCalls.isNotEmpty;
}

/// FASE 1 — the "brain" port. Implemented by the DeepSeek adapter (native tool
/// calling) and by the deterministic offline reasoner.
abstract class AgentReasoner {
  Future<AgentReasonerResponse> complete(AgentReasonerRequest request);
}
