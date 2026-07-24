import '../drafts/draft_action.dart';
import '../planning/execution_plan.dart';
import '../planning/goal.dart';
import 'context_entity.dart';
import 'context_reference.dart';
import 'context_status.dart';
import 'context_summary.dart';

/// CP-3 — point-in-time session snapshot (ephemeral; never ERP write).
class ContextSnapshot {
  const ContextSnapshot({
    required this.capturedAt,
    required this.status,
    required this.summary,
    this.goal,
    this.plan,
    this.draft,
    this.references = const [],
    this.entities = const [],
    this.capabilitiesUsed = const [],
    this.lastAction,
    this.pendingItems = const [],
  });

  final DateTime capturedAt;
  final ContextStatus status;
  final ContextSummary summary;
  final Goal? goal;
  final ExecutionPlan? plan;
  final DraftAction? draft;
  final List<ContextReference> references;
  final List<ContextEntity> entities;
  final List<String> capabilitiesUsed;
  final String? lastAction;
  final List<String> pendingItems;

  Map<String, Object?> toDeterministicMap() => {
    'capturedAt': capturedAt.toUtc().toIso8601String(),
    'status': status.labelPt,
    'summary': summary.toDeterministicMap(),
    'goalId': goal?.id,
    'goalType': goal?.type.name,
    'planId': plan?.planId,
    'draftId': draft?.id,
    'references': references.map((r) => r.toDeterministicMap()).toList(),
    'entities': entities.map((e) => e.toDeterministicMap()).toList(),
    'capabilitiesUsed': capabilitiesUsed,
    'lastAction': lastAction,
    'pendingItems': pendingItems,
    'persists': false,
    'executes': false,
  };
}
