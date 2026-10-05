import 'agent_intent_memory.dart';
import 'agent_message.dart';

/// FASE 1 — conversation-scoped Agent Core state.
///
/// Owns the bounded transcript and the generic intent/slot memory. It is not a
/// domain model: it decides nothing, queries nothing and writes nothing.
class AgentSession {
  AgentSession({this.id = '', AgentIntentMemory? memory})
    : memory = memory ?? AgentIntentMemory();

  final String id;

  /// Generic intent/slot memory (replaces the Agenda-only slot filling).
  final AgentIntentMemory memory;

  /// Previous messages of this conversation, fed back to the reasoner so a
  /// follow-up is never treated as a new conversation.
  final List<AgentMessage> history = [];

  static const int maxHistory = 16;

  void rememberTurn({required String userText, required String assistantText}) {
    final reply = assistantText.trim();
    if (reply.isEmpty) return;
    history
      ..add(AgentMessage.user(userText))
      ..add(AgentMessage.assistant(content: reply));
    if (history.length > maxHistory) {
      history.removeRange(0, history.length - maxHistory);
    }
  }

  void clear() {
    history.clear();
    memory.clear();
  }

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'historyLength': history.length,
    'memory': memory.toSnapshot(),
  };
}
