import 'preparation_category.dart';
import 'preparation_checklist.dart';
import 'preparation_issue.dart';
import 'preparation_item.dart';
import 'preparation_readiness.dart';
import 'preparation_recommendation.dart';
import 'preparation_snapshot.dart';
import 'preparation_status.dart';
import 'preparation_summary.dart';

/// Input for preparation Ready Check (known facts only; never invents).
class PreparationAnalyzeInput {
  const PreparationAnalyzeInput({
    required this.sourceText,
    this.proposedFields = const {},
    this.correlationId,
    this.capabilityEnabled = false,
  });

  final String sourceText;
  final Map<String, Object?> proposedFields;
  final String? correlationId;
  final bool capabilityEnabled;
}

/// FEATURE-008 — preparation engine (read-only Ready Check).
abstract class PreparationEngine {
  PreparationSnapshot? buildSnapshot(
    PreparationAnalyzeInput input, {
    DateTime? at,
  });
}

class LocalPreparationEngine implements PreparationEngine {
  LocalPreparationEngine({DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;
  final Map<String, PreparationSnapshot> _snapshots = {};
  int _seq = 0;

  Map<String, PreparationSnapshot> get snapshots =>
      Map.unmodifiable(_snapshots);

  @override
  PreparationSnapshot? buildSnapshot(
    PreparationAnalyzeInput input, {
    DateTime? at,
  }) {
    if (!input.capabilityEnabled) return null;
    final now = (at ?? _clock()).toUtc();
    final text = input.sourceText.toLowerCase();
    final f = Map<String, Object?>.from(input.proposedFields);

    final items = <PreparationItem>[
      _itemFor(PreparationCategory.venue, text, f),
      _itemFor(PreparationCategory.power, text, f),
      _itemFor(PreparationCategory.team, text, f),
      _itemFor(PreparationCategory.equipment, text, f),
      _itemFor(PreparationCategory.schedule, text, f),
      _itemFor(PreparationCategory.client, text, f),
      _itemFor(PreparationCategory.documentation, text, f),
      _itemFor(PreparationCategory.logistics, text, f),
      _itemFor(PreparationCategory.communication, text, f),
    ];

    final issues = _issues(items: items, text: text, fields: f);
    final recommendations = _recommendations(issues: issues, items: items);
    final readiness = _readiness(items);
    final eventLabel =
        f['event']?.toString() ??
        f['evento']?.toString() ??
        f['eventName']?.toString();
    final summary = _summary(
      readiness: readiness,
      issues: issues,
      recommendations: recommendations,
      eventLabel: eventLabel,
    );

    _seq++;
    final id = input.correlationId ?? 'prep-$_seq';
    final snap = PreparationSnapshot(
      eventLabel: eventLabel?.trim().isEmpty == true
          ? null
          : eventLabel?.trim(),
      checklist: PreparationChecklist(items: items),
      issues: issues,
      recommendations: recommendations,
      readiness: readiness,
      summary: summary,
      generatedAt: now,
    );
    _snapshots[id] = snap;
    return snap;
  }

  PreparationItem _itemFor(
    PreparationCategory category,
    String text,
    Map<String, Object?> f,
  ) {
    final evaluated = _evaluate(category, text, f);
    return PreparationItem(
      id: 'item-${category.id}',
      category: category,
      title: category.labelPt,
      status: evaluated.$1,
      reason: evaluated.$2,
    );
  }

  (PreparationStatus, String) _evaluate(
    PreparationCategory category,
    String text,
    Map<String, Object?> f,
  ) {
    bool flagTrue(String key) => f[key] == true;
    bool flagFalse(String key) => f[key] == false;
    bool hasValue(String key) {
      final v = f[key];
      if (v == null) return false;
      if (v is String) return v.trim().isNotEmpty;
      if (v is bool) return v;
      return true;
    }

    bool readyHint(List<String> keys, List<String> phrases) {
      for (final k in keys) {
        if (flagTrue(k) ||
            (f[k]?.toString().toLowerCase() == 'ready') ||
            (f[k]?.toString().toLowerCase() == 'ok') ||
            (f[k]?.toString().toLowerCase() == 'confirmado')) {
          return true;
        }
      }
      for (final p in phrases) {
        if (text.contains(p)) return true;
      }
      return false;
    }

    bool blockedHint(List<String> keys, List<String> phrases) {
      for (final k in keys) {
        if (flagTrue(k)) return true;
      }
      for (final p in phrases) {
        if (text.contains(p)) return true;
      }
      return false;
    }

    switch (category) {
      case PreparationCategory.venue:
        if (blockedHint(
              ['localPendente', 'venuePending'],
              ['local pendente', 'sem local', 'venue pendente'],
            ) ||
            flagFalse('localConfirmado')) {
          return (
            PreparationStatus.blocked,
            'Local ainda não confirmado nas informações conhecidas.',
          );
        }
        if (readyHint(
              ['localConfirmado', 'venueReady', 'local'],
              ['local confirmado', 'venue ok', 'local pronto'],
            ) ||
            hasValue('local') ||
            hasValue('venue')) {
          return (
            PreparationStatus.ready,
            'Local identificado/confirmado no contexto conhecido.',
          );
        }
        return (
          PreparationStatus.unknown,
          'Sem informação conhecida sobre o local.',
        );

      case PreparationCategory.power:
        if (blockedHint(
          ['energiaPendente', 'powerPending'],
          [
            'energia pendente',
            'energia não confirmada',
            'energia nao confirmada',
            'sem energia',
            'potência pendente',
            'potencia pendente',
          ],
        )) {
          return (
            PreparationStatus.blocked,
            'Energia ainda não confirmada no contexto conhecido.',
          );
        }
        if (readyHint(
          ['energiaConfirmada', 'powerReady', 'energia'],
          ['energia confirmada', 'potência ok', 'potencia ok'],
        )) {
          return (
            PreparationStatus.ready,
            'Energia confirmada no contexto conhecido.',
          );
        }
        return (
          PreparationStatus.unknown,
          'Sem informação conhecida sobre energia/potência.',
        );

      case PreparationCategory.team:
        if (blockedHint(
          ['equipePendente', 'equipeIncompleta', 'teamIncomplete'],
          [
            'equipe incompleta',
            'sem equipe',
            'equipe pendente',
            'falta equipe',
          ],
        )) {
          return (
            PreparationStatus.blocked,
            'Equipe incompleta ou ausente no contexto conhecido.',
          );
        }
        if (readyHint(
          ['equipeConfirmada', 'teamReady', 'equipe'],
          ['equipe confirmada', 'equipe completa', 'equipe ok'],
        )) {
          return (
            PreparationStatus.ready,
            'Equipe confirmada no contexto conhecido.',
          );
        }
        return (
          PreparationStatus.unknown,
          'Sem informação conhecida sobre a equipe.',
        );

      case PreparationCategory.equipment:
        if (blockedHint(
          ['equipamentoPendente', 'equipmentPending'],
          [
            'equipamento pendente',
            'equipamentos pendentes',
            'sem equipamento',
            'falta equipamento',
          ],
        )) {
          return (
            PreparationStatus.attention,
            'Equipamentos ainda pendentes no contexto conhecido.',
          );
        }
        if (readyHint(
          ['equipamentoConfirmado', 'equipmentReady', 'equipamentos'],
          ['equipamento confirmado', 'equipamentos ok', 'equipamentos prontos'],
        )) {
          return (
            PreparationStatus.ready,
            'Equipamentos confirmados no contexto conhecido.',
          );
        }
        return (
          PreparationStatus.unknown,
          'Sem informação conhecida sobre equipamentos.',
        );

      case PreparationCategory.schedule:
        if (blockedHint(
          ['cronogramaApertado', 'scheduleTight'],
          ['cronograma apertado', 'atrasado', 'atrasados', 'prazo apertado'],
        )) {
          return (
            PreparationStatus.attention,
            'Cronograma indica pressão de prazo no contexto conhecido.',
          );
        }
        if (readyHint(
          ['cronogramaOk', 'scheduleReady', 'cronograma'],
          ['cronograma ok', 'cronograma confirmado', 'agenda ok'],
        )) {
          return (
            PreparationStatus.ready,
            'Cronograma estável no contexto conhecido.',
          );
        }
        return (
          PreparationStatus.unknown,
          'Sem informação conhecida sobre o cronograma.',
        );

      case PreparationCategory.client:
        if (blockedHint(
          ['clienteAguardando', 'clientWaiting'],
          [
            'cliente aguardando',
            'aguardando retorno',
            'aguardando resposta',
            'cliente pendente',
          ],
        )) {
          return (
            PreparationStatus.attention,
            'Cliente aguardando retorno no contexto conhecido.',
          );
        }
        if (readyHint(
          ['clienteOk', 'clientReady', 'cliente'],
          ['cliente ok', 'cliente alinhado', 'cliente confirmado'],
        )) {
          return (
            PreparationStatus.ready,
            'Cliente alinhado no contexto conhecido.',
          );
        }
        return (
          PreparationStatus.unknown,
          'Sem informação conhecida sobre o cliente.',
        );

      case PreparationCategory.documentation:
        if (blockedHint(
          ['documentacaoAusente', 'docsMissing', 'documentacaoPendente'],
          [
            'documentação ausente',
            'documentacao ausente',
            'sem documentação',
            'sem documentacao',
            'documentação pendente',
            'documentacao pendente',
          ],
        )) {
          return (
            PreparationStatus.blocked,
            'Documentação ausente ou pendente no contexto conhecido.',
          );
        }
        if (readyHint(
          ['documentacaoOk', 'docsReady', 'documentacao'],
          [
            'documentação ok',
            'documentacao ok',
            'documentos prontos',
            'contrato assinado',
          ],
        )) {
          return (
            PreparationStatus.ready,
            'Documentação presente no contexto conhecido.',
          );
        }
        return (
          PreparationStatus.unknown,
          'Sem informação conhecida sobre documentação.',
        );

      case PreparationCategory.logistics:
        if (blockedHint(
          ['logisticaPendente', 'logisticsPending'],
          [
            'logística pendente',
            'logistica pendente',
            'transporte pendente',
            'sem logística',
          ],
        )) {
          return (
            PreparationStatus.attention,
            'Logística ainda pendente no contexto conhecido.',
          );
        }
        if (readyHint(
          ['logisticaOk', 'logisticsReady', 'logistica'],
          [
            'logística ok',
            'logistica ok',
            'transporte confirmado',
            'logística pronta',
          ],
        )) {
          return (
            PreparationStatus.ready,
            'Logística confirmada no contexto conhecido.',
          );
        }
        return (
          PreparationStatus.unknown,
          'Sem informação conhecida sobre logística.',
        );

      case PreparationCategory.communication:
        if (blockedHint(
          ['comunicacaoPendente', 'commsPending'],
          [
            'comunicação pendente',
            'comunicacao pendente',
            'briefing pendente',
            'sem briefing',
          ],
        )) {
          return (
            PreparationStatus.attention,
            'Comunicação/briefing pendente no contexto conhecido.',
          );
        }
        if (readyHint(
          ['comunicacaoOk', 'commsReady', 'comunicacao'],
          [
            'comunicação ok',
            'comunicacao ok',
            'briefing ok',
            'equipe alinhada',
          ],
        )) {
          return (
            PreparationStatus.ready,
            'Comunicação alinhada no contexto conhecido.',
          );
        }
        return (
          PreparationStatus.unknown,
          'Sem informação conhecida sobre comunicação.',
        );
    }
  }

  List<PreparationIssue> _issues({
    required List<PreparationItem> items,
    required String text,
    required Map<String, Object?> fields,
  }) {
    final issues = <PreparationIssue>[];
    void add(
      String id,
      String title,
      String reason, {
      PreparationCategory? category,
      PreparationStatus status = PreparationStatus.attention,
      String severity = 'ATTENTION',
    }) {
      if (issues.any((i) => i.id == id)) return;
      issues.add(
        PreparationIssue(
          id: id,
          title: title,
          reason: reason,
          category: category,
          status: status,
          severity: severity,
        ),
      );
    }

    for (final item in items) {
      if (item.status == PreparationStatus.blocked ||
          item.status == PreparationStatus.attention) {
        final title = switch (item.category) {
          PreparationCategory.team => 'Equipe incompleta',
          PreparationCategory.power => 'Energia não confirmada',
          PreparationCategory.venue => 'Local pendente',
          PreparationCategory.documentation => 'Documentação ausente',
          PreparationCategory.equipment => 'Equipamento pendente',
          PreparationCategory.schedule => 'Cronograma apertado',
          PreparationCategory.client => 'Cliente aguardando retorno',
          PreparationCategory.logistics => 'Logística pendente',
          PreparationCategory.communication => 'Comunicação pendente',
        };
        add(
          'issue-${item.category.id}',
          title,
          item.reason,
          category: item.category,
          status: item.status,
          severity: item.status == PreparationStatus.blocked
              ? 'CRITICAL'
              : 'WARNING',
        );
      }
    }

    // Explicit phrase coverage even if category already UNKNOWN.
    if (text.contains('equipe incompleta') ||
        fields['equipeIncompleta'] == true) {
      add(
        'issue-team',
        'Equipe incompleta',
        'Contexto indica equipe incompleta.',
        category: PreparationCategory.team,
        status: PreparationStatus.blocked,
        severity: 'CRITICAL',
      );
    }
    if (text.contains('energia não confirmada') ||
        text.contains('energia nao confirmada') ||
        fields['energiaPendente'] == true) {
      add(
        'issue-power',
        'Energia não confirmada',
        'Potência/energia ainda não confirmada.',
        category: PreparationCategory.power,
        status: PreparationStatus.blocked,
        severity: 'CRITICAL',
      );
    }
    if (text.contains('local pendente') || fields['localPendente'] == true) {
      add(
        'issue-venue',
        'Local pendente',
        'Local ainda não confirmado.',
        category: PreparationCategory.venue,
        status: PreparationStatus.blocked,
        severity: 'CRITICAL',
      );
    }
    if (text.contains('documentação ausente') ||
        text.contains('documentacao ausente') ||
        fields['documentacaoAusente'] == true) {
      add(
        'issue-docs',
        'Documentação ausente',
        'Documentação não encontrada no contexto conhecido.',
        category: PreparationCategory.documentation,
        status: PreparationStatus.blocked,
        severity: 'CRITICAL',
      );
    }
    if (text.contains('equipamento pendente') ||
        fields['equipamentoPendente'] == true) {
      add(
        'issue-equipment',
        'Equipamento pendente',
        'Equipamentos ainda não definidos.',
        category: PreparationCategory.equipment,
        status: PreparationStatus.attention,
        severity: 'WARNING',
      );
    }
    if (text.contains('cronograma apertado') ||
        fields['cronogramaApertado'] == true) {
      add(
        'issue-schedule',
        'Cronograma apertado',
        'Há pressão de prazo operacional.',
        category: PreparationCategory.schedule,
        status: PreparationStatus.attention,
        severity: 'WARNING',
      );
    }
    if (text.contains('cliente aguardando') ||
        text.contains('aguardando retorno') ||
        fields['clienteAguardando'] == true) {
      add(
        'issue-client',
        'Cliente aguardando retorno',
        'Há retorno pendente ao cliente.',
        category: PreparationCategory.client,
        status: PreparationStatus.attention,
        severity: 'ATTENTION',
      );
    }

    return issues;
  }

  List<PreparationRecommendation> _recommendations({
    required List<PreparationIssue> issues,
    required List<PreparationItem> items,
  }) {
    final recs = <PreparationRecommendation>[];
    var prio = 1;

    void add(String id, String label, String reason) {
      if (recs.any((r) => r.id == id)) return;
      recs.add(
        PreparationRecommendation(
          id: id,
          priority: prio++,
          label: label,
          reason: reason,
        ),
      );
    }

    // Prefer blocked issues first, then attention.
    final ordered = [...issues]
      ..sort((a, b) {
        final aw = a.status == PreparationStatus.blocked ? 0 : 1;
        final bw = b.status == PreparationStatus.blocked ? 0 : 1;
        return aw.compareTo(bw);
      });

    for (final issue in ordered) {
      final label = switch (issue.category) {
        PreparationCategory.power => 'Confirmar energia.',
        PreparationCategory.team => 'Validar equipe.',
        PreparationCategory.equipment => 'Revisar equipamentos.',
        PreparationCategory.venue => 'Confirmar local.',
        PreparationCategory.documentation => 'Completar documentação.',
        PreparationCategory.schedule => 'Revisar cronograma.',
        PreparationCategory.client => 'Retornar ao cliente.',
        PreparationCategory.logistics => 'Validar logística.',
        PreparationCategory.communication => 'Alinhar comunicação.',
        null => 'Tratar: ${issue.title}.',
      };
      add('rec-${issue.id}', label, issue.reason);
      if (recs.length >= 5) break;
    }

    if (recs.isEmpty) {
      final unknowns = items
          .where((i) => i.status == PreparationStatus.unknown)
          .take(3);
      for (final u in unknowns) {
        add(
          'rec-unknown-${u.category.id}',
          'Coletar informação de ${u.category.labelPt.toLowerCase()}.',
          u.reason,
        );
      }
    }

    if (recs.isEmpty) {
      add(
        'rec-ready',
        'Manter acompanhamento — prontidão conhecida está estável.',
        'Nenhuma pendência bloqueante conhecida.',
      );
    }

    return recs;
  }

  PreparationReadiness _readiness(List<PreparationItem> items) {
    final known = items
        .where((i) => i.status != PreparationStatus.unknown)
        .toList();
    final ready = items
        .where((i) => i.status == PreparationStatus.ready)
        .length;
    final attention = items
        .where((i) => i.status == PreparationStatus.attention)
        .length;
    final blocked = items
        .where((i) => i.status == PreparationStatus.blocked)
        .length;
    final unknown = items
        .where((i) => i.status == PreparationStatus.unknown)
        .length;

    int score;
    if (known.isEmpty) {
      score = 0;
    } else {
      final sum = known.fold<int>(0, (a, i) => a + i.status.readinessPoints);
      score = (sum / known.length).round().clamp(0, 100);
      // Hard cap when any blocker exists.
      if (blocked > 0) {
        score = score.clamp(0, 40);
      }
    }

    final label = blocked > 0
        ? 'BLOCKED'
        : attention > 0
        ? 'ATTENTION'
        : known.isEmpty
        ? 'UNKNOWN'
        : score >= 85
        ? 'READY'
        : 'PARTIAL';

    return PreparationReadiness(
      scorePercent: score,
      knownItemCount: known.length,
      readyCount: ready,
      attentionCount: attention,
      blockedCount: blocked,
      unknownCount: unknown,
      byCategory: {for (final i in items) i.category: i.status},
      label: label,
    );
  }

  PreparationSummary _summary({
    required PreparationReadiness readiness,
    required List<PreparationIssue> issues,
    required List<PreparationRecommendation> recommendations,
    required String? eventLabel,
  }) {
    final buf = StringBuffer();
    final name = (eventLabel == null || eventLabel.trim().isEmpty)
        ? 'o evento'
        : eventLabel.trim();
    buf.write(
      'Prontidão de $name: ${readiness.scorePercent}% (${readiness.label}). ',
    );
    if (readiness.blockedCount > 0) {
      buf.write('${readiness.blockedCount} categoria(s) bloqueada(s). ');
    } else if (readiness.attentionCount > 0) {
      buf.write('${readiness.attentionCount} categoria(s) pedem atenção. ');
    } else if (readiness.knownItemCount == 0) {
      buf.write('Ainda não há evidências conhecidas de preparação. ');
    } else {
      buf.write('Categorias conhecidas estão prontas. ');
    }
    if (recommendations.isNotEmpty) {
      buf.write('Próximo foco: ${recommendations.first.label}');
    }
    return PreparationSummary(
      text: buf.toString().trim(),
      readinessPercent: readiness.scorePercent,
      topIssue: issues.isEmpty ? null : issues.first.title,
      topRecommendation: recommendations.isEmpty
          ? null
          : recommendations.first.label,
    );
  }
}
