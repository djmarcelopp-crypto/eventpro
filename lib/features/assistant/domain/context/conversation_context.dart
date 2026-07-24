import '../drafts/draft_action.dart';
import '../planning/execution_plan.dart';
import '../planning/goal.dart';
import 'context_entity.dart';
import 'context_reference.dart';
import 'context_status.dart';

/// Live operational conversation context for one session (in-memory only).
class ConversationContext {
  const ConversationContext({
    required this.sessionId,
    required this.updatedAt,
    this.status = ContextStatus.idle,
    this.activeGoal,
    this.activePlan,
    this.activeDraft,
    this.entities = const [],
    this.references = const [],
    this.pendingItems = const [],
    this.lastAction,
    this.capabilitiesUsed = const [],
  });

  final String sessionId;
  final DateTime updatedAt;
  final ContextStatus status;
  final Goal? activeGoal;
  final ExecutionPlan? activePlan;
  final DraftAction? activeDraft;
  final List<ContextEntity> entities;
  final List<ContextReference> references;
  final List<String> pendingItems;
  final String? lastAction;
  final List<String> capabilitiesUsed;

  ConversationContext copyWith({
    DateTime? updatedAt,
    ContextStatus? status,
    Goal? activeGoal,
    ExecutionPlan? activePlan,
    DraftAction? activeDraft,
    List<ContextEntity>? entities,
    List<ContextReference>? references,
    List<String>? pendingItems,
    String? lastAction,
    List<String>? capabilitiesUsed,
    bool clearGoal = false,
    bool clearPlan = false,
    bool clearDraft = false,
    bool clearLastAction = false,
  }) {
    return ConversationContext(
      sessionId: sessionId,
      updatedAt: updatedAt ?? this.updatedAt,
      status: status ?? this.status,
      activeGoal: clearGoal ? null : (activeGoal ?? this.activeGoal),
      activePlan: clearPlan ? null : (activePlan ?? this.activePlan),
      activeDraft: clearDraft ? null : (activeDraft ?? this.activeDraft),
      entities: entities ?? this.entities,
      references: references ?? this.references,
      pendingItems: pendingItems ?? this.pendingItems,
      lastAction: clearLastAction ? null : (lastAction ?? this.lastAction),
      capabilitiesUsed: capabilitiesUsed ?? this.capabilitiesUsed,
    );
  }

  Map<String, Object?> toDeterministicMap() => {
    'sessionId': sessionId,
    'updatedAt': updatedAt.toUtc().toIso8601String(),
    'status': status.labelPt,
    'activeGoal': activeGoal?.type.name,
    'activePlan': activePlan?.planId,
    'activeDraft': activeDraft?.id,
    'entities': entities.map((e) => e.toDeterministicMap()).toList(),
    'references': references.map((r) => r.toDeterministicMap()).toList(),
    'pendingItems': pendingItems,
    'lastAction': lastAction,
    'capabilitiesUsed': capabilitiesUsed,
    'persists': false,
    'executes': false,
  };
}
