import '../context/conversation_context.dart';
import '../insights/insight.dart';
import '../memories/memory_entry.dart';
import '../recommendations/recommendation.dart';
import '../safe_actions/safe_action.dart';
import '../session/assistant_session.dart';
import '../timeline/timeline_entry.dart';
import '../workflows/workflow.dart';

/// CP-3 — read-only consolidation of operational domains.
class OperationalIntelligenceSnapshot {
  const OperationalIntelligenceSnapshot({
    required this.generatedAt,
    this.conversationText,
    this.session,
    this.context,
    this.memories = const [],
    this.workflow,
    this.timelineEntries = const [],
    this.recommendations = const [],
    this.insights = const [],
    this.safeActions = const [],
  });

  final DateTime generatedAt;
  final String? conversationText;
  final AssistantSession? session;
  final ConversationContext? context;
  final List<MemoryEntry> memories;
  final OperationalWorkflow? workflow;
  final List<TimelineEntry> timelineEntries;
  final List<Recommendation> recommendations;
  final List<Insight> insights;
  final List<SafeAction> safeActions;

  Map<String, Object?> toDeterministicMap() => {
    'conversation': conversationText != null,
    'sessionId': session?.sessionId,
    'contextId': context?.sessionId,
    'memories': memories.length,
    'workflowId': workflow?.id,
    'timelineEntries': timelineEntries.length,
    'recommendations': recommendations.length,
    'insights': insights.length,
    'safeActions': safeActions.length,
    'generatedAt': generatedAt.toUtc().toIso8601String(),
    'executes': false,
    'persists': false,
    'altersWorkflow': false,
    'createsDraft': false,
    'firesSafeAction': false,
  };
}
