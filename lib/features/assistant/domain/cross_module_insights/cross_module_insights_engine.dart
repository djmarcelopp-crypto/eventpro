import '../commercial/commercial.dart';
import '../context_memory/context_memory.dart';
import '../daily_operations/daily_operations.dart';
import '../event_brain/event_brain.dart';
import '../event_preparation/event_preparation.dart';
import '../executive_timeline/executive_timeline.dart';
import '../intelligence/intelligence.dart';
import '../lifecycle/lifecycle.dart';
import '../proposal/proposal.dart';
import 'cross_module_insight.dart';
import 'cross_module_insights_model.dart';
import 'insight_evidence.dart';
import 'insight_group.dart';
import 'insight_relationship.dart';
import 'insight_severity.dart';
import 'insight_source.dart';

/// FEATURE-013 — input of already-known module snapshots (no DB).
class CrossModuleInsightsBuildInput {
  const CrossModuleInsightsBuildInput({
    this.lifecycle,
    this.preparation,
    this.daily,
    this.brain,
    this.commercial,
    this.proposal,
    this.operational,
    this.executiveTimeline,
    this.conversationContext,
    this.proposedFields = const {},
  });

  final LifecycleSnapshot? lifecycle;
  final PreparationSnapshot? preparation;
  final DailyOperationSnapshot? daily;
  final EventBrainSnapshot? brain;
  final CommercialSnapshot? commercial;
  final ProposalSnapshot? proposal;
  final OperationalIntelligenceHandoff? operational;
  final ExecutiveTimeline? executiveTimeline;
  final ConversationContext? conversationContext;
  final Map<String, Object?> proposedFields;
}

/// FEATURE-013 — correlates existing snapshots only (never invents facts).
class LocalCrossModuleInsightsEngine {
  LocalCrossModuleInsightsEngine({DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;
  int _seq = 0;

  CrossModuleInsights build(CrossModuleInsightsBuildInput input) {
    _seq++;
    final now = _clock().toUtc();
    final raw = <CrossModuleInsight>[];

    _lifecycleVsPreparation(input, raw);
    _proposalVsPreparation(input, raw);
    _dailyVsAgenda(input, raw);
    _commercialVsProposal(input, raw);
    _brainConflictsEcho(input, raw);
    _timelineVsPreparation(input, raw);
    _contextMemoryVsDaily(input, raw);

    final deduped = _dedupe(raw);
    final ranked = _rank(deduped);
    final groups = _group(ranked);
    final sources = <InsightSource>{
      for (final i in ranked) ...i.sources,
    }.toList()..sort((a, b) => a.name.compareTo(b.name));

    return CrossModuleInsights(
      id: 'cmi-$_seq-${now.millisecondsSinceEpoch}',
      generatedAt: now,
      insights: ranked,
      groups: groups,
      sourcesUsed: sources,
      empty: ranked.isEmpty,
    );
  }

  void _lifecycleVsPreparation(
    CrossModuleInsightsBuildInput input,
    List<CrossModuleInsight> out,
  ) {
    final life = input.lifecycle;
    final prep = input.preparation;
    if (life == null || prep == null) return;

    final lifecycleReady =
        life.health.level == EventHealthLevel.excellent ||
        life.health.level == EventHealthLevel.good ||
        life.blockers.isEmpty &&
            (life.lifecycle.currentPhase == EventPhaseKind.preSetup ||
                life.lifecycle.currentPhase == EventPhaseKind.setup ||
                life.lifecycle.currentPhase == EventPhaseKind.planning);
    final prepBlocked =
        prep.readiness.blockedCount > 0 ||
        prep.readiness.label.toUpperCase() == 'BLOCKED';

    if (lifecycleReady && prepBlocked) {
      out.add(
        CrossModuleInsight(
          id: 'cmi-life-prep-blocked',
          title: 'Lifecycle pronto vs Preparation bloqueada',
          description:
              'Ciclo de vida indica prontidão, mas a preparação está bloqueada.',
          relationship: InsightRelationship.operationalInconsistency,
          severity: InsightSeverity.critical,
          evidences: [
            InsightEvidence(
              id: 'ev-life',
              source: InsightSource.lifecycle,
              claim:
                  'Fase ${life.lifecycle.currentPhase.labelPt} · health ${life.health.level.labelPt}',
            ),
            InsightEvidence(
              id: 'ev-prep',
              source: InsightSource.preparation,
              claim:
                  'Prontidão ${prep.readiness.scorePercent}% (${prep.readiness.label})',
            ),
          ],
          sources: const [InsightSource.lifecycle, InsightSource.preparation],
        ),
      );
    }
  }

  void _proposalVsPreparation(
    CrossModuleInsightsBuildInput input,
    List<CrossModuleInsight> out,
  ) {
    final proposal = input.proposal;
    final prep = input.preparation;
    if (proposal == null || prep == null) return;

    final proposalReady =
        proposal.readiness.score >= 75 ||
        proposal.readiness.stage == ProposalStage.readyForProposal ||
        proposal.readiness.stage == ProposalStage.proposalSent ||
        proposal.readiness.stage == ProposalStage.closed;
    final prepBlocked =
        prep.readiness.blockedCount > 0 ||
        prep.readiness.label.toUpperCase() == 'BLOCKED';

    if (proposalReady && prepBlocked) {
      out.add(
        CrossModuleInsight(
          id: 'cmi-prop-prep',
          title: 'Proposta avançada com preparação bloqueada',
          description:
              'Proposta em estágio avançado enquanto a preparação permanece bloqueada.',
          relationship: InsightRelationship.readinessGap,
          severity: InsightSeverity.high,
          evidences: [
            InsightEvidence(
              id: 'ev-prop',
              source: InsightSource.proposal,
              claim:
                  'Stage ${proposal.readiness.stage.labelPt} · score ${proposal.readiness.score}',
            ),
            InsightEvidence(
              id: 'ev-prep2',
              source: InsightSource.preparation,
              claim: 'Preparation ${prep.readiness.label}',
            ),
          ],
          sources: const [InsightSource.proposal, InsightSource.preparation],
        ),
      );
    }
  }

  void _dailyVsAgenda(
    CrossModuleInsightsBuildInput input,
    List<CrossModuleInsight> out,
  ) {
    final daily = input.daily;
    if (daily == null) return;

    final hasPriority =
        daily.priorities.any((p) => p.title.isNotEmpty) ||
        daily.alerts.any(
          (a) =>
              a.severity.toUpperCase().contains('CRIT') ||
              a.severity.toUpperCase().contains('HIGH'),
        );
    final agendaBusy =
        daily.eventsToday.length >= 2 ||
        (input.proposedFields['eventsToday'] is List &&
            (input.proposedFields['eventsToday'] as List).length >= 2) ||
        input.proposedFields['agendaOcupada'] == true;

    if (hasPriority && agendaBusy) {
      out.add(
        CrossModuleInsight(
          id: 'cmi-daily-agenda',
          title: 'Prioridade do dia com agenda ocupada',
          description:
              'Há prioridade/alerta no Daily e a agenda já está ocupada.',
          relationship: InsightRelationship.executionConflict,
          severity: InsightSeverity.high,
          evidences: [
            InsightEvidence(
              id: 'ev-daily',
              source: InsightSource.daily,
              claim:
                  'Prioridades ${daily.priorities.length} · alertas ${daily.alerts.length}',
            ),
            InsightEvidence(
              id: 'ev-agenda',
              source: InsightSource.daily,
              claim: 'Eventos hoje: ${daily.eventsToday.length}',
            ),
          ],
          sources: const [InsightSource.daily],
        ),
      );
    }
  }

  void _commercialVsProposal(
    CrossModuleInsightsBuildInput input,
    List<CrossModuleInsight> out,
  ) {
    final commercial = input.commercial;
    final proposal = input.proposal;
    final fields = input.proposedFields;

    final waitingClient =
        fields['clienteAguardando'] == true ||
        (commercial?.summary.overallSituation.toLowerCase().contains(
              'aguard',
            ) ??
            false) ||
        proposal?.readiness.stage == ProposalStage.waitingClient;
    final proposalReady =
        proposal != null &&
        (proposal.readiness.score >= 75 ||
            proposal.readiness.stage == ProposalStage.readyForProposal ||
            proposal.readiness.stage == ProposalStage.proposalSent);

    if (waitingClient && proposalReady) {
      out.add(
        CrossModuleInsight(
          id: 'cmi-comm-prop',
          title: 'Cliente aguardando com proposta pronta',
          description:
              'Sinal comercial de espera do cliente com proposta em prontidão.',
          relationship: InsightRelationship.commercialOpportunity,
          severity: InsightSeverity.medium,
          evidences: [
            InsightEvidence(
              id: 'ev-comm',
              source: InsightSource.commercial,
              claim:
                  commercial?.summary.overallSituation ?? 'clienteAguardando',
            ),
            InsightEvidence(
              id: 'ev-prop3',
              source: InsightSource.proposal,
              claim:
                  'Proposal ${proposal.readiness.stage.labelPt} · ${proposal.readiness.score}',
            ),
          ],
          sources: const [InsightSource.commercial, InsightSource.proposal],
        ),
      );
    }
  }

  void _brainConflictsEcho(
    CrossModuleInsightsBuildInput input,
    List<CrossModuleInsight> out,
  ) {
    final brain = input.brain;
    if (brain == null || brain.conflicts.isEmpty) return;
    for (var i = 0; i < brain.conflicts.length; i++) {
      final c = brain.conflicts[i];
      out.add(
        CrossModuleInsight(
          id: 'cmi-brain-conf-$i',
          title: c.title,
          description: c.reason,
          relationship: InsightRelationship.operationalInconsistency,
          severity: InsightSeverity.high,
          evidences: [
            InsightEvidence(
              id: 'ev-brain-$i',
              source: InsightSource.brain,
              claim: '${c.leftOrigin} vs ${c.rightOrigin}',
            ),
          ],
          sources: const [InsightSource.brain],
        ),
      );
    }
  }

  void _timelineVsPreparation(
    CrossModuleInsightsBuildInput input,
    List<CrossModuleInsight> out,
  ) {
    final tl = input.executiveTimeline;
    final prep = input.preparation;
    if (tl == null || prep == null || tl.empty) return;
    final hasAttention = tl.entries.any(
      (e) =>
          e.status.labelPt == 'ATTENTION' || e.priority.labelPt == 'CRITICAL',
    );
    final prepBlocked =
        prep.readiness.blockedCount > 0 ||
        prep.readiness.label.toUpperCase() == 'BLOCKED';
    if (hasAttention && prepBlocked) {
      out.add(
        CrossModuleInsight(
          id: 'cmi-tl-prep',
          title: 'Timeline com atenção e preparação bloqueada',
          description:
              'A timeline executiva já mostra atenção crítica junto à preparação bloqueada.',
          relationship: InsightRelationship.readinessGap,
          severity: InsightSeverity.high,
          evidences: [
            InsightEvidence(
              id: 'ev-tl',
              source: InsightSource.executiveTimeline,
              claim: '${tl.entries.length} entradas na timeline',
            ),
            InsightEvidence(
              id: 'ev-prep3',
              source: InsightSource.preparation,
              claim: prep.readiness.label,
            ),
          ],
          sources: const [
            InsightSource.executiveTimeline,
            InsightSource.preparation,
          ],
        ),
      );
    }
  }

  void _contextMemoryVsDaily(
    CrossModuleInsightsBuildInput input,
    List<CrossModuleInsight> out,
  ) {
    final ctx = input.conversationContext;
    final daily = input.daily;
    if (ctx == null || daily == null) return;
    final hasTeam = ctx.session.currentTeam != null;
    final teamAlert = daily.alerts.any(
      (a) =>
          a.title.toLowerCase().contains('equipe') ||
          a.reason.toLowerCase().contains('equipe'),
    );
    if (hasTeam && teamAlert) {
      out.add(
        CrossModuleInsight(
          id: 'cmi-ctx-daily-team',
          title: 'Contexto de equipe com alerta diário',
          description:
              'Context Memory aponta equipe ativa e o Daily registra alerta relacionado.',
          relationship: InsightRelationship.executionConflict,
          severity: InsightSeverity.medium,
          evidences: [
            InsightEvidence(
              id: 'ev-ctx',
              source: InsightSource.contextMemory,
              claim: 'Equipe: ${ctx.session.currentTeam!.label}',
            ),
            InsightEvidence(
              id: 'ev-daily2',
              source: InsightSource.daily,
              claim: 'Alerta de equipe no Daily',
            ),
          ],
          sources: const [InsightSource.contextMemory, InsightSource.daily],
        ),
      );
    }
  }

  List<CrossModuleInsight> _dedupe(List<CrossModuleInsight> list) {
    final seen = <String>{};
    final out = <CrossModuleInsight>[];
    for (final i in list) {
      if (seen.add(i.dedupeKey)) out.add(i);
    }
    return out;
  }

  List<CrossModuleInsight> _rank(List<CrossModuleInsight> list) {
    final copy = List<CrossModuleInsight>.of(list);
    copy.sort((a, b) {
      final s = a.severity.sortRank.compareTo(b.severity.sortRank);
      if (s != 0) return s;
      final r = a.relationship.name.compareTo(b.relationship.name);
      if (r != 0) return r;
      return a.id.compareTo(b.id);
    });
    return copy;
  }

  List<InsightGroup> _group(List<CrossModuleInsight> ranked) {
    final map = <InsightRelationship, List<CrossModuleInsight>>{};
    for (final i in ranked) {
      map.putIfAbsent(i.relationship, () => []).add(i);
    }
    final keys = map.keys.toList()..sort((a, b) => a.name.compareTo(b.name));
    return [
      for (final k in keys)
        InsightGroup(
          id: 'grp-${k.name}',
          relationship: k,
          label: k.labelPt,
          insights: map[k]!,
        ),
    ];
  }
}
