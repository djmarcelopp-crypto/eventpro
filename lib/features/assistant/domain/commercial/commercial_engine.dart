import '../insights/insight.dart';
import '../recommendations/recommendation.dart';
import 'commercial_context.dart';
import 'commercial_opportunity.dart';
import 'commercial_opportunity_type.dart';
import 'commercial_risk.dart';
import 'commercial_risk_type.dart';
import 'commercial_signal.dart';
import 'commercial_signal_type.dart';
import 'commercial_snapshot.dart';
import 'commercial_status.dart';
import 'commercial_summary.dart';

/// Input for commercial analysis (read-only proposed fields + upstream artifacts).
class CommercialAnalyzeInput {
  const CommercialAnalyzeInput({
    required this.sourceText,
    this.proposedFields = const {},
    this.recommendations = const [],
    this.insights = const [],
    this.sessionId,
    this.workflowId,
    this.correlationId,
    this.memoryIds = const [],
    this.capabilityEnabled = false,
  });

  final String sourceText;
  final Map<String, Object?> proposedFields;
  final List<Recommendation> recommendations;
  final List<Insight> insights;
  final String? sessionId;
  final String? workflowId;
  final String? correlationId;
  final List<String> memoryIds;
  final bool capabilityEnabled;
}

/// FEATURE-001 CP-08 — commercial analysis engine (never executes / never writes ERP).
abstract class CommercialEngine {
  CommercialContext buildCommercialContext(
    CommercialAnalyzeInput input, {
    DateTime? at,
  });

  List<CommercialSignal> detectSignals(
    CommercialContext context, {
    DateTime? at,
  });

  List<CommercialRisk> detectRisks(
    CommercialContext context, {
    List<String> relatedWorkflow = const [],
    List<String> relatedMemory = const [],
  });

  List<CommercialOpportunity> detectOpportunities(CommercialContext context);

  CommercialSummary generateSummary({
    required CommercialContext context,
    required List<CommercialSignal> signals,
    required List<CommercialRisk> risks,
    required List<CommercialOpportunity> opportunities,
    DateTime? at,
  });

  CommercialSnapshot? buildSnapshot(
    CommercialAnalyzeInput input, {
    DateTime? at,
  });
}

class LocalCommercialEngine implements CommercialEngine {
  LocalCommercialEngine({DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;
  final Map<String, CommercialSnapshot> _snapshots = {};
  int _seq = 0;

  Map<String, CommercialSnapshot> get snapshots => Map.unmodifiable(_snapshots);

  @override
  CommercialContext buildCommercialContext(
    CommercialAnalyzeInput input, {
    DateTime? at,
  }) {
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

    final client =
        pick(const ['client', 'cliente', 'name', 'customer']) ??
        _matchAfter(text, const ['cliente ', 'client ']);
    final event =
        pick(const ['event', 'evento', 'title']) ??
        _matchAfter(text, const ['evento ', 'event ']);
    final city = pick(const ['city', 'cidade']);
    final venue = pick(const ['venue', 'local', 'place', 'location']);
    final date = pick(const ['date', 'data', 'startDate']);
    final time = pick(const [
      'time',
      'horario',
      'horário',
      'startAt',
      'startTime',
    ]);
    final audience = pick(const ['audience', 'publico', 'público', 'guests']);
    final eventType = pick(const ['eventType', 'tipo', 'type']);
    final owner = pick(const ['owner', 'responsavel', 'responsável']);
    final notes = pick(const ['notes', 'observacoes', 'observações']);

    var confidence = 0.4;
    final filled = [
      client,
      event,
      city,
      venue,
      date,
      time,
      audience,
      eventType,
    ].where((e) => e != null).length;
    confidence += filled * 0.07;
    if (confidence > 0.95) confidence = 0.95;

    return CommercialContext(
      client: client,
      event: event,
      city: city,
      venue: venue,
      date: date,
      time: time,
      audience: audience,
      eventType: eventType,
      owner: owner,
      notes: notes,
      confidence: confidence,
      source: 'conversation+proposedFields',
      createdAt: now,
      correlationId: input.correlationId,
      sessionId: input.sessionId,
      workflowId: input.workflowId,
    );
  }

  @override
  List<CommercialSignal> detectSignals(
    CommercialContext context, {
    DateTime? at,
  }) {
    final now = (at ?? _clock()).toUtc();
    final out = <CommercialSignal>[];
    var n = 0;

    void add(CommercialSignalType type, String description, double conf) {
      n++;
      out.add(
        CommercialSignal(
          signalId: 'csig-$n-${now.millisecondsSinceEpoch}',
          type: type,
          description: description,
          confidence: conf,
          detectedAt: now,
        ),
      );
    }

    if (context.client != null) {
      final lower = context.client!.toLowerCase();
      if (lower.contains('novo') || lower.contains('new')) {
        add(CommercialSignalType.clientNew, 'Cliente aparenta ser novo.', 0.7);
      } else {
        add(
          CommercialSignalType.clientRecurrent,
          'Cliente identificado no contexto comercial.',
          0.6,
        );
      }
    }

    final type = (context.eventType ?? context.event ?? '').toLowerCase();
    if (type.contains('vip') || type.contains('premium')) {
      add(
        CommercialSignalType.eventVip,
        'Evento com perfil VIP/premium.',
        0.75,
      );
    }
    if (type.contains('urgente') || type.contains('urgent')) {
      add(
        CommercialSignalType.eventUrgent,
        'Evento marcado como urgente.',
        0.8,
      );
    }

    if (context.missingFieldCount >= 3) {
      add(
        CommercialSignalType.missingInformation,
        'Informações comerciais incompletas (${context.missingFieldCount} campos).',
        0.85,
      );
    }

    if (context.date != null && context.date!.toUpperCase() != 'TBD') {
      // Heuristic: short deadline when date string looks near-term keyword.
      final d = context.date!.toLowerCase();
      if (d.contains('amanha') ||
          d.contains('amanhã') ||
          d.contains('hoje') ||
          d.contains('asap')) {
        add(
          CommercialSignalType.deadlineShort,
          'Prazo comercial curto detectado.',
          0.8,
        );
      }
    }

    if (context.notes != null &&
        context.notes!.toLowerCase().contains('aprov')) {
      add(
        CommercialSignalType.approvalPending,
        'Há menção a aprovação pendente.',
        0.7,
      );
    }

    if (context.notes != null &&
        (context.notes!.toLowerCase().contains('alter') ||
            context.notes!.toLowerCase().contains('mudanc'))) {
      add(
        CommercialSignalType.manyChanges,
        'Muitas alterações mencionadas nas observações.',
        0.65,
      );
    }

    if (context.missingFieldCount >= 1 && context.client != null) {
      add(
        CommercialSignalType.followupRequired,
        'Follow-up comercial recomendado para completar dados.',
        0.7,
      );
    }

    return List.unmodifiable(out);
  }

  @override
  List<CommercialRisk> detectRisks(
    CommercialContext context, {
    List<String> relatedWorkflow = const [],
    List<String> relatedMemory = const [],
  }) {
    final out = <CommercialRisk>[];
    var n = 0;

    void add(
      CommercialRiskType type,
      CommercialRiskSeverity severity,
      String description,
      double conf,
    ) {
      n++;
      out.add(
        CommercialRisk(
          riskId: 'crisk-$n',
          type: type,
          severity: severity,
          confidence: conf,
          description: description,
          relatedWorkflow: relatedWorkflow,
          relatedMemory: relatedMemory,
        ),
      );
    }

    if (context.venue == null || context.city == null) {
      add(
        CommercialRiskType.locationUndefined,
        CommercialRiskSeverity.high,
        'Local/cidade do evento indefinidos.',
        0.85,
      );
    }
    if (context.date == null || context.time == null) {
      add(
        CommercialRiskType.scheduleMissing,
        CommercialRiskSeverity.high,
        'Agenda (data/horário) incompleta.',
        0.85,
      );
    }
    if (context.missingFieldCount >= 4) {
      add(
        CommercialRiskType.unknownRequirements,
        CommercialRiskSeverity.warning,
        'Requisitos comerciais ainda pouco definidos.',
        0.75,
      );
    }
    if (context.notes?.toLowerCase().contains('contrato') == true) {
      add(
        CommercialRiskType.contractPending,
        CommercialRiskSeverity.warning,
        'Contrato mencionado como pendente.',
        0.7,
      );
    }
    if (context.notes?.toLowerCase().contains('pagament') == true) {
      add(
        CommercialRiskType.paymentPending,
        CommercialRiskSeverity.warning,
        'Pagamento mencionado como pendente.',
        0.7,
      );
    }
    if (context.audience == null) {
      add(
        CommercialRiskType.equipmentIncomplete,
        CommercialRiskSeverity.info,
        'Público indefinido — equipamento pode estar incompleto.',
        0.55,
      );
    }
    if (context.missingFieldCount >= 5) {
      add(
        CommercialRiskType.resourceShortage,
        CommercialRiskSeverity.warning,
        'Dados insuficientes para dimensionar recursos.',
        0.6,
      );
    }
    final signalsHint = (context.date ?? '').toLowerCase();
    if (signalsHint.contains('hoje') || signalsHint.contains('amanh')) {
      add(
        CommercialRiskType.deadlineRisk,
        CommercialRiskSeverity.critical,
        'Prazo curto eleva risco operacional/comercial.',
        0.88,
      );
    }

    return List.unmodifiable(out);
  }

  @override
  List<CommercialOpportunity> detectOpportunities(CommercialContext context) {
    final out = <CommercialOpportunity>[];
    var n = 0;
    final blob =
        '${context.eventType ?? ''} ${context.event ?? ''} ${context.notes ?? ''} '
                '${context.audience ?? ''}'
            .toLowerCase();

    void add(
      CommercialOpportunityType type,
      String justification,
      String impact,
      String recommendation,
      double conf,
    ) {
      n++;
      out.add(
        CommercialOpportunity(
          opportunityId: 'copp-$n',
          type: type,
          confidence: conf,
          justification: justification,
          estimatedImpact: impact,
          recommendation: recommendation,
        ),
      );
    }

    if (blob.contains('led') ||
        blob.contains('palco') ||
        blob.contains('show') ||
        blob.contains('corporativo')) {
      add(
        CommercialOpportunityType.ledPanel,
        'Evento com potencial de painel LED.',
        'Alto upsell visual',
        'Apresentar opção de painel LED (sem gerar orçamento).',
        0.72,
      );
    }
    if (blob.contains('vip') ||
        blob.contains('casamento') ||
        blob.contains('gala') ||
        blob.contains('premium')) {
      add(
        CommercialOpportunityType.premiumLighting,
        'Perfil premium sugere iluminação diferenciada.',
        'Médio-alto',
        'Sugerir pacote de iluminação premium.',
        0.7,
      );
    }
    if (blob.contains('externo') ||
        blob.contains('outdoor') ||
        blob.contains('praça') ||
        blob.contains('campo')) {
      add(
        CommercialOpportunityType.generator,
        'Local externo pode exigir energia autônoma.',
        'Médio',
        'Avaliar gerador como complemento.',
        0.68,
      );
      add(
        CommercialOpportunityType.backupPower,
        'Backup de energia reduz risco em externo.',
        'Médio',
        'Oferecer backup power.',
        0.65,
      );
      add(
        CommercialOpportunityType.roofStructure,
        'Estrutura de cobertura pode ser necessária.',
        'Médio',
        'Verificar necessidade de roof structure.',
        0.6,
      );
    }
    if (blob.contains('stream') ||
        blob.contains('online') ||
        blob.contains('híbrid') ||
        blob.contains('hibrid')) {
      add(
        CommercialOpportunityType.streaming,
        'Evento com menção a transmissão.',
        'Alto',
        'Sugerir pacote de streaming.',
        0.78,
      );
      add(
        CommercialOpportunityType.livestream,
        'Livestream complementar ao streaming.',
        'Alto',
        'Avaliar livestream dedicado.',
        0.74,
      );
    }
    if (blob.contains('drone') ||
        blob.contains('aéreo') ||
        blob.contains('aereo')) {
      add(
        CommercialOpportunityType.drone,
        'Cliente citou imagem aérea.',
        'Médio',
        'Incluir opção de drone na conversa.',
        0.8,
      );
    }
    if (blob.contains('efeito') ||
        blob.contains('fogos') ||
        blob.contains('pirotec') ||
        blob.contains('special')) {
      add(
        CommercialOpportunityType.specialEffects,
        'Potencial para efeitos especiais.',
        'Médio',
        'Discutir special effects com o cliente.',
        0.66,
      );
    }
    if (blob.contains('grava') ||
        blob.contains('record') ||
        blob.contains('filmagem')) {
      add(
        CommercialOpportunityType.recording,
        'Demanda de gravação detectada.',
        'Médio',
        'Sugerir pacote de recording.',
        0.7,
      );
    }

    // Default soft opportunities when VIP/audience large and little else matched.
    if (out.isEmpty && context.client != null) {
      add(
        CommercialOpportunityType.premiumLighting,
        'Base comercial presente — upsell leve de iluminação.',
        'Baixo-médio',
        'Mencionar opções de iluminação na próxima conversa.',
        0.45,
      );
    }

    return List.unmodifiable(out);
  }

  @override
  CommercialSummary generateSummary({
    required CommercialContext context,
    required List<CommercialSignal> signals,
    required List<CommercialRisk> risks,
    required List<CommercialOpportunity> opportunities,
    DateTime? at,
  }) {
    final now = (at ?? _clock()).toUtc();
    final criticalRisks = risks
        .where((r) => r.severity.rank >= CommercialRiskSeverity.high.rank)
        .length;
    final CommercialStatus level;
    if (criticalRisks >= 2 || opportunities.length >= 4) {
      level = CommercialStatus.critical;
    } else if (opportunities.length >= 2 || criticalRisks >= 1) {
      level = CommercialStatus.high;
    } else if (opportunities.isNotEmpty || risks.isNotEmpty) {
      level = CommercialStatus.medium;
    } else {
      level = CommercialStatus.low;
    }

    final situation = risks.isEmpty && context.missingFieldCount <= 1
        ? 'Situação comercial estável para continuidade da conversa.'
        : risks.isNotEmpty
        ? 'Há riscos comerciais que merecem atenção antes de avançar.'
        : 'Contexto comercial parcial — completar dados pendentes.';

    final nextAction = context.missingFieldCount >= 3
        ? 'Completar informações faltantes do evento.'
        : opportunities.isNotEmpty
        ? 'Apresentar oportunidade: ${opportunities.first.type.labelPt}.'
        : risks.isNotEmpty
        ? 'Mitigar risco: ${risks.first.type.labelPt}.'
        : 'Manter acompanhamento comercial.';

    return CommercialSummary(
      overallSituation: situation,
      clientLabel: context.client ?? 'Não informado',
      eventLabel: context.event ?? context.eventType ?? 'Não informado',
      pendingCount: context.missingFieldCount,
      riskCount: risks.length,
      opportunityCount: opportunities.length,
      nextAction: nextAction,
      nextContact: context.owner ?? context.client ?? 'Definir contato',
      opportunityLevel: level,
      generatedAt: now,
    );
  }

  @override
  CommercialSnapshot? buildSnapshot(
    CommercialAnalyzeInput input, {
    DateTime? at,
  }) {
    if (!input.capabilityEnabled) return null;
    final now = (at ?? _clock()).toUtc();
    final context = buildCommercialContext(input, at: now);
    final signals = detectSignals(context, at: now);
    final risks = detectRisks(
      context,
      relatedWorkflow: [?input.workflowId],
      relatedMemory: input.memoryIds,
    );
    final opportunities = detectOpportunities(context);
    final summary = generateSummary(
      context: context,
      signals: signals,
      risks: risks,
      opportunities: opportunities,
      at: now,
    );
    _seq++;
    final snap = CommercialSnapshot(
      context: context,
      signals: signals,
      risks: risks,
      opportunities: opportunities,
      recommendations: input.recommendations,
      insights: input.insights,
      summary: summary,
      generatedAt: now,
    );
    _snapshots['csnap-$_seq'] = snap;
    return snap;
  }

  String? _matchAfter(String text, List<String> prefixes) {
    for (final p in prefixes) {
      final i = text.indexOf(p);
      if (i < 0) continue;
      final rest = text.substring(i + p.length).trim();
      if (rest.isEmpty) continue;
      final token = rest.split(RegExp(r'[\s,.]')).first;
      if (token.isNotEmpty) return token;
    }
    return null;
  }
}
