import '../model_provider/assistant_model.dart';
import '../operational_memory/operational_conversation_state.dart';
import 'play_model_context_selection.dart';
import 'play_model_conversation_turn.dart';

/// C5.3 — builds the vendor-independent [AssistantModelRequest] from a context
/// selection and the user's current input.
///
/// Produces system instructions + the previous conversation turns + serialized
/// context + user message. Never sends PII (the selection is already
/// allowlisted) and never fabricates data.
abstract class PlayModelRequestBuilder {
  AssistantModelRequest build({
    required String sourceText,
    required PlayModelContextSelection selection,
    String? modelId,
    double? temperature,
    int? maxTokens,
    OperationalConversationState? operationalState,
    List<PlayModelConversationTurn> history = const [],
  });
}
