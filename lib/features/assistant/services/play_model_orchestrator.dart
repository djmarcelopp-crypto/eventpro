import '../domain/context_memory/conversation_context.dart';
import '../domain/model_provider/assistant_model.dart';
import '../domain/operational_memory/operational_conversation_state.dart';
import '../domain/play_model_context/play_model_context.dart';
import '../domain/play_model_context/play_model_conversation_turn.dart';
import '../domain/play_query_planner/play_query_planner.dart';
import '../services/assistant_capabilities.dart';

/// C5.3 — one context-aware LLM turn result.
class PlayModelOrchestratorTurn {
  const PlayModelOrchestratorTurn({
    required this.response,
    required this.selection,
    this.execution,
    this.serializedUserBlock = '',
  });

  final AssistantModelResponse response;
  final PlayModelContextSelection selection;

  /// Deterministic plan execution (C2) that fed the context selection.
  final PlayQueryPlannerExecutionResult? execution;

  /// FEATURE-023 — the exact user-side block sent to the model this turn
  /// (serialized OPPER PRO context + the user question). The pipeline stores it
  /// as the turn's history entry, so the next turn carries the same grounded
  /// records the user saw.
  final String serializedUserBlock;
}

/// C5.3 — AI Orchestrator bridge.
///
/// Runs the deterministic chain C1 (date resolution) → C3 (planner) → C2
/// (module query port) → context selection → request builder → model provider.
/// The PLAY visual pipeline is never part of this flow.
abstract class PlayModelOrchestrator {
  Future<PlayModelOrchestratorTurn> run({
    required String sourceText,
    required AssistantCapabilities capabilities,
    required ConversationContext context,
    String? intentTypeName,
    List<PlayModelConversationTurn> history = const [],
  });

  /// C5.4 — one model turn reusing an already-computed plan execution.
  ///
  /// The PLAY pipeline already ran C1/C3/C2; this entry skips re-execution and
  /// only runs context selection → request builder → model provider.
  ///
  /// [operationalState] is the C5.10 deterministic conversation state serialized
  /// as a PII-free continuity block. Null keeps the previous C5.9 behaviour.
  ///
  /// [history] (FEATURE-023) are the previous turns of this conversation, sent
  /// as real chat messages so the model keeps continuity instead of treating
  /// every message as the first one.
  Future<PlayModelOrchestratorTurn> runWithExecution({
    required String sourceText,
    required PlayQueryPlannerExecutionResult execution,
    required ConversationContext context,
    OperationalConversationState? operationalState,
    List<PlayModelConversationTurn> history = const [],
  });
}
