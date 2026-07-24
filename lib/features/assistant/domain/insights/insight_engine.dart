import '../memories/memory_entry.dart';
import '../memories/memory_priority.dart';
import '../recommendations/recommendation.dart';
import '../recommendations/recommendation_priority.dart';
import '../session/assistant_session.dart';
import '../session/session_state.dart';
import '../timeline/timeline_entry.dart';
import '../workflows/workflow.dart';
import '../workflows/workflow_state.dart';
import 'insight.dart';
import 'insight_severity.dart';
import 'insight_source.dart';
import 'insight_summary.dart';
import 'insight_type.dart';

/// Read-only input for generating insights (never mutated).
class InsightGenerateInput {
  const InsightGenerateInput({
    this.session,
    this.workflow,
    this.timelineEntries = const [],
    this.memories = const [],
    this.recommendations = const [],
    this.capabilityEnabled = false,
  });

  final AssistantSession? session;
  final OperationalWorkflow? workflow;
  final List<TimelineEntry> timelineEntries;
  final List<MemoryEntry> memories;
  final List<Recommendation> recommendations;
  final bool capabilityEnabled;
}

/// Query for [LocalInsightEngine.findInsights].
class InsightQuery {
  const InsightQuery({
    this.insightId,
    this.correlationId,
    this.workflowId,
    this.sessionId,
    this.type,
    this.activeOnly = false,
  });

  final String? insightId;
  final String? correlationId;
  final String? workflowId;
  final String? sessionId;
  final InsightType? type;
  final bool activeOnly;
}

/// CP-2 — diagnose-only insight engine (read domains; never mutate).
abstract class InsightEngine {
  List<Insight> generateInsights(InsightGenerateInput input, {DateTime? at});

  List<Insight> findInsights(InsightQuery query);

  Insight? dismissInsight(String insightId, {DateTime? at});

  List<Insight> refreshInsights(InsightGenerateInput input, {DateTime? at});

  InsightSummary summarize({DateTime? at});
}

class LocalInsightEngine implements InsightEngine {
  LocalInsightEngine({DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;
  final Map<String, Insight> _items = {};
  int _seq = 0;

  Map<String, Insight> get items => Map.unmodifiable(_items);

  @override
  List<Insight> generateInsights(InsightGenerateInput input, {DateTime? at}) {
    if (!input.capabilityEnabled) return const [];
    final now = (at ?? _clock()).toUtc();
    final created = <Insight>[];

    void add({
      required InsightType type,
      required InsightSeverity severity,
      required String title,
      required String description,
      required List<InsightSource> sources,
      required double confidence,
    }) {
      _seq++;
      final id = 'opins-$_seq-${now.millisecondsSinceEpoch}';
      final item = Insight(
        insightId: id,
        correlationId: input.session?.correlationId ?? input.workflow?.id,
        workflowId: input.session?.workflowId ?? input.workflow?.id,
        sessionId: input.session?.sessionId,
        type: type,
        severity: severity,
        title: title,
        description: description,
        sources: sources,
        confidence: confidence,
        createdAt: now,
        updatedAt: now,
      );
      _items[id] = item;
      created.add(item);
    }

    final session = input.session;
    final workflow = input.workflow;
    final timeline = input.timelineEntries;
    final memories = input.memories;
    final recommendations = input.recommendations;

    final workflowHealthy =
        workflow != null &&
        (workflow.state == OperationalWorkflowState.inProgress ||
            workflow.state == OperationalWorkflowState.completed ||
            workflow.state == OperationalWorkflowState.waitingConfirmation);

    if (workflowHealthy &&
        session != null &&
        session.activeGoal != null &&
        session.activePlan != null) {
      add(
        type: InsightType.consistency,
        severity: InsightSeverity.info,
        title: 'Workflow consistente.',
        description:
            'Session, Goal e Plan estão alinhados ao Workflow operacional.',
        sources: [
          InsightSource(
            kind: InsightSourceKind.workflow,
            referenceIds: [workflow.id],
          ),
          InsightSource(
            kind: InsightSourceKind.session,
            referenceIds: [session.sessionId],
          ),
          const InsightSource(kind: InsightSourceKind.context),
        ],
        confidence: 0.9,
      );
    }

    final criticalRecs = recommendations
        .where(
          (r) => r.isPending && r.priority == RecommendationPriority.critical,
        )
        .toList();
    if (criticalRecs.length >= 2) {
      add(
        type: InsightType.riskAnalysis,
        severity: InsightSeverity.critical,
        title:
            'Existem duas recomendações críticas relacionadas ao mesmo evento.',
        description:
            '${criticalRecs.length} recomendações críticas pendentes no mesmo contexto.',
        sources: [
          InsightSource(
            kind: InsightSourceKind.recommendation,
            referenceIds: criticalRecs.map((r) => r.recommendationId).toList(),
          ),
          InsightSource(
            kind: InsightSourceKind.workflow,
            referenceIds: [?workflow?.id],
          ),
        ],
        confidence: 0.92,
      );
    }

    final staleCriticalMemory = memories.where(
      (m) =>
          (m.priority == MemoryPriority.critical ||
              m.priority == MemoryPriority.high) &&
          m.updatedAt.isAtSameMomentAs(m.createdAt),
    );
    if (staleCriticalMemory.isNotEmpty) {
      add(
        type: InsightType.memoryHealth,
        severity: InsightSeverity.warning,
        title: 'Há memória crítica sem atualização.',
        description:
            'Memórias de alta prioridade ainda não foram atualizadas após criação.',
        sources: [
          InsightSource(
            kind: InsightSourceKind.memory,
            referenceIds: staleCriticalMemory.map((m) => m.memoryId).toList(),
          ),
        ],
        confidence: 0.85,
      );
    }

    if (timeline.length == 1 ||
        (timeline.isNotEmpty &&
            timeline.map((e) => e.type).toSet().length < 3)) {
      add(
        type: InsightType.timelineHealth,
        severity: InsightSeverity.warning,
        title: 'Timeline apresenta lacunas.',
        description:
            'Cobertura de tipos de evento na Timeline é insuficiente para o fluxo.',
        sources: [
          InsightSource(
            kind: InsightSourceKind.timeline,
            referenceIds: timeline.map((e) => e.id).take(5).toList(),
          ),
        ],
        confidence: 0.8,
      );
    }

    if (workflow?.state == OperationalWorkflowState.blocked ||
        workflow?.state == OperationalWorkflowState.created ||
        session?.state == SessionState.paused) {
      add(
        type: InsightType.progress,
        severity: InsightSeverity.high,
        title: 'Workflow apresenta baixa evolução.',
        description:
            'Estado ${workflow?.state.labelPt ?? session?.state.labelPt} '
            'indica pouca progressão operacional.',
        sources: [
          InsightSource(
            kind: InsightSourceKind.workflow,
            referenceIds: [?workflow?.id],
          ),
          InsightSource(
            kind: InsightSourceKind.session,
            referenceIds: [?session?.sessionId],
          ),
        ],
        confidence: 0.88,
      );
    }

    if (session != null &&
        session.activeGoal != null &&
        session.activeDraftId != null) {
      add(
        type: InsightType.sessionHealth,
        severity: InsightSeverity.info,
        title: 'Contexto suficiente para continuar.',
        description:
            'Sessão possui Goal e Draft ativos; diagnóstico permite continuidade.',
        sources: [
          InsightSource(
            kind: InsightSourceKind.session,
            referenceIds: [session.sessionId],
          ),
          const InsightSource(kind: InsightSourceKind.context),
        ],
        confidence: 0.87,
      );
    }

    if (created.isEmpty && session != null) {
      add(
        type: InsightType.system,
        severity: InsightSeverity.info,
        title: 'Diagnóstico operacional estável.',
        description: 'Nenhum desvio crítico identificado nos domínios lidos.',
        sources: [
          InsightSource(
            kind: InsightSourceKind.session,
            referenceIds: [session.sessionId],
          ),
        ],
        confidence: 0.65,
      );
    }

    return List.unmodifiable(created);
  }

  @override
  List<Insight> findInsights(InsightQuery query) {
    return _items.values
        .where((i) {
          if (query.insightId != null && i.insightId != query.insightId) {
            return false;
          }
          if (query.correlationId != null &&
              i.correlationId != query.correlationId) {
            return false;
          }
          if (query.workflowId != null && i.workflowId != query.workflowId) {
            return false;
          }
          if (query.sessionId != null && i.sessionId != query.sessionId) {
            return false;
          }
          if (query.type != null && i.type != query.type) return false;
          if (query.activeOnly && !i.isActive) return false;
          return true;
        })
        .toList(growable: false);
  }

  @override
  Insight? dismissInsight(String insightId, {DateTime? at}) {
    final current = _items[insightId];
    if (current == null) return null;
    final now = (at ?? _clock()).toUtc();
    final updated = current.copyWith(dismissed: true, updatedAt: now);
    _items[insightId] = updated;
    return updated;
  }

  @override
  List<Insight> refreshInsights(InsightGenerateInput input, {DateTime? at}) {
    // Clear active (non-dismissed) and regenerate from current read-only input.
    final keepDismissed = _items.values.where((i) => i.dismissed).toList();
    _items.removeWhere((_, v) => !v.dismissed);
    final generated = generateInsights(input, at: at);
    for (final d in keepDismissed) {
      _items.putIfAbsent(d.insightId, () => d);
    }
    return generated;
  }

  @override
  InsightSummary summarize({DateTime? at}) {
    final all = _items.values.toList();
    final active = all.where((i) => i.isActive).toList();
    final warnings = active
        .where((i) => i.severity == InsightSeverity.warning)
        .length;
    final critical = active
        .where(
          (i) =>
              i.severity == InsightSeverity.critical ||
              i.severity == InsightSeverity.high,
        )
        .length;
    final dismissed = all.where((i) => i.dismissed).length;
    DateTime? last;
    for (final i in all) {
      if (last == null || i.updatedAt.isAfter(last)) last = i.updatedAt;
    }
    return InsightSummary(
      activeCount: active.length,
      warningCount: warnings,
      criticalCount: critical,
      dismissedCount: dismissed,
      lastUpdatedLabel: last?.toUtc().toIso8601String() ?? 'Nenhuma',
    );
  }
}
