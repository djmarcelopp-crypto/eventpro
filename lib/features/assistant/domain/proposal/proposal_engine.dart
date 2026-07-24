import 'proposal_checklist.dart';
import 'proposal_checklist_status.dart';
import 'proposal_context.dart';
import 'proposal_opportunity.dart';
import 'proposal_opportunity_type.dart';
import 'proposal_pending_item.dart';
import 'proposal_readiness.dart';
import 'proposal_risk.dart';
import 'proposal_risk_type.dart';
import 'proposal_snapshot.dart';
import 'proposal_stage.dart';
import 'proposal_suggestion.dart';
import 'proposal_summary.dart';

/// Input for proposal analysis (read-only; never mutates ERP).
class ProposalAnalyzeInput {
  const ProposalAnalyzeInput({
    required this.sourceText,
    this.proposedFields = const {},
    this.correlationId,
    this.sessionId,
    this.capabilityEnabled = false,
  });

  final String sourceText;
  final Map<String, Object?> proposedFields;
  final String? correlationId;
  final String? sessionId;
  final bool capabilityEnabled;
}

/// FEATURE-004 — proposal copilot engine (organize only; never creates quotes).
abstract class ProposalCopilotEngine {
  ProposalContext buildContext(ProposalAnalyzeInput input, {DateTime? at});
  ProposalChecklist buildChecklist(ProposalContext context, {DateTime? at});
  List<ProposalPendingItem> detectPending(ProposalContext context);
  List<ProposalRisk> detectRisks(ProposalContext context);
  List<ProposalOpportunity> detectOpportunities(ProposalContext context);
  List<ProposalSuggestion> buildSuggestions(ProposalContext context);
  ProposalReadiness calculateReadiness(
    ProposalContext context, {
    required List<ProposalPendingItem> pending,
    required List<ProposalRisk> risks,
    DateTime? at,
  });
  ProposalSnapshot? buildSnapshot(ProposalAnalyzeInput input, {DateTime? at});
}

class LocalProposalCopilotEngine implements ProposalCopilotEngine {
  LocalProposalCopilotEngine({DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;
  final Map<String, ProposalSnapshot> _snapshots = {};
  int _seq = 0;

  Map<String, ProposalSnapshot> get snapshots => Map.unmodifiable(_snapshots);

  @override
  ProposalContext buildContext(ProposalAnalyzeInput input, {DateTime? at}) {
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
        pick(const ['client', 'cliente', 'customer', 'name']) ??
        _matchAfter(text, const ['cliente ', 'client ']);
    final event =
        pick(const ['event', 'evento', 'title']) ??
        _matchAfter(text, const ['evento ', 'event ']);
    final venue = pick(const ['venue', 'local', 'place', 'location']);
    final date = pick(const ['date', 'data', 'startDate']);
    final time = pick(const [
      'time',
      'horario',
      'horário',
      'startAt',
      'startTime',
    ]);
    final structure = pick(const ['structure', 'estrutura', 'palco']);
    final power = pick(const ['power', 'energia', 'potencia', 'potência']);
    final setup = pick(const ['setup', 'montagem', 'loadIn']);
    final equipment = pick(const ['equipment', 'equipamentos', 'gear']);
    final team = pick(const ['team', 'equipe', 'crew']);
    final audience = pick(const [
      'audience',
      'publico',
      'público',
      'guests',
      'convidados',
    ]);
    final owner = pick(const ['owner', 'responsavel', 'responsável']);
    final notes = pick(const ['notes', 'observacoes', 'observações']);

    final known = [
      client,
      event,
      venue,
      date,
      time,
      structure,
      power,
      setup,
      equipment,
      team,
      audience,
      owner,
    ].where((v) => v != null && v.trim().isNotEmpty).length;

    final stage = _inferStage(known: known, text: text, fields: f);

    final confidence = (known / 12).clamp(0.0, 1.0);

    return ProposalContext(
      stage: stage,
      client: client,
      event: event,
      venue: venue,
      date: date,
      time: time,
      structure: structure,
      power: power,
      setup: setup,
      equipment: equipment,
      team: team,
      audience: audience,
      owner: owner,
      notes: notes,
      source: 'local.proposal',
      createdAt: now,
      correlationId: input.correlationId,
      sessionId: input.sessionId,
      confidence: confidence,
    );
  }

  @override
  ProposalChecklist buildChecklist(ProposalContext context, {DateTime? at}) {
    final now = (at ?? _clock()).toUtc();
    ProposalChecklistStatus statusOf(String? value, {bool mentioned = false}) {
      if (value != null && value.trim().isNotEmpty) {
        return ProposalChecklistStatus.confirmed;
      }
      if (mentioned) return ProposalChecklistStatus.unconfirmed;
      return ProposalChecklistStatus.unknown;
    }

    final text = (context.notes ?? '').toLowerCase();
    return ProposalChecklist(
      items: [
        ProposalChecklistItem(
          id: 'venue',
          label: 'Local confirmado',
          status: statusOf(context.venue),
        ),
        ProposalChecklistItem(
          id: 'date',
          label: 'Data confirmada',
          status: statusOf(context.date),
        ),
        ProposalChecklistItem(
          id: 'time',
          label: 'Horário confirmado',
          status: statusOf(context.time),
        ),
        ProposalChecklistItem(
          id: 'power',
          label: 'Energia confirmada',
          status: statusOf(context.power, mentioned: text.contains('energia')),
        ),
        ProposalChecklistItem(
          id: 'owner',
          label: 'Responsável confirmado',
          status: statusOf(context.owner),
        ),
        ProposalChecklistItem(
          id: 'special',
          label: 'Necessidades especiais',
          status: statusOf(
            context.notes,
            mentioned: text.contains('especial') || text.contains('vip'),
          ),
        ),
        ProposalChecklistItem(
          id: 'team',
          label: 'Equipe definida',
          status: statusOf(context.team),
        ),
        ProposalChecklistItem(
          id: 'equipment',
          label: 'Equipamentos definidos',
          status: statusOf(context.equipment),
        ),
      ],
      generatedAt: now,
    );
  }

  @override
  List<ProposalPendingItem> detectPending(ProposalContext context) {
    final items = <ProposalPendingItem>[];
    void add(String key, String message) {
      items.add(
        ProposalPendingItem(
          id: 'pending-$key',
          message: message,
          fieldKey: key,
        ),
      );
    }

    if (!_filled(context.client)) {
      add('client', 'Cliente não informado.');
    }
    if (!_filled(context.event)) {
      add('event', 'Evento não informado.');
    }
    if (!_filled(context.venue)) {
      add('venue', 'Local do evento não confirmado.');
    }
    if (!_filled(context.date)) {
      add('date', 'Data do evento não informada.');
    }
    if (!_filled(context.time)) {
      add('time', 'Cliente não informou horário.');
    }
    if (!_filled(context.power)) {
      add('power', 'Potência elétrica desconhecida.');
    }
    if (!_filled(context.audience)) {
      add('audience', 'Número de convidados não informado.');
    }
    if (!_filled(context.setup)) {
      add('setup', 'Janela de montagem não informada.');
    }
    if (!_filled(context.equipment)) {
      add('equipment', 'Equipamentos ainda não definidos.');
    }
    if (!_filled(context.team)) {
      add('team', 'Equipe ainda não definida.');
    }
    if (!_filled(context.owner)) {
      add('owner', 'Responsável pelo evento não confirmado.');
    }
    return items;
  }

  @override
  List<ProposalRisk> detectRisks(ProposalContext context) {
    final risks = <ProposalRisk>[];
    final pending = detectPending(context);

    if (!_filled(context.power)) {
      risks.add(
        const ProposalRisk(
          id: 'risk-power',
          type: ProposalRiskType.insufficientPower,
          reason: 'Potência elétrica não confirmada no contexto informado.',
          severity: 'WARNING',
        ),
      );
    }
    if (!_filled(context.setup)) {
      risks.add(
        const ProposalRisk(
          id: 'risk-setup',
          type: ProposalRiskType.shortSetup,
          reason: 'Janela de montagem ausente — risco de cronograma curto.',
          severity: 'ATTENTION',
        ),
      );
    }
    if (pending.length >= 4) {
      risks.add(
        ProposalRisk(
          id: 'risk-incomplete',
          type: ProposalRiskType.incompleteInformation,
          reason:
              'Há ${pending.length} pendências sem valor informado (nada foi assumido).',
          severity: 'WARNING',
        ),
      );
    }
    if (!_filled(context.date) || !_filled(context.time)) {
      risks.add(
        const ProposalRisk(
          id: 'risk-schedule',
          type: ProposalRiskType.tightSchedule,
          reason: 'Data e/ou horário incompletos no contexto.',
          severity: 'ATTENTION',
        ),
      );
    }
    if (!_filled(context.venue)) {
      risks.add(
        const ProposalRisk(
          id: 'risk-venue',
          type: ProposalRiskType.unknownVenue,
          reason: 'Local desconhecido ou não confirmado.',
          severity: 'WARNING',
        ),
      );
    }
    if (!_filled(context.team)) {
      risks.add(
        const ProposalRisk(
          id: 'risk-team',
          type: ProposalRiskType.missingTeam,
          reason: 'Equipe operacional ainda não definida.',
          severity: 'ATTENTION',
        ),
      );
    }
    if (!_filled(context.equipment)) {
      risks.add(
        const ProposalRisk(
          id: 'risk-equipment',
          type: ProposalRiskType.missingEquipment,
          reason: 'Lista de equipamentos ainda não definida.',
          severity: 'ATTENTION',
        ),
      );
    }
    return risks;
  }

  @override
  List<ProposalOpportunity> detectOpportunities(ProposalContext context) {
    final text =
        '${context.notes ?? ''} ${context.event ?? ''} ${context.structure ?? ''}'
            .toLowerCase();
    final ops = <ProposalOpportunity>[];

    void maybe(ProposalOpportunityType type, String justification) {
      ops.add(
        ProposalOpportunity(
          id: 'opp-${type.name}',
          type: type,
          justification: justification,
          confidence: 0.55,
        ),
      );
    }

    if (text.contains('led') || text.contains('tela') || text.contains('vip')) {
      maybe(
        ProposalOpportunityType.ledPanel,
        'Contexto menciona visual/VIP — painel de LED pode elevar a proposta.',
      );
    }
    if (text.contains('luz') ||
        text.contains('iluminação') ||
        text.contains('iluminacao') ||
        text.contains('cênica') ||
        text.contains('cenica')) {
      maybe(
        ProposalOpportunityType.scenicLighting,
        'Há indício de necessidade visual — iluminação cênica é candidata.',
      );
    }
    if (text.contains('chuva') ||
        text.contains('externo') ||
        text.contains('outdoor') ||
        text.contains('cobertura')) {
      maybe(
        ProposalOpportunityType.coverage,
        'Evento com exposição externa — cobertura pode reduzir risco climático.',
      );
    }
    if (text.contains('stream') ||
        text.contains('ao vivo') ||
        text.contains('online')) {
      maybe(
        ProposalOpportunityType.streaming,
        'Há menção a transmissão — streaming pode complementar a proposta.',
      );
    }
    if (!_filled(context.power) || text.contains('gerador')) {
      maybe(
        ProposalOpportunityType.generator,
        'Energia não confirmada ou gerador citado — backup energético é oportunidade.',
      );
    }
    if (text.contains('marca') ||
        text.contains('backdrop') ||
        text.contains('branding')) {
      maybe(
        ProposalOpportunityType.backdrop,
        'Contexto de marca/branding — backdrop é candidata comercial.',
      );
    }
    if (text.contains('som') ||
        text.contains('áudio') ||
        text.contains('audio') ||
        (context.audience != null && _parseGuests(context.audience!) >= 200)) {
      maybe(
        ProposalOpportunityType.additionalSound,
        'Público/áudio sugere necessidade de reforço sonoro.',
      );
    }

    // If nothing matched but event exists, keep zero opportunities (never invent).
    return ops;
  }

  @override
  List<ProposalSuggestion> buildSuggestions(ProposalContext context) {
    final qs = <ProposalSuggestion>[];
    void ask(String field, String question) {
      qs.add(
        ProposalSuggestion(
          id: 'ask-$field',
          question: question,
          relatedField: field,
        ),
      );
    }

    if (!_filled(context.power)) {
      ask('power', 'Qual a potência disponível?');
    }
    if (!_filled(context.venue)) {
      ask('venue', 'Haverá acesso para caminhão?');
    }
    if (!_filled(context.setup)) {
      ask('setup', 'Qual horário de desmontagem?');
    }
    if (!_filled(context.time)) {
      ask('time', 'Qual o horário de início do evento?');
    }
    if (!_filled(context.audience)) {
      ask('audience', 'Quantos convidados são esperados?');
    }
    if (!_filled(context.equipment)) {
      ask('equipment', 'Quais equipamentos já estão definidos?');
    }
    if (!_filled(context.team)) {
      ask('team', 'Qual equipe técnica estará disponível?');
    }
    return qs;
  }

  @override
  ProposalReadiness calculateReadiness(
    ProposalContext context, {
    required List<ProposalPendingItem> pending,
    required List<ProposalRisk> risks,
    DateTime? at,
  }) {
    final now = (at ?? _clock()).toUtc();
    // 12 dimensions × ~8 pts ≈ 100. Only award points for known facts.
    const keys = <(String, int)>[
      ('client', 8),
      ('event', 8),
      ('venue', 10),
      ('date', 10),
      ('time', 8),
      ('structure', 6),
      ('power', 10),
      ('setup', 8),
      ('equipment', 10),
      ('team', 8),
      ('audience', 6),
      ('owner', 8),
    ];
    final basis = <String>[];
    var score = 0;
    for (final (key, pts) in keys) {
      final filled = switch (key) {
        'client' => _filled(context.client),
        'event' => _filled(context.event),
        'venue' => _filled(context.venue),
        'date' => _filled(context.date),
        'time' => _filled(context.time),
        'structure' => _filled(context.structure),
        'power' => _filled(context.power),
        'setup' => _filled(context.setup),
        'equipment' => _filled(context.equipment),
        'team' => _filled(context.team),
        'audience' => _filled(context.audience),
        'owner' => _filled(context.owner),
        _ => false,
      };
      if (filled) {
        score += pts;
        basis.add('$key:+$pts');
      } else {
        basis.add('$key:0');
      }
    }
    // Soft penalty for many risks (never fabricate risk away).
    if (risks.length >= 5) {
      score = (score - 8).clamp(0, 100);
      basis.add('riskPenalty:-8');
    } else if (risks.length >= 3) {
      score = (score - 4).clamp(0, 100);
      basis.add('riskPenalty:-4');
    }

    final stage = score >= 75 && pending.isEmpty
        ? ProposalStage.readyForProposal
        : context.stage;

    return ProposalReadiness(
      score: score.clamp(0, 100),
      stage: stage,
      basis: basis,
      calculatedAt: now,
    );
  }

  @override
  ProposalSnapshot? buildSnapshot(ProposalAnalyzeInput input, {DateTime? at}) {
    if (!input.capabilityEnabled) return null;
    final now = (at ?? _clock()).toUtc();
    final context = buildContext(input, at: now);
    final checklist = buildChecklist(context, at: now);
    final pending = detectPending(context);
    final risks = detectRisks(context);
    final opportunities = detectOpportunities(context);
    final suggestions = buildSuggestions(context);
    final readiness = calculateReadiness(
      context,
      pending: pending,
      risks: risks,
      at: now,
    );
    final stage = readiness.stage;
    final summary = ProposalSummary.fromParts(
      stage: stage,
      readiness: readiness,
      pending: pending,
      riskCount: risks.length,
      opportunityCount: opportunities.length,
      suggestionCount: suggestions.length,
      client: context.client,
      event: context.event,
    );

    _seq++;
    final snap = ProposalSnapshot(
      context: ProposalContext(
        stage: stage,
        client: context.client,
        event: context.event,
        venue: context.venue,
        date: context.date,
        time: context.time,
        structure: context.structure,
        power: context.power,
        setup: context.setup,
        equipment: context.equipment,
        team: context.team,
        audience: context.audience,
        owner: context.owner,
        notes: context.notes,
        source: context.source,
        createdAt: context.createdAt,
        correlationId: context.correlationId,
        sessionId: context.sessionId,
        confidence: context.confidence,
      ),
      checklist: checklist,
      pendingItems: pending,
      risks: risks,
      opportunities: opportunities,
      suggestions: suggestions,
      readiness: readiness,
      summary: summary,
      generatedAt: now,
    );
    final id = input.correlationId ?? 'proposal-$_seq';
    _snapshots[id] = snap;
    return snap;
  }

  ProposalStage _inferStage({
    required int known,
    required String text,
    required Map<String, Object?> fields,
  }) {
    final stageField = fields['stage']?.toString().toUpperCase();
    if (stageField != null) {
      for (final s in ProposalStage.values) {
        if (s.labelPt == stageField || s.name.toUpperCase() == stageField) {
          return s;
        }
      }
    }
    if (text.contains('proposta enviada') || text.contains('proposal sent')) {
      return ProposalStage.proposalSent;
    }
    if (text.contains('aguardando cliente') || text.contains('waiting')) {
      return ProposalStage.waitingClient;
    }
    if (text.contains('fechado') || text.contains('closed')) {
      return ProposalStage.closed;
    }
    if (text.contains('preço') ||
        text.contains('preco') ||
        text.contains('pricing')) {
      return ProposalStage.pricing;
    }
    if (text.contains('revisão') || text.contains('revisao')) {
      return ProposalStage.review;
    }
    if (known >= 9) return ProposalStage.readyForProposal;
    if (known >= 6) return ProposalStage.requirements;
    if (known >= 3) return ProposalStage.discovery;
    return ProposalStage.newLead;
  }

  bool _filled(String? v) => v != null && v.trim().isNotEmpty;

  int _parseGuests(String raw) {
    final m = RegExp(r'\d+').firstMatch(raw);
    if (m == null) return 0;
    return int.tryParse(m.group(0)!) ?? 0;
  }

  String? _matchAfter(String text, List<String> prefixes) {
    for (final p in prefixes) {
      final i = text.indexOf(p);
      if (i < 0) continue;
      final rest = text.substring(i + p.length).trim();
      if (rest.isEmpty) continue;
      final token = rest.split(RegExp(r'[\s,.;]')).first;
      if (token.isNotEmpty) return token;
    }
    return null;
  }
}
