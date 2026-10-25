import '../context_memory/conversation_context.dart';
import '../play_query_planner/play_query_planner.dart';
import 'play_model_context_selection.dart';

/// C5.3 — selects the OPPER PRO context to send to the LLM.
///
/// Consumes only the deterministic structured artifacts produced by C1–C4
/// (plan execution + conversation context). No repositories, no HTTP.
abstract class PlayModelContextSelector {
  /// Returns the allowlisted, bounded selection for one turn.
  PlayModelContextSelection select({
    required PlayQueryPlannerExecutionResult? execution,
    required ConversationContext context,
    required String sourceText,
  });
}
