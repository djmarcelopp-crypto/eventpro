import '../domain/context_memory/context_memory.dart';
import '../domain/play_date_resolution/play_date_resolution.dart';
import '../domain/play_query_planner/play_query_planner.dart';
import '../domain/play_synthesis/play_synthesis.dart';

/// C4 — synthesis orchestrator abstraction.
///
/// Turns the structured pipeline output (C1 date resolution + C3 plan + C2
/// module results + conversation context) into a [PlaySynthesisInput]. The
/// deterministic local implementation answers the user's question — it does
/// not dump tool results. A future external model would be wired behind the
/// same contract without touching the pipeline or the UI.
abstract interface class PlaySynthesisOrchestrator {
  /// Builds the synthesis input for one PLAY turn.
  PlaySynthesisInput build({
    required PlayQueryPlannerExecutionResult? execution,
    PlayDateResolution? dateResolution,
    required ConversationContext context,
    required String sourceText,
    PlaySynthesisResponse? previousResponse,
    PlayFollowUpContext? followUpContext,
  });
}
