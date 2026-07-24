import 'event_brain_snapshot.dart';
import 'executive_conflict.dart';
import 'executive_impact.dart';
import 'executive_insight.dart';
import 'executive_opportunity.dart';
import 'executive_priority.dart';
import 'executive_recommendation.dart';
import 'executive_risk.dart';
import 'executive_summary.dart';

/// Upstream signals already observed (read-only; never invents events).
class EventBrainUpstreamSignals {
  const EventBrainUpstreamSignals({
    this.lifecyclePhase,
    this.lifecycleHealth,
    this.lifecycleReady = false,
    this.preparationLabel,
    this.preparationScore,
    this.preparationBlocked = false,
    this.preparationReady = false,
    this.proposalReady = false,
    this.hasContract = false,
    this.agendaMeeting = false,
    this.hasVenue = false,
    this.activeEventsCount,
    this.attentionCount,
    this.criticalRiskHints = const [],
    this.priorityHints = const [],
    this.riskHints = const [],
    this.opportunityHints = const [],
    this.sources = const [],
  });

  final String? lifecyclePhase;
  final String? lifecycleHealth;
  final bool lifecycleReady;
  final String? preparationLabel;
  final int? preparationScore;
  final bool preparationBlocked;
  final bool preparationReady;
  final bool proposalReady;
  final bool hasContract;
  final bool agendaMeeting;
  final bool hasVenue;
  final int? activeEventsCount;
  final int? attentionCount;
  final List<String> criticalRiskHints;
  final List<
    ({String title, String origin, String reason, ExecutiveImpact impact})
  >
  priorityHints;
  final List<({String category, String title, String origin, String reason})>
  riskHints;
  final List<({String title, String origin, String reason})> opportunityHints;
  final List<String> sources;
}

/// Input for Event Brain consolidation.
class EventBrainAnalyzeInput {
  const EventBrainAnalyzeInput({
    required this.sourceText,
    this.proposedFields = const {},
    this.upstream = const EventBrainUpstreamSignals(),
    this.correlationId,
    this.capabilityEnabled = false,
  });

  final String sourceText;
  final Map<String, Object?> proposedFields;
  final EventBrainUpstreamSignals upstream;
  final String? correlationId;
  final bool capabilityEnabled;
}

/// FEATURE-009 — Decision Center engine (consolidates; never invents).
abstract class EventBrainEngine {
  EventBrainSnapshot? buildSnapshot(
    EventBrainAnalyzeInput input, {
    DateTime? at,
  });
}

class LocalEventBrainEngine implements EventBrainEngine {
  LocalEventBrainEngine({DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;
  final Map<String, EventBrainSnapshot> _snapshots = {};
  int _seq = 0;

  Map<String, EventBrainSnapshot> get snapshots => Map.unmodifiable(_snapshots);

  @override
  EventBrainSnapshot? buildSnapshot(
    EventBrainAnalyzeInput input, {
    DateTime? at,
  }) {
    if (!input.capabilityEnabled) return null;
    final now = (at ?? _clock()).toUtc();
    final text = input.sourceText.toLowerCase();
    final f = input.proposedFields;
    final up = input.upstream;

    final insights = <ExecutiveInsight>[];
    final priorities = <ExecutivePriority>[];
    final risksByKey = <String, ExecutiveRisk>{};
    final conflicts = <ExecutiveConflict>[];
    final opportunities = <ExecutiveOpportunity>[];

    void addRisk(
      String key,
      String category,
      String title,
      String reason,
      String origin, {
      ExecutiveImpact impact = ExecutiveImpact.high,
    }) {
      final existing = risksByKey[key];
      if (existing == null) {
        risksByKey[key] = ExecutiveRisk(
          id: 'risk-$key',
          category: category,
          title: title,
          reason: reason,
          origins: [origin],
          impact: impact,
        );
      } else if (!existing.origins.contains(origin)) {
        risksByKey[key] = ExecutiveRisk(
          id: existing.id,
          category: existing.category,
          title: existing.title,
          reason: existing.reason,
          origins: [...existing.origins, origin],
          impact: existing.impact.rank <= impact.rank
              ? existing.impact
              : impact,
        );
      }
    }

    void addPriority(
      String id,
      String title,
      String origin,
      String justification,
      ExecutiveImpact impact,
    ) {
      if (priorities.any((p) => p.title.toLowerCase() == title.toLowerCase())) {
        return;
      }
      priorities.add(
        ExecutivePriority(
          id: id,
          title: title,
          origin: origin,
          justification: justification,
          impact: impact,
        ),
      );
    }

    // --- From proposed fields / text (known facts only) ---
    final eventLabel =
        f['evento']?.toString() ??
        f['event']?.toString() ??
        f['eventName']?.toString();

    if (f['energiaPendente'] == true ||
        text.contains('energia pendente') ||
        text.contains('risco crítico') ||
        text.contains('risco critico') ||
        text.contains('infraestrutura elétrica') ||
        text.contains('infraestrutura eletrica')) {
      addRisk(
        'energia',
        'Energia',
        'Risco de energia',
        'Potência/energia ainda não confirmada no contexto conhecido.',
        'context',
        impact: ExecutiveImpact.critical,
      );
      addPriority(
        'prio-energia',
        eventLabel == null || eventLabel.trim().isEmpty
            ? 'Finalizar a infraestrutura elétrica'
            : 'Finalizar a infraestrutura elétrica do $eventLabel',
        'context',
        'Energia pendente é o maior impacto operacional conhecido.',
        ExecutiveImpact.critical,
      );
    }
    if (f['equipePendente'] == true ||
        f['equipeIncompleta'] == true ||
        text.contains('equipe incompleta') ||
        text.contains('sem equipe')) {
      addRisk(
        'equipe',
        'Equipe',
        'Risco de equipe',
        'Equipe incompleta ou ausente no contexto conhecido.',
        'context',
      );
    }
    if (f['cronogramaApertado'] == true ||
        text.contains('cronograma apertado')) {
      addRisk(
        'cronograma',
        'Cronograma',
        'Risco de cronograma',
        'Cronograma indica pressão de prazo.',
        'context',
        impact: ExecutiveImpact.medium,
      );
    }
    if (f['clienteAguardando'] == true || text.contains('cliente aguardando')) {
      addRisk(
        'cliente',
        'Cliente',
        'Risco comercial de retorno',
        'Cliente aguardando retorno.',
        'context',
        impact: ExecutiveImpact.medium,
      );
      opportunities.add(
        const ExecutiveOpportunity(
          id: 'opp-client-return',
          title: 'Cliente aguardando retorno',
          reason: 'Há janela para retomar o relacionamento comercial.',
          origin: 'context',
        ),
      );
    }
    if (f['equipamentoPendente'] == true ||
        text.contains('equipamento pendente')) {
      addRisk(
        'equipamentos',
        'Equipamentos',
        'Risco de equipamentos',
        'Equipamentos ainda pendentes.',
        'context',
        impact: ExecutiveImpact.medium,
      );
    }
    if (f['equipamentosDisponiveis'] == true ||
        text.contains('equipamentos disponíveis') ||
        text.contains('equipamentos disponiveis')) {
      opportunities.add(
        const ExecutiveOpportunity(
          id: 'opp-equipment',
          title: 'Equipamentos disponíveis',
          reason: 'Há disponibilidade conhecida de equipamentos.',
          origin: 'context',
        ),
      );
    }
    if (f['janelaNegociacao'] == true ||
        text.contains('janela livre') ||
        text.contains('janela para negociação') ||
        text.contains('janela para negociacao')) {
      opportunities.add(
        const ExecutiveOpportunity(
          id: 'opp-negotiate',
          title: 'Janela livre para negociação',
          reason: 'Contexto indica disponibilidade para negociar.',
          origin: 'context',
        ),
      );
    }

    // --- Upstream priority/risk/opportunity hints ---
    for (final h in up.priorityHints) {
      addPriority(
        'prio-${h.origin}-${h.title.hashCode.abs()}',
        h.title,
        h.origin,
        h.reason,
        h.impact,
      );
    }
    for (final h in up.riskHints) {
      addRisk(
        h.category.toLowerCase(),
        h.category,
        h.title,
        h.reason,
        h.origin,
      );
    }
    for (final h in up.opportunityHints) {
      if (!opportunities.any((o) => o.title == h.title)) {
        opportunities.add(
          ExecutiveOpportunity(
            id: 'opp-${h.origin}-${h.title.hashCode.abs()}',
            title: h.title,
            reason: h.reason,
            origin: h.origin,
          ),
        );
      }
    }
    for (final hint in up.criticalRiskHints) {
      insights.add(
        ExecutiveInsight(
          id: 'ins-crit-${hint.hashCode.abs()}',
          title: hint,
          origin: 'upstream',
          reason: 'Sinal crítico consolidado das fontes consultadas.',
          impact: ExecutiveImpact.critical,
        ),
      );
    }

    // --- Conflicts (cross-module; never resolves) ---
    final lifeReady =
        up.lifecycleReady ||
        (up.lifecyclePhase?.toUpperCase().contains('READY') ?? false) ||
        text.contains('lifecycle ready') ||
        text.contains('lifecycle diz ready');
    final prepBlocked =
        up.preparationBlocked ||
        up.preparationLabel == 'BLOCKED' ||
        text.contains('preparation blocked') ||
        text.contains('preparation diz blocked');
    final prepReady =
        up.preparationReady ||
        up.preparationLabel == 'READY' ||
        text.contains('pronto para montagem');

    if (lifeReady && prepBlocked) {
      conflicts.add(
        const ExecutiveConflict(
          id: 'conflict-life-prep',
          title: 'Lifecycle READY vs Preparation BLOCKED',
          reason:
              'Lifecycle sinaliza prontidão enquanto Preparation indica bloqueio.',
          leftOrigin: 'Lifecycle',
          rightOrigin: 'Preparation',
          leftClaim: 'READY',
          rightClaim: 'BLOCKED',
        ),
      );
    }

    final proposalReady =
        up.proposalReady ||
        f['proposalReady'] == true ||
        text.contains('proposta pronta') ||
        text.contains('pronto para proposta');
    final hasContract =
        up.hasContract ||
        f['hasContract'] == true ||
        f['contrato'] != null ||
        text.contains('contrato assinado');
    final noContract =
        !hasContract &&
        (f['contratoInexistente'] == true ||
            text.contains('contrato inexistente') ||
            text.contains('sem contrato') ||
            proposalReady);

    if (proposalReady && noContract && !hasContract) {
      conflicts.add(
        const ExecutiveConflict(
          id: 'conflict-proposal-contract',
          title: 'Proposal pronta vs contrato inexistente',
          reason:
              'Há sinal de proposta pronta sem evidência de contrato conhecido.',
          leftOrigin: 'Proposal',
          rightOrigin: 'Contract',
          leftClaim: 'READY',
          rightClaim: 'MISSING',
        ),
      );
      if (!opportunities.any((o) => o.id == 'opp-proposal')) {
        opportunities.add(
          const ExecutiveOpportunity(
            id: 'opp-proposal',
            title: 'Evento pronto para proposta',
            reason: 'Contexto comercial indica prontidão de proposta.',
            origin: 'Proposal',
          ),
        );
      }
    }

    final agendaMeeting =
        up.agendaMeeting ||
        f['agendaReuniao'] == true ||
        text.contains('agenda marca reunião') ||
        text.contains('agenda marca reuniao') ||
        text.contains('reunião na agenda');
    final hasVenue =
        up.hasVenue ||
        f['local'] != null ||
        f['venue'] != null ||
        f['localConfirmado'] == true ||
        text.contains('local confirmado');
    final noVenue =
        !hasVenue &&
        (f['localPendente'] == true ||
            text.contains('sem local') ||
            text.contains('evento não possui local') ||
            text.contains('evento nao possui local'));

    if (agendaMeeting && noVenue) {
      conflicts.add(
        const ExecutiveConflict(
          id: 'conflict-agenda-venue',
          title: 'Agenda com reunião vs evento sem local',
          reason:
              'Agenda indica reunião, mas não há evidência de local confirmado.',
          leftOrigin: 'Agenda',
          rightOrigin: 'Venue',
          leftClaim: 'MEETING',
          rightClaim: 'MISSING',
        ),
      );
    }

    // Sort priorities by impact
    priorities.sort((a, b) => a.impact.rank.compareTo(b.impact.rank));

    // Recommendations from top priorities / conflicts
    final recommendations = <ExecutiveRecommendation>[];
    var prio = 1;
    void addRec(String id, String label, String reason, [String? origin]) {
      if (recommendations.any((r) => r.label == label)) return;
      recommendations.add(
        ExecutiveRecommendation(
          id: id,
          priority: prio++,
          label: label,
          reason: reason,
          origin: origin,
        ),
      );
    }

    for (final p in priorities.take(3)) {
      addRec('rec-${p.id}', 'Tratar: ${p.title}.', p.justification, p.origin);
    }
    for (final c in conflicts.take(2)) {
      addRec(
        'rec-${c.id}',
        'Investigar inconsistência: ${c.title}.',
        c.reason,
        '${c.leftOrigin}/${c.rightOrigin}',
      );
    }
    if (recommendations.isEmpty) {
      addRec(
        'rec-stable',
        'Manter monitoramento executivo — sem decisões urgentes conhecidas.',
        'Nenhuma prioridade ou conflito conhecido no momento.',
      );
    }

    final risks = risksByKey.values.toList()
      ..sort((a, b) => a.impact.rank.compareTo(b.impact.rank));

    final active =
        up.activeEventsCount ??
        _intField(f, 'activeEvents') ??
        _intField(f, 'eventosAtivos') ??
        (eventLabel != null ? 1 : 0);
    final attention =
        up.attentionCount ??
        priorities
                .where(
                  (p) =>
                      p.impact == ExecutiveImpact.critical ||
                      p.impact == ExecutiveImpact.high,
                )
                .length +
            conflicts.length;
    final readySetup = prepReady
        ? 1
        : (text.contains('pronto para montagem') ? 1 : 0);
    final critical =
        risks.where((r) => r.impact == ExecutiveImpact.critical).length +
        (text.contains('risco crítico') || text.contains('risco critico')
            ? 1
            : 0);

    final top = priorities.isNotEmpty ? priorities.first.title : null;
    final summary = _summary(
      active: active,
      attention: attention,
      readySetup: readySetup,
      critical: critical.clamp(0, 99),
      topPriority: top,
    );

    if (up.sources.isNotEmpty) {
      insights.add(
        ExecutiveInsight(
          id: 'ins-sources',
          title: 'Fontes consultadas',
          origin: 'EventBrain',
          reason: up.sources.join(', '),
          impact: ExecutiveImpact.low,
        ),
      );
    }

    _seq++;
    final id = input.correlationId ?? 'brain-$_seq';
    final snap = EventBrainSnapshot(
      summary: summary,
      insights: insights,
      priorities: priorities,
      risks: risks,
      conflicts: conflicts,
      opportunities: opportunities,
      recommendations: recommendations,
      generatedAt: now,
      sourcesConsulted: up.sources,
    );
    _snapshots[id] = snap;
    return snap;
  }

  int? _intField(Map<String, Object?> f, String key) {
    final v = f[key];
    if (v is int) return v;
    if (v is String) return int.tryParse(v);
    return null;
  }

  ExecutiveSummary _summary({
    required int active,
    required int attention,
    required int readySetup,
    required int critical,
    required String? topPriority,
  }) {
    final buf = StringBuffer();
    if (active <= 0) {
      buf.write('Não há eventos ativos conhecidos no momento. ');
    } else {
      buf.write(
        'Existem $active evento${active == 1 ? '' : 's'} ativo${active == 1 ? '' : 's'}. ',
      );
    }
    if (attention > 0) {
      buf.write('$attention precis${attention == 1 ? 'a' : 'am'} de atenção. ');
    } else {
      buf.write('Nenhum item conhecido exige atenção imediata. ');
    }
    if (readySetup > 0) {
      buf.write('$readySetup está pronto para montagem. ');
    }
    if (critical > 0) {
      buf.write('$critical possui risco crítico. ');
    }
    if (topPriority != null) {
      buf.write('A prioridade do dia é ${topPriority.toLowerCase()}.');
    } else {
      buf.write('Não há prioridade executiva crítica conhecida.');
    }
    return ExecutiveSummary(
      text: buf.toString().trim(),
      activeEventsCount: active,
      attentionCount: attention,
      readyForSetupCount: readySetup,
      criticalRiskCount: critical,
      topPriorityLabel: topPriority,
    );
  }
}
