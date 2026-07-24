import 'event_blocker.dart';
import 'event_dependency.dart';
import 'event_health.dart';
import 'event_health_level.dart';
import 'event_lifecycle.dart';
import 'event_lifecycle_status.dart';
import 'event_milestone.dart';
import 'event_next_action.dart';
import 'event_phase.dart';
import 'event_phase_kind.dart';
import 'event_progress.dart';
import 'event_risk.dart';
import 'lifecycle_snapshot.dart';
import 'lifecycle_summary.dart';
import 'lifecycle_timeline.dart';

/// Input for lifecycle analysis (read-only known fields + optional upstream %).
class LifecycleAnalyzeInput {
  const LifecycleAnalyzeInput({
    required this.sourceText,
    this.proposedFields = const {},
    this.commercialPercent,
    this.operationalPercent,
    this.proposalPercent,
    this.checklistPercent,
    this.correlationId,
    this.sessionId,
    this.capabilityEnabled = false,
  });

  final String sourceText;
  final Map<String, Object?> proposedFields;
  final int? commercialPercent;
  final int? operationalPercent;
  final int? proposalPercent;
  final int? checklistPercent;
  final String? correlationId;
  final String? sessionId;
  final bool capabilityEnabled;
}

/// FEATURE-005 — event lifecycle engine (observe only; never automates).
abstract class LifecycleEngine {
  LifecycleSnapshot? buildSnapshot(LifecycleAnalyzeInput input, {DateTime? at});
}

class LocalLifecycleEngine implements LifecycleEngine {
  LocalLifecycleEngine({DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;
  final Map<String, LifecycleSnapshot> _snapshots = {};
  int _seq = 0;

  Map<String, LifecycleSnapshot> get snapshots => Map.unmodifiable(_snapshots);

  @override
  LifecycleSnapshot? buildSnapshot(
    LifecycleAnalyzeInput input, {
    DateTime? at,
  }) {
    if (!input.capabilityEnabled) return null;
    final now = (at ?? _clock()).toUtc();
    final f = input.proposedFields;
    final text = input.sourceText.toLowerCase();

    String? pick(List<String> keys) {
      for (final k in keys) {
        final v = f[k];
        if (v == null) continue;
        final s = v.toString().trim();
        if (s.isNotEmpty && s.toUpperCase() != 'TBD') return s;
      }
      return null;
    }

    bool filled(String? v) => v != null && v.trim().isNotEmpty;

    final client = pick(const ['client', 'cliente', 'customer']);
    final event = pick(const ['event', 'evento', 'title']);
    final venue = pick(const ['venue', 'local', 'location']);
    final date = pick(const ['date', 'data']);
    final time = pick(const ['time', 'horario', 'horário']);
    final power = pick(const ['power', 'energia', 'potencia', 'potência']);
    final team = pick(const ['team', 'equipe']);
    final equipment = pick(const ['equipment', 'equipamentos']);
    final owner = pick(const ['owner', 'responsavel', 'responsável']);
    final contract = pick(const ['contract', 'contrato']);
    final setup = pick(const ['setup', 'montagem']);
    final phaseHint = pick(const ['phase', 'fase', 'stage'])?.toUpperCase();

    final knownCore = [
      client,
      event,
      venue,
      date,
      time,
      power,
      team,
      equipment,
      owner,
    ].where(filled).length;

    final current = _inferPhase(
      phaseHint: phaseHint,
      text: text,
      knownCore: knownCore,
      hasContract: filled(contract),
      hasSetup: filled(setup),
      proposalPercent: input.proposalPercent,
    );

    final phases = _buildPhases(current: current, knownCore: knownCore);
    final pending = <String>[];
    if (!filled(client)) pending.add('Cliente não informado.');
    if (!filled(event)) pending.add('Evento não informado.');
    if (!filled(venue)) pending.add('Local não confirmado.');
    if (!filled(date)) pending.add('Data não informada.');
    if (!filled(time)) pending.add('Horário não informado.');
    if (!filled(power)) pending.add('Energia desconhecida.');
    if (!filled(team)) pending.add('Equipe incompleta.');
    if (!filled(equipment)) pending.add('Equipamentos pendentes.');
    if (!filled(owner)) pending.add('Responsável ausente.');
    if (text.contains('documento') && !filled(contract)) {
      pending.add('Documento ausente.');
    }
    if (text.contains('sem resposta') ||
        text.contains('cliente sem resposta')) {
      pending.add('Cliente sem resposta.');
    }

    final blockers = _blockers(
      venue: venue,
      power: power,
      team: team,
      equipment: equipment,
      text: text,
      contract: contract,
    );
    final dependencies = _dependencies(
      hasVenue: filled(venue),
      hasPower: filled(power),
      hasTeam: filled(team),
      hasSetup: filled(setup),
      hasContract: filled(contract),
      hasOwner: filled(owner),
    );
    final risks = _risks(blockers: blockers, pending: pending, date: date);
    final milestones = _milestones(current: current, knownCore: knownCore);
    final progress = _progress(
      knownCore: knownCore,
      commercialPercent: input.commercialPercent,
      operationalPercent: input.operationalPercent,
      proposalPercent: input.proposalPercent,
      checklistPercent: input.checklistPercent,
    );
    final health = _health(
      blockers: blockers,
      risks: risks,
      pendingCount: pending.length,
      progress: progress,
    );
    final nextAction = _nextAction(
      blockers: blockers,
      pending: pending,
      current: current,
    );
    final timeline = buildLifecycleTimeline(current: current, phases: phases);

    _seq++;
    final id = input.correlationId ?? 'lifecycle-$_seq';
    final lifecycle = EventLifecycle(
      id: id,
      currentPhase: current,
      phases: phases,
      client: client,
      event: event,
      correlationId: input.correlationId,
      sessionId: input.sessionId,
    );

    final summary = LifecycleSummary(
      headline: blockers.isNotEmpty
          ? 'Há bloqueios que precisam de atenção antes de avançar.'
          : health.level == EventHealthLevel.excellent ||
                health.level == EventHealthLevel.good
          ? 'Ciclo de vida sob controle com base nas informações conhecidas.'
          : 'Há pontos de atenção no ciclo de vida do evento.',
      currentPhase: current,
      progress: progress,
      health: health,
      nextAction: nextAction,
      client: client,
      event: event,
      blockerCount: blockers.length,
      riskCount: risks.length,
      pendingCount: pending.length,
    );

    final snap = LifecycleSnapshot(
      lifecycle: lifecycle,
      progress: progress,
      health: health,
      timeline: timeline,
      blockers: blockers,
      dependencies: dependencies,
      milestones: milestones,
      risks: risks,
      nextAction: nextAction,
      summary: summary,
      pendingItems: pending,
      generatedAt: now,
    );
    _snapshots[id] = snap;
    return snap;
  }

  EventPhaseKind _inferPhase({
    required String? phaseHint,
    required String text,
    required int knownCore,
    required bool hasContract,
    required bool hasSetup,
    required int? proposalPercent,
  }) {
    if (phaseHint != null) {
      for (final k in EventPhaseKind.values) {
        if (k.labelPt == phaseHint || k.name.toUpperCase() == phaseHint) {
          return k;
        }
      }
    }
    if (text.contains('encerrado') || text.contains('fechado')) {
      return EventPhaseKind.closed;
    }
    if (text.contains('desmontagem') || text.contains('teardown')) {
      return EventPhaseKind.teardown;
    }
    if (text.contains('ao vivo') ||
        text.contains('live') ||
        text.contains('durante o evento')) {
      return EventPhaseKind.liveEvent;
    }
    if (text.contains('montagem') || text.contains('setup') || hasSetup) {
      return EventPhaseKind.setup;
    }
    if (text.contains('pré-montagem') || text.contains('pre-setup')) {
      return EventPhaseKind.preSetup;
    }
    if (text.contains('planejamento') || text.contains('planning')) {
      return EventPhaseKind.planning;
    }
    if (text.contains('contrato') || hasContract) {
      return EventPhaseKind.contract;
    }
    if (text.contains('negocia')) return EventPhaseKind.negotiation;
    if (text.contains('proposta') || (proposalPercent ?? 0) >= 75) {
      return EventPhaseKind.proposal;
    }
    if (text.contains('descoberta') || text.contains('discovery')) {
      return EventPhaseKind.discovery;
    }
    if (text.contains('qualifica')) return EventPhaseKind.qualification;
    if (knownCore >= 7) return EventPhaseKind.planning;
    if (knownCore >= 4) return EventPhaseKind.discovery;
    return EventPhaseKind.lead;
  }

  List<EventPhase> _buildPhases({
    required EventPhaseKind current,
    required int knownCore,
  }) {
    final curIdx = EventPhaseKind.values.indexOf(current);
    return [
      for (final kind in EventPhaseKind.values)
        () {
          final idx = EventPhaseKind.values.indexOf(kind);
          final EventLifecycleStatus status;
          var percent = 0;
          if (idx < curIdx) {
            status = EventLifecycleStatus.completed;
            percent = 100;
          } else if (idx == curIdx) {
            status = EventLifecycleStatus.inProgress;
            percent = ((knownCore / 9) * 100).round().clamp(5, 95);
          } else {
            status = EventLifecycleStatus.notStarted;
            percent = 0;
          }
          return EventPhase(kind: kind, status: status, percent: percent);
        }(),
    ];
  }

  List<EventBlocker> _blockers({
    required String? venue,
    required String? power,
    required String? team,
    required String? equipment,
    required String text,
    required String? contract,
  }) {
    final list = <EventBlocker>[];
    bool filled(String? v) => v != null && v.trim().isNotEmpty;

    if (text.contains('sem resposta') ||
        text.contains('cliente sem resposta')) {
      list.add(
        const EventBlocker(
          id: 'block-client-silent',
          title: 'Cliente sem resposta',
          reason: 'Contexto indica ausência de retorno do cliente.',
          severity: 'WARNING',
        ),
      );
    }
    if (!filled(power)) {
      list.add(
        const EventBlocker(
          id: 'block-power',
          title: 'Energia desconhecida',
          reason: 'Potência elétrica não foi informada no contexto conhecido.',
          severity: 'WARNING',
        ),
      );
    }
    if (!filled(team)) {
      list.add(
        const EventBlocker(
          id: 'block-team',
          title: 'Equipe incompleta',
          reason: 'Equipe operacional ainda não está definida.',
          severity: 'ATTENTION',
        ),
      );
    }
    if (!filled(venue)) {
      list.add(
        const EventBlocker(
          id: 'block-venue',
          title: 'Local não confirmado',
          reason: 'Local do evento não consta nas informações conhecidas.',
          severity: 'WARNING',
        ),
      );
    }
    if (!filled(equipment)) {
      list.add(
        const EventBlocker(
          id: 'block-equipment',
          title: 'Equipamentos pendentes',
          reason: 'Lista de equipamentos ainda não definida.',
          severity: 'ATTENTION',
        ),
      );
    }
    if (text.contains('documento') && !filled(contract)) {
      list.add(
        const EventBlocker(
          id: 'block-document',
          title: 'Documento ausente',
          reason: 'Há menção a documento sem referência confirmada.',
          severity: 'ATTENTION',
        ),
      );
    }
    return list;
  }

  List<EventDependency> _dependencies({
    required bool hasVenue,
    required bool hasPower,
    required bool hasTeam,
    required bool hasSetup,
    required bool hasContract,
    required bool hasOwner,
  }) {
    final deps = <EventDependency>[];
    // Only emit when the "from" side is known or the link is structural and
    // both sides are relevant — never invent fictional chains.
    if (hasVenue || !hasPower) {
      deps.add(
        const EventDependency(
          id: 'dep-power-venue',
          from: 'Energia',
          to: 'Local',
          reason: 'Energia depende do local.',
        ),
      );
    }
    if (hasTeam || hasSetup) {
      deps.add(
        const EventDependency(
          id: 'dep-setup-team',
          from: 'Montagem',
          to: 'Equipe',
          reason: 'Montagem depende da equipe.',
        ),
      );
    }
    if (hasContract || hasOwner) {
      deps.add(
        const EventDependency(
          id: 'dep-contract-approval',
          from: 'Contrato',
          to: 'Aprovação',
          reason: 'Contrato depende da aprovação.',
        ),
      );
    }
    deps.add(
      const EventDependency(
        id: 'dep-exec-planning',
        from: 'Execução',
        to: 'Planejamento',
        reason: 'Execução depende do planejamento.',
      ),
    );
    return deps;
  }

  List<EventRisk> _risks({
    required List<EventBlocker> blockers,
    required List<String> pending,
    required String? date,
  }) {
    final risks = <EventRisk>[];
    for (final b in blockers.take(4)) {
      risks.add(
        EventRisk(
          id: 'risk-${b.id}',
          title: b.title,
          reason: b.reason,
          severity: b.severity,
        ),
      );
    }
    if (pending.length >= 5) {
      risks.add(
        EventRisk(
          id: 'risk-pending-volume',
          title: 'Pendências acumuladas',
          reason:
              'Há ${pending.length} pendências conhecidas sem valor informado.',
          severity: 'WARNING',
        ),
      );
    }
    if (date == null || date.trim().isEmpty) {
      risks.add(
        const EventRisk(
          id: 'risk-schedule',
          title: 'Cronograma incompleto',
          reason: 'Data do evento não informada — risco de atraso operacional.',
          severity: 'ATTENTION',
        ),
      );
    }
    return risks;
  }

  List<EventMilestone> _milestones({
    required EventPhaseKind current,
    required int knownCore,
  }) {
    EventLifecycleStatus doneIf(bool cond) =>
        cond ? EventLifecycleStatus.completed : EventLifecycleStatus.notStarted;

    final cur = EventPhaseKind.values.indexOf(current);
    return [
      EventMilestone(
        id: 'ms-lead',
        title: 'Lead criado',
        status: doneIf(
          cur >= EventPhaseKind.values.indexOf(EventPhaseKind.lead),
        ),
      ),
      EventMilestone(
        id: 'ms-visit',
        title: 'Visita realizada',
        status: doneIf(
          cur >= EventPhaseKind.values.indexOf(EventPhaseKind.discovery),
        ),
      ),
      EventMilestone(
        id: 'ms-briefing',
        title: 'Briefing concluído',
        status: doneIf(
          cur >= EventPhaseKind.values.indexOf(EventPhaseKind.discovery) &&
              knownCore >= 4,
        ),
      ),
      EventMilestone(
        id: 'ms-proposal',
        title: 'Proposta pronta',
        status: doneIf(
          cur >= EventPhaseKind.values.indexOf(EventPhaseKind.proposal),
        ),
      ),
      EventMilestone(
        id: 'ms-contract',
        title: 'Contrato assinado',
        status: doneIf(
          cur >= EventPhaseKind.values.indexOf(EventPhaseKind.contract),
        ),
      ),
      EventMilestone(
        id: 'ms-planning',
        title: 'Planejamento aprovado',
        status: doneIf(
          cur >= EventPhaseKind.values.indexOf(EventPhaseKind.planning),
        ),
      ),
      EventMilestone(
        id: 'ms-setup',
        title: 'Montagem iniciada',
        status: doneIf(
          cur >= EventPhaseKind.values.indexOf(EventPhaseKind.setup),
        ),
      ),
      EventMilestone(
        id: 'ms-live',
        title: 'Evento iniciado',
        status: doneIf(
          cur >= EventPhaseKind.values.indexOf(EventPhaseKind.liveEvent),
        ),
      ),
      EventMilestone(
        id: 'ms-closed',
        title: 'Evento encerrado',
        status: doneIf(
          cur >= EventPhaseKind.values.indexOf(EventPhaseKind.closed),
        ),
      ),
    ];
  }

  EventProgress _progress({
    required int knownCore,
    required int? commercialPercent,
    required int? operationalPercent,
    required int? proposalPercent,
    required int? checklistPercent,
  }) {
    final planning = ((knownCore / 9) * 100).round().clamp(0, 100);
    final checklist = (checklistPercent ?? planning).clamp(0, 100);
    final commercial =
        (commercialPercent ?? (knownCore >= 2 ? 40 + knownCore * 5 : 0)).clamp(
          0,
          100,
        );
    final operational =
        (operationalPercent ?? (knownCore >= 3 ? 30 + knownCore * 6 : 0)).clamp(
          0,
          100,
        );
    final proposal =
        (proposalPercent ?? (knownCore >= 5 ? 50 + knownCore * 5 : 0)).clamp(
          0,
          100,
        );

    final parts = <int>[planning, checklist, commercial, operational, proposal];
    final overall = (parts.reduce((a, b) => a + b) / parts.length).round();
    final basis = <String>[
      'planning:$planning',
      'checklist:$checklist',
      'commercial:$commercial',
      'operational:$operational',
      'proposal:$proposal',
      'knownCore:$knownCore',
    ];
    return EventProgress(
      overallPercent: overall.clamp(0, 100).toInt(),
      planningPercent: planning.toInt(),
      checklistPercent: checklist.toInt(),
      commercialPercent: commercial.toInt(),
      operationalPercent: operational.toInt(),
      proposalPercent: proposal.toInt(),
      basis: basis,
    );
  }

  EventHealth _health({
    required List<EventBlocker> blockers,
    required List<EventRisk> risks,
    required int pendingCount,
    required EventProgress progress,
  }) {
    var score = 100;
    final basis = <String>[];
    score -= blockers.length * 12;
    basis.add('blockers:-${blockers.length * 12}');
    score -= risks.where((r) => r.severity == 'WARNING').length * 8;
    score -= risks.where((r) => r.severity == 'ATTENTION').length * 4;
    basis.add('risks:${risks.length}');
    score -= (pendingCount.clamp(0, 8)) * 3;
    basis.add('pending:-${pendingCount.clamp(0, 8) * 3}');
    if (progress.overallPercent < 30) {
      score -= 10;
      basis.add('lowProgress:-10');
    }
    score = score.clamp(0, 100);
    final level = score >= 85
        ? EventHealthLevel.excellent
        : score >= 70
        ? EventHealthLevel.good
        : score >= 55
        ? EventHealthLevel.attention
        : score >= 35
        ? EventHealthLevel.warning
        : EventHealthLevel.critical;
    return EventHealth(level: level, score: score, basis: basis);
  }

  EventNextAction _nextAction({
    required List<EventBlocker> blockers,
    required List<String> pending,
    required EventPhaseKind current,
  }) {
    if (blockers.any((b) => b.id == 'block-power')) {
      return const EventNextAction(
        id: 'next-power',
        label: 'Confirmar potência elétrica antes da montagem.',
        reason: 'Bloqueio de energia desconhecida tem prioridade operacional.',
      );
    }
    if (blockers.any((b) => b.id == 'block-venue')) {
      return const EventNextAction(
        id: 'next-venue',
        label: 'Confirmar o local do evento.',
        reason:
            'Local não confirmado bloqueia dependências de energia e montagem.',
      );
    }
    if (blockers.any((b) => b.id == 'block-client-silent')) {
      return const EventNextAction(
        id: 'next-client',
        label: 'Retomar contato com o cliente.',
        reason: 'Cliente sem resposta impede avanço do ciclo.',
      );
    }
    if (blockers.isNotEmpty) {
      final b = blockers.first;
      return EventNextAction(
        id: 'next-${b.id}',
        label: 'Resolver: ${b.title}.',
        reason: b.reason,
      );
    }
    if (pending.isNotEmpty) {
      return EventNextAction(
        id: 'next-pending',
        label: pending.first,
        reason: 'Primeira pendência conhecida sem valor inventado.',
      );
    }
    return EventNextAction(
      id: 'next-phase',
      label: 'Revisar preparativos da fase ${current.titlePt}.',
      reason: 'Sem bloqueios conhecidos — manter acompanhamento da fase atual.',
    );
  }
}
