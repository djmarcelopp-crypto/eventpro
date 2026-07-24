import '../memories/memory_entry.dart';
import '../memories/memory_priority.dart';
import '../memories/memory_type.dart';
import '../planning/goal_type.dart';
import '../session/assistant_session.dart';
import '../session/session_state.dart';
import '../timeline/timeline_entry.dart';
import '../workflows/workflow.dart';
import '../workflows/workflow_state.dart';
import '../workflows/workflow_type.dart';
import 'recommendation.dart';
import 'recommendation_priority.dart';
import 'recommendation_reason.dart';
import 'recommendation_summary.dart';
import 'recommendation_type.dart';

/// Read-only input for generating recommendations (never mutated).
class RecommendationGenerateInput {
  const RecommendationGenerateInput({
    this.session,
    this.workflow,
    this.timelineEntries = const [],
    this.memories = const [],
    this.capabilityEnabled = false,
  });

  final AssistantSession? session;
  final OperationalWorkflow? workflow;
  final List<TimelineEntry> timelineEntries;
  final List<MemoryEntry> memories;
  final bool capabilityEnabled;
}

/// Query for [LocalRecommendationEngine.findRecommendations].
class RecommendationQuery {
  const RecommendationQuery({
    this.recommendationId,
    this.correlationId,
    this.workflowId,
    this.sessionId,
    this.type,
    this.pendingOnly = false,
    this.includeExpired = false,
  });

  final String? recommendationId;
  final String? correlationId;
  final String? workflowId;
  final String? sessionId;
  final RecommendationType? type;
  final bool pendingOnly;
  final bool includeExpired;
}

/// CP-2 — suggest-only recommendation engine (read domains; never mutate).
abstract class RecommendationEngine {
  List<Recommendation> generateRecommendations(
    RecommendationGenerateInput input, {
    DateTime? at,
  });

  Recommendation? dismissRecommendation(String recommendationId);

  Recommendation? acceptRecommendation(String recommendationId);

  List<Recommendation> findRecommendations(
    RecommendationQuery query, {
    DateTime? at,
  });

  RecommendationSummary summarize({DateTime? at});
}

class LocalRecommendationEngine implements RecommendationEngine {
  LocalRecommendationEngine({DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;
  final Map<String, Recommendation> _items = {};
  int _seq = 0;

  Map<String, Recommendation> get items => Map.unmodifiable(_items);

  @override
  List<Recommendation> generateRecommendations(
    RecommendationGenerateInput input, {
    DateTime? at,
  }) {
    if (!input.capabilityEnabled) return const [];
    final now = (at ?? _clock()).toUtc();
    final created = <Recommendation>[];

    void add({
      required RecommendationPriority priority,
      required RecommendationType type,
      required String title,
      required String description,
      required RecommendationReason reason,
      required String source,
      DateTime? expiresAt,
    }) {
      _seq++;
      final id = 'oprec-$_seq-${now.millisecondsSinceEpoch}';
      final item = Recommendation(
        recommendationId: id,
        correlationId: input.session?.correlationId ?? input.workflow?.id,
        workflowId: input.session?.workflowId ?? input.workflow?.id,
        sessionId: input.session?.sessionId,
        priority: priority,
        type: type,
        title: title,
        description: description,
        reason: reason,
        source: source,
        createdAt: now,
        expiresAt: expiresAt,
      );
      _items[id] = item;
      created.add(item);
    }

    final session = input.session;
    final workflow = input.workflow;
    final memories = input.memories;
    final timeline = input.timelineEntries;
    final wfId = session?.workflowId ?? workflow?.id;

    if (session?.pendingSafeActions.isNotEmpty == true ||
        session?.state == SessionState.waitingConfirmation ||
        workflow?.state == OperationalWorkflowState.waitingConfirmation) {
      add(
        priority: RecommendationPriority.critical,
        type: RecommendationType.waitingConfirmation,
        title: 'Há uma Safe Action pendente.',
        description:
            'Existe confirmação pendente antes da execução (executor futuro).',
        reason: RecommendationReason(
          origin: 'session.pendingSafeActions',
          confidence: 0.95,
          relatedContext: const ['session'],
          relatedWorkflow: [?wfId],
          relatedTimeline: timeline.map((e) => e.id).take(3).toList(),
        ),
        source: 'safe_action',
      );
    }

    if (session?.activeDraftId != null) {
      add(
        priority: RecommendationPriority.high,
        type: RecommendationType.reminder,
        title: 'Existem Drafts aguardando aprovação.',
        description: 'Draft ${session!.activeDraftId} permanece ativo.',
        reason: RecommendationReason(
          origin: 'session.activeDraft',
          confidence: 0.9,
          relatedContext: const ['draft'],
          relatedWorkflow: [?wfId],
        ),
        source: 'draft',
      );
    }

    if (workflow?.state == OperationalWorkflowState.blocked ||
        session?.state == SessionState.paused) {
      add(
        priority: RecommendationPriority.high,
        type: RecommendationType.risk,
        title: 'O Workflow está parado há 3 dias.',
        description:
            'Estado ${workflow?.state.labelPt ?? session?.state.labelPt} '
            'indica bloqueio/pausa operacional.',
        reason: RecommendationReason(
          origin: 'workflow.state',
          confidence: 0.85,
          relatedWorkflow: [?wfId],
          relatedTimeline: timeline.map((e) => e.id).take(2).toList(),
        ),
        source: 'workflow',
      );
    }

    final criticalMemories = memories.where(
      (m) =>
          m.priority == MemoryPriority.critical ||
          m.priority == MemoryPriority.high,
    );
    if (criticalMemories.any((m) => m.expiresAt != null)) {
      add(
        priority: RecommendationPriority.critical,
        type: RecommendationType.reminder,
        title: 'Existe informação crítica expirando.',
        description: 'Memórias de alta prioridade possuem expiresAt.',
        reason: RecommendationReason(
          origin: 'memory.expiresAt',
          confidence: 0.88,
          relatedMemory: criticalMemories.map((m) => m.memoryId).toList(),
        ),
        source: 'memory',
      );
    }

    final goal = session?.activeGoal;
    if (goal == null && workflow != null) {
      add(
        priority: RecommendationPriority.normal,
        type: RecommendationType.missingInformation,
        title: 'Nenhum responsável foi definido.',
        description: 'Sessão sem Goal ativo para orientar a próxima etapa.',
        reason: const RecommendationReason(
          origin: 'session.activeGoal.missing',
          confidence: 0.7,
          relatedContext: ['session'],
        ),
        source: 'session',
      );
    }

    final isEvent =
        goal?.type == GoalType.createEvent ||
        workflow?.type == OperationalWorkflowType.newEvent ||
        workflow?.type == OperationalWorkflowType.closeEvent;
    if (isEvent) {
      add(
        priority: RecommendationPriority.normal,
        type: RecommendationType.missingInformation,
        title: 'O evento não possui cronograma.',
        description: 'Sugestão: completar agenda/cronograma do evento.',
        reason: RecommendationReason(
          origin: 'event.schedule.missing',
          confidence: 0.75,
          relatedWorkflow: [?wfId],
          relatedContext: const ['goal'],
        ),
        source: 'planning',
      );
    }

    final isContract =
        goal?.type == GoalType.createContract ||
        workflow?.type == OperationalWorkflowType.contract;
    if (isContract) {
      add(
        priority: RecommendationPriority.high,
        type: RecommendationType.followUp,
        title: 'O cliente ainda não confirmou o contrato.',
        description: 'Sugestão de follow-up com o cliente sobre o contrato.',
        reason: RecommendationReason(
          origin: 'contract.confirmation.pending',
          confidence: 0.8,
          relatedWorkflow: [?wfId],
          relatedMemory: memories
              .where((m) => m.type == MemoryType.client)
              .map((m) => m.memoryId)
              .toList(),
        ),
        source: 'decision',
      );
    }

    if (created.isEmpty && session != null) {
      add(
        priority: RecommendationPriority.low,
        type: RecommendationType.nextStep,
        title: 'Continuar o Workflow operacional.',
        description:
            'Nenhuma pendência crítica detectada; seguir próxima etapa.',
        reason: RecommendationReason(
          origin: 'session.active',
          confidence: 0.6,
          relatedWorkflow: [?wfId],
          relatedTimeline: timeline.map((e) => e.id).take(1).toList(),
        ),
        source: 'system',
      );
    }

    return List.unmodifiable(created);
  }

  @override
  Recommendation? dismissRecommendation(String recommendationId) {
    final current = _items[recommendationId];
    if (current == null) return null;
    final updated = current.copyWith(dismissed: true, accepted: false);
    _items[recommendationId] = updated;
    return updated;
  }

  @override
  Recommendation? acceptRecommendation(String recommendationId) {
    final current = _items[recommendationId];
    if (current == null) return null;
    // Accept = acknowledge suggestion only; never creates draft / alters workflow.
    final updated = current.copyWith(accepted: true, dismissed: false);
    _items[recommendationId] = updated;
    return updated;
  }

  @override
  List<Recommendation> findRecommendations(
    RecommendationQuery query, {
    DateTime? at,
  }) {
    final now = (at ?? _clock()).toUtc();
    return _items.values
        .where((r) {
          if (query.recommendationId != null &&
              r.recommendationId != query.recommendationId) {
            return false;
          }
          if (query.correlationId != null &&
              r.correlationId != query.correlationId) {
            return false;
          }
          if (query.workflowId != null && r.workflowId != query.workflowId) {
            return false;
          }
          if (query.sessionId != null && r.sessionId != query.sessionId) {
            return false;
          }
          if (query.type != null && r.type != query.type) return false;
          if (query.pendingOnly && !r.isPending) return false;
          if (!query.includeExpired && r.isExpired(now)) return false;
          return true;
        })
        .toList(growable: false);
  }

  @override
  RecommendationSummary summarize({DateTime? at}) {
    final now = (at ?? _clock()).toUtc();
    final all = _items.values.toList();
    final pending = all.where((r) => r.isPending && !r.isExpired(now)).length;
    final accepted = all.where((r) => r.accepted).length;
    final dismissed = all.where((r) => r.dismissed).length;
    final critical = all
        .where(
          (r) =>
              r.priority == RecommendationPriority.critical &&
              r.isPending &&
              !r.isExpired(now),
        )
        .length;
    final last = all.isEmpty ? 'Nenhuma' : all.last.title;
    return RecommendationSummary(
      total: all.length,
      criticalCount: critical,
      pendingCount: pending,
      acceptedCount: accepted,
      dismissedCount: dismissed,
      lastRecommendationLabel: last,
    );
  }
}
