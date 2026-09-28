import '../../domain/play_agenda_actions/play_agenda_actions.dart';
import '../../domain/play_model_context/play_model_conversation_turn.dart';
import '../../domain/play_synthesis/play_synthesis.dart';

/// CP-P1 — mutable conversation state of one [PlayLocalPipeline] instance.
///
/// Before this consolidation the pipeline kept nine loose fields that all
/// described the *same* thing: where the conversation currently is. Grouping
/// them here is a pure move — the values, the reset rules and the order in which
/// they are read/written are unchanged. It exists so later checkpoints can pass
/// a single state object around instead of threading nine fields.
///
/// This is **not** a domain model and holds no logic: it never decides anything,
/// never queries and never writes. The pipeline stays the only owner.
///
/// Deliberately excluded from [resetConversation] is [seq]: it is a monotonic
/// counter for correlation ids, not conversation context. Resetting it would
/// change the deterministic ids the previous behaviour produced.
class PlayTurnState {
  PlayTurnState();

  /// Monotonic per-instance counter used to build `correlationId`,
  /// `evidenceMessageId` and the casual/synthesis message ids.
  ///
  /// Never reset — ids stay unique across `clearContextMemory()` calls.
  int seq = 0;

  /// C4 — response produced by the previous synthesis, fed back so a repeated
  /// answer can be avoided.
  PlaySynthesisResponse? lastSynthesisResponse;

  /// FEATURE-023 — previous turns of this conversation, sent to the model as
  /// real chat messages so it never treats a follow-up as a new conversation.
  /// Bounded by the pipeline so the prompt never grows without limit.
  final List<PlayModelConversationTurn> conversationTurns = [];

  /// FEATURE-024 — records the previous turn really presented, used to resolve
  /// anaphoric follow-ups ("qual é o primeiro?", "onde é o aniversário?").
  PlayFollowUpContext? followUpContext;

  /// CP-2 — window the previous turn really presented and whether that read
  /// came back empty. Lets a positioning turn ("então vou tirar o dia de
  /// folga") cite the context **without asserting availability that was never
  /// shown**: `PlayPositioningContext` is only built when the previous turn
  /// queried the Agenda and found nothing.
  String? lastWindowLabel;
  DateTime? lastWindowFrom;
  bool lastWindowClear = false;

  /// CAMADA 2 — the in-progress Agenda creation of this conversation. Cleared
  /// when executed, cancelled or when the user changes the subject.
  PlayAgendaActionSession? pendingAgendaAction;

  /// How many times the assistant already spoke in this conversation.
  int assistantTurns = 0;

  /// Resets the conversation-scoped state, exactly as `clearContextMemory()`
  /// did before the consolidation. [seq] is intentionally left alone.
  void resetConversation() {
    lastSynthesisResponse = null;
    conversationTurns.clear();
    followUpContext = null;
    lastWindowLabel = null;
    lastWindowFrom = null;
    lastWindowClear = false;
    pendingAgendaAction = null;
    assistantTurns = 0;
  }
}
