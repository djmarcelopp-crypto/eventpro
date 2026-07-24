import '../insights/insight.dart';
import '../insights/insight_severity.dart';
import '../memories/memory_entry.dart';
import '../memories/memory_priority.dart';
import '../recommendations/recommendation.dart';
import '../recommendations/recommendation_priority.dart';
import '../safe_actions/safe_action_status.dart';
import '../session/assistant_session.dart';
import '../session/session_state.dart';
import '../workflows/workflow.dart';
import '../workflows/workflow_state.dart';
import 'intelligence_snapshot.dart';
import 'intelligence_state.dart';
import 'intelligence_summary.dart';
import 'operational_intelligence.dart';

/// Query for [LocalOperationalIntelligenceEngine.findOperationalState].
class OperationalStateQuery {
  const OperationalStateQuery({
    this.stateId,
    this.correlationId,
    this.sessionId,
    this.workflowId,
  });

  final String? stateId;
  final String? correlationId;
  final String? sessionId;
  final String? workflowId;
}

/// CP-2 — orchestrates existing engines into one operational view (read-only).
abstract class OperationalIntelligenceEngine {
  OperationalIntelligence? buildOperationalState(
    OperationalIntelligenceSnapshot snapshot, {
    DateTime? at,
  });

  OperationalIntelligence? refreshOperationalState(
    OperationalIntelligenceSnapshot snapshot, {
    DateTime? at,
  });

  List<OperationalIntelligence> findOperationalState(
    OperationalStateQuery query,
  );

  IntelligenceSummary summarize({DateTime? at});
}

class LocalOperationalIntelligenceEngine
    implements OperationalIntelligenceEngine {
  LocalOperationalIntelligenceEngine({DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;
  final Map<String, OperationalIntelligence> _items = {};
  int _seq = 0;

  Map<String, OperationalIntelligence> get items => Map.unmodifiable(_items);

  @override
  OperationalIntelligence? buildOperationalState(
    OperationalIntelligenceSnapshot snapshot, {
    DateTime? at,
  }) {
    final now = (at ?? _clock()).toUtc();
    final state = _deriveState(snapshot, now);
    _seq++;
    final id = 'opint-$_seq-${now.millisecondsSinceEpoch}';
    final item = OperationalIntelligence(
      intelligenceId: id,
      state: OperationalState(
        stateId: id,
        correlationId: state.correlationId,
        sessionId: state.sessionId,
        workflowId: state.workflowId,
        overallStatus: state.overallStatus,
        workflowHealth: state.workflowHealth,
        sessionHealth: state.sessionHealth,
        riskLevel: state.riskLevel,
        pendingActions: state.pendingActions,
        criticalItems: state.criticalItems,
        nextSuggestedStep: state.nextSuggestedStep,
        confidence: state.confidence,
        generatedAt: now,
        headline: state.headline,
      ),
      snapshot: OperationalIntelligenceSnapshot(
        generatedAt: now,
        conversationText: snapshot.conversationText,
        session: snapshot.session,
        context: snapshot.context,
        memories: snapshot.memories,
        workflow: snapshot.workflow,
        timelineEntries: snapshot.timelineEntries,
        recommendations: snapshot.recommendations,
        insights: snapshot.insights,
        safeActions: snapshot.safeActions,
      ),
    );
    _items[id] = item;
    return item;
  }

  @override
  OperationalIntelligence? refreshOperationalState(
    OperationalIntelligenceSnapshot snapshot, {
    DateTime? at,
  }) {
    _items.clear();
    return buildOperationalState(snapshot, at: at);
  }

  @override
  List<OperationalIntelligence> findOperationalState(
    OperationalStateQuery query,
  ) {
    return _items.values
        .where((i) {
          final s = i.state;
          if (query.stateId != null && s.stateId != query.stateId) return false;
          if (query.correlationId != null &&
              s.correlationId != query.correlationId) {
            return false;
          }
          if (query.sessionId != null && s.sessionId != query.sessionId) {
            return false;
          }
          if (query.workflowId != null && s.workflowId != query.workflowId) {
            return false;
          }
          return true;
        })
        .toList(growable: false);
  }

  @override
  IntelligenceSummary summarize({DateTime? at}) {
    final latest = _latest();
    if (latest == null) {
      return const IntelligenceSummary(
        overallStatusLabel: 'HEALTHY',
        workflowLabel: 'HEALTHY',
        sessionLabel: 'HEALTHY',
        criticalMemories: 0,
        criticalRecommendations: 0,
        criticalInsights: 0,
        pendingCount: 0,
        nextStepLabel: 'Nenhuma',
        headline: 'Estado operacional saudável.',
      );
    }
    final snap = latest.snapshot;
    return IntelligenceSummary.fromState(
      latest.state,
      criticalMemories: _criticalMemories(snap.memories).length,
      criticalRecommendations: _criticalRecs(snap.recommendations).length,
      criticalInsights: _criticalInsights(snap.insights).length,
    );
  }

  OperationalIntelligence? _latest() {
    OperationalIntelligence? best;
    for (final i in _items.values) {
      if (best == null || i.state.generatedAt.isAfter(best.state.generatedAt)) {
        best = i;
      }
    }
    return best;
  }

  OperationalState _deriveState(
    OperationalIntelligenceSnapshot snap,
    DateTime now,
  ) {
    final session = snap.session;
    final workflow = snap.workflow;
    final criticalMemories = _criticalMemories(snap.memories);
    final criticalRecs = _criticalRecs(snap.recommendations);
    final criticalInsights = _criticalInsights(snap.insights);
    final pendingSafe = snap.safeActions
        .where(
          (a) =>
              a.status == SafeActionRequestStatus.waitingConfirmation ||
              a.status == SafeActionRequestStatus.readyForExecution,
        )
        .toList();
    final pendingRecs = snap.recommendations.where((r) => r.isPending).toList();

    final workflowHealth = _workflowHealth(workflow);
    final sessionHealth = _sessionHealth(session);

    final criticalItems =
        criticalMemories.length +
        criticalRecs.length +
        criticalInsights.length +
        (workflow?.state == OperationalWorkflowState.blocked ? 1 : 0);

    final pendingActions = pendingSafe.length + pendingRecs.length;

    var overall = OverallStatus.healthy;
    if (criticalItems >= 2 ||
        criticalInsights.any((i) => i.severity == InsightSeverity.critical) ||
        criticalRecs.length >= 2 ||
        workflow?.state == OperationalWorkflowState.blocked) {
      overall = OverallStatus.critical;
    } else if (criticalItems >= 1 ||
        workflowHealth == OverallStatus.warning ||
        sessionHealth == OverallStatus.warning ||
        criticalInsights.any((i) => i.severity == InsightSeverity.high)) {
      overall = OverallStatus.warning;
    } else if (pendingActions > 0 ||
        workflowHealth == OverallStatus.attention ||
        sessionHealth == OverallStatus.attention) {
      overall = OverallStatus.attention;
    }

    final risk = overall.rank >= OverallStatus.warning.rank
        ? overall
        : (pendingActions > 0
              ? OverallStatus.attention
              : OverallStatus.healthy);

    final headline = _headline(
      overall: overall,
      workflow: workflow,
      pendingActions: pendingActions,
      pendingRecs: pendingRecs,
      criticalMemories: criticalMemories,
      session: session,
    );

    final next = pendingRecs.isNotEmpty
        ? pendingRecs.first.title
        : (workflow?.currentStep?.title ??
              (session?.activeGoal != null
                  ? 'Contexto suficiente para continuar.'
                  : 'Aguardar próximo input do usuário'));

    var confidence = 0.55;
    if (session != null) confidence += 0.1;
    if (workflow != null) confidence += 0.1;
    if (snap.memories.isNotEmpty) confidence += 0.05;
    if (snap.recommendations.isNotEmpty) confidence += 0.05;
    if (snap.insights.isNotEmpty) confidence += 0.05;
    if (snap.context != null) confidence += 0.05;
    if (confidence > 0.95) confidence = 0.95;

    return OperationalState(
      correlationId: session?.correlationId ?? workflow?.id,
      sessionId: session?.sessionId,
      workflowId: session?.workflowId ?? workflow?.id,
      overallStatus: overall,
      workflowHealth: workflowHealth,
      sessionHealth: sessionHealth,
      riskLevel: risk,
      pendingActions: pendingActions,
      criticalItems: criticalItems,
      nextSuggestedStep: next,
      confidence: confidence,
      generatedAt: now,
      headline: headline,
    );
  }

  OverallStatus _workflowHealth(OperationalWorkflow? workflow) {
    if (workflow == null) return OverallStatus.attention;
    return switch (workflow.state) {
      OperationalWorkflowState.blocked => OverallStatus.critical,
      OperationalWorkflowState.cancelled => OverallStatus.warning,
      OperationalWorkflowState.created => OverallStatus.attention,
      OperationalWorkflowState.waitingConfirmation => OverallStatus.attention,
      OperationalWorkflowState.inProgress ||
      OperationalWorkflowState.completed => OverallStatus.healthy,
    };
  }

  OverallStatus _sessionHealth(AssistantSession? session) {
    if (session == null) return OverallStatus.attention;
    return switch (session.state) {
      SessionState.paused || SessionState.expired => OverallStatus.warning,
      SessionState.cancelled => OverallStatus.warning,
      SessionState.waitingConfirmation ||
      SessionState.created => OverallStatus.attention,
      SessionState.active || SessionState.completed => OverallStatus.healthy,
    };
  }

  List<MemoryEntry> _criticalMemories(List<MemoryEntry> memories) => memories
      .where(
        (m) =>
            m.priority == MemoryPriority.critical ||
            m.priority == MemoryPriority.high,
      )
      .toList();

  List<Recommendation> _criticalRecs(List<Recommendation> recs) => recs
      .where(
        (r) =>
            r.isPending &&
            (r.priority == RecommendationPriority.critical ||
                r.priority == RecommendationPriority.high),
      )
      .toList();

  List<Insight> _criticalInsights(List<Insight> insights) => insights
      .where(
        (i) =>
            i.isActive &&
            (i.severity == InsightSeverity.critical ||
                i.severity == InsightSeverity.high),
      )
      .toList();

  String _headline({
    required OverallStatus overall,
    required OperationalWorkflow? workflow,
    required int pendingActions,
    required List<Recommendation> pendingRecs,
    required List<MemoryEntry> criticalMemories,
    required AssistantSession? session,
  }) {
    if (overall == OverallStatus.healthy &&
        session?.activeGoal != null &&
        pendingActions == 0) {
      return 'Estado operacional saudável.';
    }
    if (pendingActions >= 2) {
      return 'Há duas pendências críticas.';
    }
    if (workflow?.state == OperationalWorkflowState.blocked ||
        workflow?.state == OperationalWorkflowState.created) {
      return 'Workflow parado.';
    }
    if (pendingRecs.isNotEmpty) {
      return 'Existem recomendações aguardando decisão.';
    }
    final expiring = criticalMemories.where((m) => m.expiresAt != null);
    if (expiring.isNotEmpty) {
      return 'Memórias críticas expirando.';
    }
    if (session?.activeGoal != null || session?.activeDraftId != null) {
      return 'Contexto suficiente para continuar.';
    }
    return switch (overall) {
      OverallStatus.critical => 'Há duas pendências críticas.',
      OverallStatus.warning => 'Workflow parado.',
      OverallStatus.attention => 'Existem recomendações aguardando decisão.',
      OverallStatus.healthy => 'Estado operacional saudável.',
    };
  }
}
