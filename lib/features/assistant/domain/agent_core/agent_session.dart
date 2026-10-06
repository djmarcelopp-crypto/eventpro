import 'agent_intent_memory.dart';
import 'agent_message.dart';
import 'agent_mission.dart';
import 'agent_observation.dart';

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

  /// FASE 4A — the conversation's current mission (last one opened). Kept across
  /// turns so a clarification or a follow-up continues the **same** mission
  /// instead of starting a new investigation.
  AgentMission? mission;

  /// Previous messages of this conversation, fed back to the reasoner so a
  /// follow-up is never treated as a new conversation.
  final List<AgentMessage> history = [];

  /// FASE 4C — compact observations of the reads this conversation already ran,
  /// most recent last. Fed back into the system prompt so a short reference
  /// ("e os equipamentos dele?") resolves to the record the previous turn
  /// discovered without the user repeating its public number.
  final List<AgentObservation> recentObservations = [];

  static const int maxHistory = 16;
  static const int maxObservations = 6;

  void rememberObservation(AgentObservation observation) {
    recentObservations.add(observation);
    if (recentObservations.length > maxObservations) {
      recentObservations.removeRange(
        0,
        recentObservations.length - maxObservations,
      );
    }
  }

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
    recentObservations.clear();
    memory.clear();
    mission = null;
  }

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'historyLength': history.length,
    'observationCount': recentObservations.length,
    'memory': memory.toSnapshot(),
    if (mission != null) 'mission': mission!.toSnapshot(),
  };
}
