import 'daily_alert.dart';
import 'daily_event_ref.dart';
import 'daily_executive_summary.dart';
import 'daily_next_step.dart';
import 'daily_operation_snapshot.dart';
import 'daily_priority.dart';
import 'daily_priority_level.dart';

/// Input for daily operations analysis (known facts only; never invents events).
class DailyOperationsAnalyzeInput {
  const DailyOperationsAnalyzeInput({
    required this.sourceText,
    this.proposedFields = const {},
    this.eventsToday = const [],
    this.eventsThisWeek = const [],
    this.correlationId,
    this.capabilityEnabled = false,
  });

  final String sourceText;
  final Map<String, Object?> proposedFields;
  final List<DailyEventRef> eventsToday;
  final List<DailyEventRef> eventsThisWeek;
  final String? correlationId;
  final bool capabilityEnabled;
}

/// FEATURE-006 — daily operations engine (read-only; never creates tasks).
abstract class DailyOperationsEngine {
  DailyOperationSnapshot? buildSnapshot(
    DailyOperationsAnalyzeInput input, {
    DateTime? at,
  });
}

class LocalDailyOperationsEngine implements DailyOperationsEngine {
  LocalDailyOperationsEngine({DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;
  final Map<String, DailyOperationSnapshot> _snapshots = {};
  int _seq = 0;

  Map<String, DailyOperationSnapshot> get snapshots =>
      Map.unmodifiable(_snapshots);

  @override
  DailyOperationSnapshot? buildSnapshot(
    DailyOperationsAnalyzeInput input, {
    DateTime? at,
  }) {
    if (!input.capabilityEnabled) return null;
    final now = (at ?? _clock()).toUtc();
    final day = DateTime.utc(now.year, now.month, now.day);
    final text = input.sourceText.toLowerCase();
    final f = input.proposedFields;

    final today = List<DailyEventRef>.from(input.eventsToday);
    final week = List<DailyEventRef>.from(input.eventsThisWeek);

    // Derive event refs only from known proposed fields / markers — never invent.
    final named = _namedEventsFromFields(f);
    for (final e in named) {
      if (!today.any((x) => x.id == e.id)) today.add(e);
      if (!week.any((x) => x.id == e.id)) week.add(e);
    }

    if (today.isEmpty && week.isEmpty) {
      // Quiet day if nothing known — still produce a valid snapshot.
    }

    final alerts = _alerts(today: today, week: week, text: text, fields: f);
    final priorities = _priorities(alerts: alerts, today: today);
    final blockers = alerts
        .where(
          (a) =>
              a.severity == 'WARNING' ||
              a.severity == 'CRITICAL' ||
              a.title.toLowerCase().contains('pendente') ||
              a.title.toLowerCase().contains('aguardando'),
        )
        .map((a) => a.title)
        .toList();
    final risks = [
      for (final a in alerts.where((a) => a.severity == 'CRITICAL')) a.title,
      for (final e in today.where((e) => e.hasCriticalRisk))
        'Risco crítico: ${e.title}',
    ];
    final nextSteps = _nextSteps(priorities: priorities, alerts: alerts);
    final summary = _executiveSummary(
      today: today,
      alerts: alerts,
      priorities: priorities,
    );

    _seq++;
    final id = input.correlationId ?? 'daily-$_seq';
    final snap = DailyOperationSnapshot(
      date: day,
      eventsToday: today,
      eventsThisWeek: week,
      priorities: priorities,
      blockers: blockers,
      risks: risks,
      nextSteps: nextSteps,
      alerts: alerts,
      executiveSummary: summary,
      generatedAt: now,
    );
    _snapshots[id] = snap;
    return snap;
  }

  List<DailyEventRef> _namedEventsFromFields(Map<String, Object?> f) {
    final list = <DailyEventRef>[];
    final eventsRaw = f['eventsToday'] ?? f['eventosHoje'];
    if (eventsRaw is List) {
      var i = 0;
      for (final item in eventsRaw) {
        i++;
        if (item is Map) {
          final title = item['title']?.toString() ?? item['evento']?.toString();
          if (title == null || title.trim().isEmpty) continue;
          list.add(
            DailyEventRef(
              id: item['id']?.toString() ?? 'ev-$i',
              title: title.trim(),
              whenLabel:
                  item['when']?.toString() ?? item['horario']?.toString(),
              statusLabel: item['status']?.toString(),
              needsAttention: item['needsAttention'] == true,
              hasCriticalRisk:
                  item['hasCriticalRisk'] == true || item['critical'] == true,
            ),
          );
        } else if (item is String && item.trim().isNotEmpty) {
          list.add(DailyEventRef(id: 'ev-$i', title: item.trim()));
        }
      }
    }

    final single = f['event']?.toString() ?? f['evento']?.toString();
    if (single != null && single.trim().isNotEmpty) {
      final critical =
          f['critical'] == true ||
          f['riscoCritico'] == true ||
          (f['risk']?.toString().toLowerCase().contains('crítico') ?? false) ||
          (f['risk']?.toString().toLowerCase().contains('critico') ?? false);
      final attention =
          f['needsAttention'] == true ||
          critical ||
          f['energiaPendente'] == true ||
          f['equipePendente'] == true;
      list.add(
        DailyEventRef(
          id: 'ev-main',
          title: single.trim(),
          whenLabel: f['time']?.toString() ?? f['horario']?.toString(),
          statusLabel: f['status']?.toString(),
          needsAttention: attention,
          hasCriticalRisk: critical,
        ),
      );
    }
    return list;
  }

  List<DailyAlert> _alerts({
    required List<DailyEventRef> today,
    required List<DailyEventRef> week,
    required String text,
    required Map<String, Object?> fields,
  }) {
    final alerts = <DailyAlert>[];
    void add(
      String id,
      String title,
      String reason, {
      String severity = 'ATTENTION',
      String? event,
    }) {
      if (alerts.any((a) => a.id == id)) return;
      alerts.add(
        DailyAlert(
          id: id,
          title: title,
          reason: reason,
          severity: severity,
          relatedEvent: event,
        ),
      );
    }

    for (final e in today) {
      if (e.hasCriticalRisk) {
        add(
          'alert-critical-${e.id}',
          'Risco crítico em ${e.title}',
          'Evento marcado com risco crítico nas informações conhecidas.',
          severity: 'CRITICAL',
          event: e.title,
        );
      }
      if (e.needsAttention) {
        add(
          'alert-attention-${e.id}',
          '${e.title} precisa de atenção',
          'Evento sinalizado como necessitando atenção.',
          severity: 'WARNING',
          event: e.title,
        );
      }
    }

    if (fields['equipe'] == null &&
        fields['team'] == null &&
        (text.contains('sem equipe') ||
            text.contains('equipe pendente') ||
            fields['equipePendente'] == true ||
            today.isNotEmpty)) {
      if (text.contains('sem equipe') ||
          text.contains('equipe pendente') ||
          fields['equipePendente'] == true) {
        add(
          'alert-team',
          'Evento sem equipe',
          'Contexto indica equipe ausente ou pendente.',
          severity: 'WARNING',
          event: today.isNotEmpty ? today.first.title : null,
        );
      }
    }

    if (fields['power'] == null &&
        fields['energia'] == null &&
        (text.contains('energia') ||
            text.contains('potência') ||
            text.contains('potencia') ||
            fields['energiaPendente'] == true)) {
      add(
        'alert-power',
        'Energia pendente',
        'Potência/energia ainda não confirmada no contexto conhecido.',
        severity: 'WARNING',
        event: today.isNotEmpty ? today.first.title : null,
      );
    }

    if (text.contains('aguardando resposta') ||
        text.contains('cliente aguardando') ||
        fields['clienteAguardando'] == true) {
      add(
        'alert-client-wait',
        'Cliente aguardando resposta',
        'Há indicação de retorno pendente ao cliente.',
        severity: 'ATTENTION',
      );
    }

    if (text.contains('equipamento pendente') ||
        fields['equipamentoPendente'] == true ||
        (fields['equipment'] == null &&
            fields['equipamentos'] == null &&
            text.contains('equipamento'))) {
      add(
        'alert-equipment',
        'Equipamento pendente',
        'Equipamentos ainda não definidos no contexto conhecido.',
        severity: 'ATTENTION',
        event: today.isNotEmpty ? today.first.title : null,
      );
    }

    if (text.contains('cronograma apertado') ||
        text.contains('atrasad') ||
        fields['cronogramaApertado'] == true) {
      add(
        'alert-schedule',
        'Cronograma apertado',
        'Contexto indica pressão de prazo operacional.',
        severity: 'WARNING',
      );
    }

    if (today.length >= 3) {
      add(
        'alert-volume',
        'Múltiplos eventos no dia',
        'Há ${today.length} eventos conhecidos para hoje.',
        severity: 'ATTENTION',
      );
    }

    // Week-only pressure without today noise.
    if (today.isEmpty && week.length >= 4) {
      add(
        'alert-week',
        'Semana carregada',
        'Há ${week.length} eventos conhecidos na semana.',
        severity: 'ATTENTION',
      );
    }

    return alerts;
  }

  List<DailyPriority> _priorities({
    required List<DailyAlert> alerts,
    required List<DailyEventRef> today,
  }) {
    final list = <DailyPriority>[];
    for (final a in alerts) {
      final level = switch (a.severity) {
        'CRITICAL' => DailyPriorityLevel.critical,
        'WARNING' => DailyPriorityLevel.high,
        'ATTENTION' => DailyPriorityLevel.medium,
        _ => DailyPriorityLevel.low,
      };
      list.add(
        DailyPriority(
          id: 'prio-${a.id}',
          title: a.title,
          level: level,
          justification: a.reason,
          relatedEvent: a.relatedEvent,
        ),
      );
    }
    for (final e in today.where((e) => e.hasCriticalRisk)) {
      if (list.any(
        (p) =>
            p.relatedEvent == e.title && p.level == DailyPriorityLevel.critical,
      )) {
        continue;
      }
      list.add(
        DailyPriority(
          id: 'prio-crit-${e.id}',
          title: 'Priorizar ${e.title}',
          level: DailyPriorityLevel.critical,
          justification: 'Evento com risco crítico conhecido.',
          relatedEvent: e.title,
        ),
      );
    }
    list.sort((a, b) => a.level.index.compareTo(b.level.index));
    return list;
  }

  List<DailyNextStep> _nextSteps({
    required List<DailyPriority> priorities,
    required List<DailyAlert> alerts,
  }) {
    if (priorities.isEmpty) {
      return const [
        DailyNextStep(
          id: 'next-quiet',
          label: 'Revisar a agenda do dia sem ações pendentes conhecidas.',
          reason: 'Nenhuma prioridade ou alerta conhecido para o dia.',
        ),
      ];
    }
    final top = priorities.first;
    String label;
    if (top.title.toLowerCase().contains('energia')) {
      label =
          'Confirmar a energia${top.relatedEvent != null ? ' do ${top.relatedEvent}' : ''}.';
    } else if (top.title.toLowerCase().contains('equipe')) {
      label =
          'Definir a equipe${top.relatedEvent != null ? ' do ${top.relatedEvent}' : ''}.';
    } else if (top.title.toLowerCase().contains('cliente')) {
      label = 'Responder o cliente em aberto.';
    } else {
      label = 'Tratar: ${top.title}.';
    }
    return [
      DailyNextStep(id: 'next-top', label: label, reason: top.justification),
      for (final p in priorities.skip(1).take(2))
        DailyNextStep(
          id: 'next-${p.id}',
          label: 'Acompanhar: ${p.title}.',
          reason: p.justification,
        ),
    ];
  }

  DailyExecutiveSummary _executiveSummary({
    required List<DailyEventRef> today,
    required List<DailyAlert> alerts,
    required List<DailyPriority> priorities,
  }) {
    final active = today.length;
    final attention =
        today.where((e) => e.needsAttention || e.hasCriticalRisk).length +
        alerts
            .where((a) => a.severity == 'WARNING' || a.severity == 'CRITICAL')
            .length;
    final critical =
        today.where((e) => e.hasCriticalRisk).length +
        alerts.where((a) => a.severity == 'CRITICAL').length;
    final top = priorities.isNotEmpty ? priorities.first : null;

    final buf = StringBuffer();
    if (active == 0) {
      buf.write('Hoje não há eventos conhecidos na agenda local. ');
    } else {
      buf.write(
        'Hoje existem $active evento${active == 1 ? '' : 's'} ativo${active == 1 ? '' : 's'}. ',
      );
    }
    final attentionUnique = attention.clamp(0, 99);
    if (attentionUnique > 0) {
      buf.write('$attentionUnique necessitam atenção. ');
    } else {
      buf.write('Nenhum item conhecido exige atenção imediata. ');
    }
    if (critical > 0) {
      buf.write('$critical possui risco crítico. ');
    }
    if (top != null) {
      buf.write('A principal prioridade é ${top.title.toLowerCase()}.');
    } else {
      buf.write('Não há prioridade crítica conhecida.');
    }

    return DailyExecutiveSummary(
      text: buf.toString().trim(),
      activeEventsCount: active,
      attentionCount: attentionUnique,
      criticalRiskCount: critical,
      topPriorityLabel: top?.title,
    );
  }
}
