import '../../models/assistant_read_filter.dart';
import '../../models/assistant_read_pagination.dart';
import '../../models/assistant_read_sort.dart';
import '../../models/assistant_read_query.dart';
import '../../utils/assistant_text_normalizer.dart';
import '../play_agenda_tools/play_agenda_tools.dart';
import '../play_module_query/play_module.dart';
import 'play_query_plan.dart';
import 'play_query_plan_step.dart';
import 'play_query_planner_input.dart';
import 'play_query_planner_kind.dart';

/// Pure and deterministic C3 query planner.
///
/// Same input + same context => same plan. Never touches Supabase, databases,
/// repositories, widgets or presentation providers — it only consumes the
/// abstractions produced upstream (Context Memory, C1 date resolution, intent)
/// and emits a read-only [PlayQueryPlan] consumed by the C2 module query port.
class PlayQueryPlanner {
  const PlayQueryPlanner();

  static const List<String> _agendaKeywords = [
    'agenda',
    'compromisso',
    'compromissos',
    'reuniao',
    'reunião',
    'ocupacao',
    'ocupação',
    'disponibilidade',
    'agendado',
    'marcado',
    // FEATURE-025 — plain-spoken ways of asking about the schedule. Without
    // these, "Tenho alguma coisa amanhã?" and "O que tenho hoje?" fell through
    // to the casual path and answered without consulting anything.
    'tenho alguma coisa',
    'tenho algo',
    'alguma coisa marcada',
    'o que tenho',
    'o que eu tenho',
    'tenho compromisso',
    'proximo evento',
    'próximo evento',
    'proximo compromisso',
    'próximo compromisso',
    'conflito',
    'conflitos',
  ];

  /// FEATURE-025 — availability wording. Kept apart from [_agendaKeywords]
  /// because "disponível" also belongs to the equipment module, and the
  /// equipment read must win there.
  static const List<String> _agendaAvailabilityKeywords = [
    'estou livre',
    'estou ocupado',
    'livre',
    'disponivel',
    'disponível',
    'tenho espaco',
    'tenho espaço',
    'tenho horario',
    'tenho horário',
  ];

  static const List<String> _agendaDetailsKeywords = [
    'que horas',
    'detalhe',
    'detalhes',
    'informacoes do evento',
    'informações do evento',
  ];

  static const List<String> _clientKeywords = ['cliente', 'client'];

  static const List<String> _quoteKeywords = [
    'orcamento',
    'orçamento',
    'orcamentos',
    'orçamentos',
    'proposta',
    'cotacao',
    'cotação',
    'orc-',
  ];

  static const List<String> _eventKeywords = [
    'evento',
    'eventos',
    'festa',
    'show',
  ];

  /// C5.11 — inventory/equipment module keywords.
  static const List<String> _equipmentKeywords = [
    'equipamento',
    'equipamentos',
    'estoque',
  ];

  /// CP-4 — contract module keywords. These are the same tokens that used to
  /// live in `PlayToolRegistry.pendingTopics[PlayModule.contract]`, so the turn
  /// that used to be answered with "ainda não está conectado" now resolves to a
  /// real read. `ctr-` catches the canonical public number.
  static const List<String> _contractKeywords = [
    'contrato',
    'contratos',
    'vigencia',
    'vigência',
    'ctr-',
  ];

  /// CP-5 — operations (operational lots) module keywords. Same tokens that used
  /// to live in `PlayToolRegistry.pendingTopics[PlayModule.operationalLot]`, so
  /// the turn answered with "ainda não está conectado" now resolves to a real
  /// read. `lot-` catches the canonical public number.
  static const List<String> _operationalLotKeywords = [
    'lote',
    'lotes',
    'operacao',
    'operação',
    'operacoes',
    'operações',
    'lot-',
  ];

  /// CP-5 — logistics (fleet) module keywords. Same tokens that used to live in
  /// `PlayToolRegistry.pendingTopics[PlayModule.vehicle]`.
  ///
  /// The bare word "placa" is deliberately absent: in this ERP it also names an
  /// audio panel ("placa de som"), so a plate only anchors the fleet when it
  /// has the plate shape (`ABC-1234` / `ABC1234`).
  static const List<String> _vehicleKeywords = [
    'veiculo',
    'veículo',
    'veiculos',
    'veículos',
    'frota',
    'transporte',
    'frete',
    'caminhao',
    'caminhão',
    'logistica',
    'logística',
  ];

  static final RegExp _plateTokenPattern = RegExp(r'\b[a-z]{3}-?\d{4}\b');

  /// A plate-shaped token only anchors the fleet when the phrase says "placa":
  /// public numbers such as `CTR-2026-0001` and `LOT-2026-0001` share the same
  /// shape and belong to other modules.
  static bool _hasPlateToken(String text) =>
      text.contains('placa') && _plateTokenPattern.hasMatch(text);

  static const List<String> _writeIntents = [
    'createevent',
    'createquote',
    'updateevent',
  ];

  PlayQueryPlan plan(PlayQueryPlannerInput input) {
    final text = input.sourceText.trim().toLowerCase();
    final intent = input.intentTypeName.toLowerCase();
    final resolution = input.dateResolution;
    final caps = input.capabilities;

    final windowFrom = resolution?.dateFrom ?? _dayFromField(input, 'dateFrom');
    final windowTo = resolution?.dateTo ?? _dayFromField(input, 'dateTo');
    final dateLabel =
        resolution?.label ?? _stringField(input.fields['dateLabel']);
    final hasWindow = windowFrom != null || windowTo != null;

    // FEATURE-025 — optional time-of-day window ("depois das 20h").
    final periodFrom = _dateTimeField(input, 'periodFrom');
    final periodTo = _dateTimeField(input, 'periodTo');

    if (_writeIntents.contains(intent)) {
      return _unsupported(
        input: input,
        windowFrom: windowFrom,
        windowTo: windowTo,
        dateLabel: dateLabel,
        reason:
            'Planner C3 é somente leitura: a intenção "$intent" exige um fluxo de escrita dedicado. Nenhuma consulta planejada.',
      );
    }

    final clientName = _stringField(input.fields['client']);
    final eventName = _stringField(input.fields['event']);
    final equipmentSearch = _stringField(input.fields['equipmentSearch']);
    final mentionsEvent = _hasAny(text, _eventKeywords);
    final mentionsAgenda = _hasAny(text, _agendaKeywords);
    final mentionsAvailability = _hasAny(text, _agendaAvailabilityKeywords);
    final mentionsConflict = text.contains('conflito');
    final mentionsNextEvent =
        text.contains('proximo evento') ||
        text.contains('próximo evento') ||
        text.contains('proximo compromisso') ||
        text.contains('próximo compromisso');
    final mentionsClient = _hasAny(text, _clientKeywords);
    final mentionsQuote = _hasAny(text, _quoteKeywords);
    final mentionsEquipment = _hasAny(text, _equipmentKeywords);
    final equipmentWanted = intent == 'equipmentread' || mentionsEquipment;
    final mentionsContract = _hasAny(text, _contractKeywords);
    final contractWanted = intent == 'contractread' || mentionsContract;
    final mentionsOperationalLot = _hasAny(text, _operationalLotKeywords);
    final operationalLotWanted =
        intent == 'operationallotread' || mentionsOperationalLot;
    final mentionsVehicle =
        _hasAny(text, _vehicleKeywords) || _hasPlateToken(text);
    final vehicleWanted = intent == 'vehicleread' || mentionsVehicle;

    /// Agenda/quote steps derived purely from "event + window" are suppressed
    /// when the turn is about inventory equipment (C5.11), so
    /// "Quais equipamentos estão livres para o próximo evento?" queries stock
    /// instead of mixing in agenda/quote reads.
    final eventDerived = hasWindow && mentionsEvent && !equipmentWanted;

    final agendaWanted =
        intent == 'checkschedule' ||
        intent == 'checkavailability' ||
        intent == 'checkconflicts' ||
        mentionsAgenda ||
        eventDerived ||
        (mentionsAvailability && !equipmentWanted);
    final clientWanted =
        intent == 'searchclient' || mentionsClient || clientName != null;
    final quoteWanted =
        intent == 'readquote' ||
        intent == 'quotestatusread' ||
        mentionsQuote ||
        eventDerived;
    final genericEventWanted = mentionsEvent;

    /// FASE 4C — the word "evento" may be a *return field*, not an anchor:
    /// "liste os últimos orçamentos informando número, cliente, evento e valor"
    /// asks for quotes and names "evento" as one of the columns. When the same
    /// sentence already names a concrete module (orçamento, cliente, estoque,
    /// contrato, lote, veículo), that is the intent and no event has to be
    /// disambiguated. The ambiguity question stays for the turn whose *only*
    /// signal is a generic event noun ("Como está meu evento?").
    final concreteModuleWanted =
        quoteWanted ||
        clientWanted ||
        equipmentWanted ||
        contractWanted ||
        operationalLotWanted ||
        vehicleWanted;

    // Ambiguity: a generic event mention without a date, an event entity or a
    // client anchor cannot identify *which* event to consult. We never choose
    // arbitrarily — we preserve the available context for the next stage.
    if (genericEventWanted &&
        !concreteModuleWanted &&
        !hasWindow &&
        eventName == null &&
        clientName == null) {
      return PlayQueryPlan(
        id: _planId('needsClarification'),
        kind: PlayQueryPlannerKind.needsClarification,
        intentTypeName: input.intentTypeName,
        dateFrom: windowFrom,
        dateTo: windowTo,
        dateLabel: dateLabel,
        clarificationReason:
            'Não identifiquei qual evento consultar. Informe a data ou o nome do evento.',
        reason:
            'Evento genérico sem data nem contexto — esclarecimento necessário.',
        candidateModules: [PlayModule.agenda.name, PlayModule.quote.name],
      );
    }

    final steps = <PlayQueryPlanStep>[];
    final disabled = <String>[];
    final candidates = <String>[];

    if (agendaWanted) {
      candidates.add(PlayModule.agenda.name);
      if (caps.canExecuteStructuredAgendaRead) {
        steps.add(
          _agendaStep(
            windowFrom: windowFrom,
            windowTo: windowTo,
            dateLabel: dateLabel,
            periodStart: periodFrom,
            periodEnd: periodTo,
            agendaTool: _selectAgendaTool(
              intent: intent,
              mentionsAvailability: mentionsAvailability,
              mentionsConflict: mentionsConflict,
              mentionsNextEvent: mentionsNextEvent,
              mentionsDetails: _hasAny(text, _agendaDetailsKeywords),
              eventName: eventName,
            ),
          ),
        );
      } else {
        disabled.add(AssistantReadCapabilities.structuredAgendaRead);
      }
    }

    if (quoteWanted) {
      candidates.add(PlayModule.quote.name);
      if (caps.canExecuteStructuredQuoteRead) {
        final dependsOn = (hasWindow && mentionsEvent)
            ? const [PlayModule.agenda]
            : const <PlayModule>[];
        steps.add(
          _quoteStep(
            windowFrom: windowFrom,
            windowTo: windowTo,
            dateLabel: dateLabel,
            dependsOn: dependsOn,
            statusFilters: _quoteStatusFilters(text),
          ),
        );
      } else {
        disabled.add(AssistantReadCapabilities.structuredQuoteRead);
      }
    }

    if (clientWanted) {
      candidates.add(PlayModule.client.name);
      if (caps.canExecuteStructuredClientRead) {
        steps.add(_clientStep(clientName: clientName, dateLabel: dateLabel));
      } else {
        disabled.add(AssistantReadCapabilities.structuredClientRead);
      }
    }

    if (equipmentWanted) {
      candidates.add(PlayModule.equipment.name);
      if (caps.canExecuteStructuredEquipmentRead) {
        steps.add(_equipmentStep(text: text, searchTerm: equipmentSearch));
      } else {
        disabled.add(AssistantReadCapabilities.structuredEquipmentRead);
      }
    }

    // CP-4 — Contracts, read-only. Only a read step can ever be produced here;
    // there is no contract write capability to reach for.
    if (contractWanted) {
      candidates.add(PlayModule.contract.name);
      if (caps.canExecuteStructuredContractRead) {
        steps.add(
          _contractStep(
            statusFilters: _contractStatusFilters(
              AssistantTextNormalizer.fold(text),
            ),
          ),
        );
      } else {
        disabled.add(AssistantReadCapabilities.structuredContractRead);
      }
    }

    // CP-5 — Operações (lotes), read-only. Only a read step can ever be
    // produced here; there is no lot write capability to reach for.
    if (operationalLotWanted) {
      candidates.add(PlayModule.operationalLot.name);
      if (caps.canExecuteStructuredOperationalLotRead) {
        steps.add(
          _operationalLotStep(
            statusFilters: _operationalLotStatusFilters(
              AssistantTextNormalizer.fold(text),
            ),
          ),
        );
      } else {
        disabled.add(AssistantReadCapabilities.structuredOperationalLotRead);
      }
    }

    // CP-5 — Logística (frota), read-only. Only a read step can ever be
    // produced here; there is no vehicle write capability to reach for.
    if (vehicleWanted) {
      candidates.add(PlayModule.vehicle.name);
      if (caps.canExecuteStructuredVehicleRead) {
        steps.add(
          _vehicleStep(
            statusFilters: _vehicleStatusFilters(
              AssistantTextNormalizer.fold(text),
            ),
          ),
        );
      } else {
        disabled.add(AssistantReadCapabilities.structuredVehicleRead);
      }
    }

    if (steps.isEmpty) {
      if (disabled.isNotEmpty) {
        return _unsupported(
          input: input,
          windowFrom: windowFrom,
          windowTo: windowTo,
          dateLabel: dateLabel,
          candidateModules: candidates,
          disabledCapabilities: disabled,
          reason:
              'Módulo(s) desejado(s) com capability desabilitada: ${disabled.join(', ')}. Nenhuma consulta executada (sem fallback inventado).',
        );
      }
      return _unsupported(
        input: input,
        windowFrom: windowFrom,
        windowTo: windowTo,
        dateLabel: dateLabel,
        reason:
            'Nenhum módulo de consulta identificado para a pergunta — nada a executar.',
      );
    }

    final moduleIds = steps.map((s) => s.module.name).join('+');
    return PlayQueryPlan(
      id: _planId('query-$moduleIds'),
      kind: PlayQueryPlannerKind.query,
      intentTypeName: input.intentTypeName,
      steps: steps,
      candidateModules: candidates,
      disabledCapabilities: disabled,
      dateFrom: windowFrom,
      dateTo: windowTo,
      dateLabel: dateLabel,
      reason:
          'Consulta determinística planejada para '
          '${steps.map((s) => s.module.labelPt).join(', ')}.',
    );
  }

  static PlayQueryPlanStep _agendaStep({
    required DateTime? windowFrom,
    required DateTime? windowTo,
    required String? dateLabel,
    DateTime? periodStart,
    DateTime? periodEnd,
    PlayAgendaToolId? agendaTool,
  }) {
    return PlayQueryPlanStep(
      module: PlayModule.agenda,
      priority: 1,
      windowFrom: windowFrom,
      windowTo: windowTo,
      periodStart: periodStart,
      periodEnd: periodEnd,
      agendaTool: agendaTool,
      sorting: const [AssistantReadSort(field: 'start', ascending: true)],
      pagination: const AssistantReadPagination(),
      reason:
          'Consulta de ocupações da agenda${_windowReason(windowFrom, windowTo, dateLabel)}'
          '${agendaTool == null ? '' : ' via ${agendaTool.wireName}'}.',
    );
  }

  /// FEATURE-025 — chooses the concrete agenda tool. Deterministic precedence:
  /// conflicts → availability → next event → details. Null means a plain
  /// listing for the resolved window (the common "o que tenho no dia X?").
  static PlayAgendaToolId? _selectAgendaTool({
    required String intent,
    required bool mentionsAvailability,
    required bool mentionsConflict,
    required bool mentionsNextEvent,
    required bool mentionsDetails,
    required String? eventName,
  }) {
    if (mentionsConflict || intent == 'checkconflicts') {
      return PlayAgendaToolId.checkConflicts;
    }
    if (intent == 'checkavailability' || mentionsAvailability) {
      return PlayAgendaToolId.checkAvailability;
    }
    if (mentionsNextEvent) return PlayAgendaToolId.findEvent;
    if (mentionsDetails && eventName != null) {
      return PlayAgendaToolId.getEventDetails;
    }
    return null;
  }

  static PlayQueryPlanStep _quoteStep({
    required DateTime? windowFrom,
    required DateTime? windowTo,
    required String? dateLabel,
    required List<PlayModule> dependsOn,
    List<AssistantReadFilter> statusFilters = const [],
  }) {
    return PlayQueryPlanStep(
      module: PlayModule.quote,
      priority: 2,
      windowFrom: windowFrom,
      windowTo: windowTo,
      filters: statusFilters,
      sorting: const [AssistantReadSort(field: 'createdAt', ascending: false)],
      pagination: const AssistantReadPagination(),
      dependsOn: dependsOn,
      reason:
          'Consulta de orçamentos${_windowReason(windowFrom, windowTo, dateLabel)}.',
    );
  }

  /// C5.9 — maps natural status wording to the existing quote `status` filter
  /// (the adapter already supports `eq` and `in`). "vencido" is intentionally
  /// left unfiltered: it is a validity concern the model resolves from the
  /// allowlisted `validUntilIso` facts.
  ///
  /// The vocabulary here mirrors [AssistantReadStatusLexicon] — the same
  /// mapping the deterministic read planner already applies. Without the
  /// terminal branches a question like "quais orçamentos foram recusados?"
  /// produced **no** filter and answered with the whole quote list, including
  /// approved ones.
  static List<AssistantReadFilter> _quoteStatusFilters(String folded) {
    if (folded.contains('aprovado')) {
      return const [
        AssistantReadFilter(field: 'status', operator: 'eq', value: 'approved'),
      ];
    }
    if (folded.contains('enviado')) {
      return const [
        AssistantReadFilter(field: 'status', operator: 'eq', value: 'sent'),
      ];
    }
    if (folded.contains('aguardando')) {
      return const [
        AssistantReadFilter(field: 'status', operator: 'eq', value: 'sent'),
      ];
    }
    if (folded.contains('pendente')) {
      return const [
        AssistantReadFilter(
          field: 'status',
          operator: 'in',
          value: 'draft,sent',
        ),
      ];
    }
    if (folded.contains('aberto')) {
      return const [
        AssistantReadFilter(
          field: 'status',
          operator: 'in',
          value: 'draft,sent',
        ),
      ];
    }
    if (folded.contains('recusad')) {
      return const [
        AssistantReadFilter(field: 'status', operator: 'eq', value: 'rejected'),
      ];
    }
    if (folded.contains('cancelad')) {
      return const [
        AssistantReadFilter(field: 'status', operator: 'eq', value: 'cancelled'),
      ];
    }
    if (folded.contains('rascunho')) {
      return const [
        AssistantReadFilter(field: 'status', operator: 'eq', value: 'draft'),
      ];
    }
    return const [];
  }

  static PlayQueryPlanStep _clientStep({
    required String? clientName,
    required String? dateLabel,
  }) {
    final name = clientName?.trim();
    return PlayQueryPlanStep(
      module: PlayModule.client,
      priority: 3,
      filters: name == null || name.isEmpty
          ? const []
          : [
              AssistantReadFilter(
                field: 'name',
                operator: 'contains',
                value: name,
              ),
            ],
      sorting: const [AssistantReadSort(field: 'name', ascending: true)],
      pagination: const AssistantReadPagination(),
      reason: name == null || name.isEmpty
          ? 'Consulta de clientes.'
          : 'Busca de cliente por nome "$name".',
    );
  }

  /// C5.11 — inventory read step. Status filters are derived deterministically
  /// from natural wording; a specific search term becomes a `name contains`
  /// filter the adapter applies over name/serial/barcode.
  static PlayQueryPlanStep _equipmentStep({
    required String text,
    String? searchTerm,
  }) {
    // A specific item ("O QSC 12.2 está disponível?") never filters by status
    // alone: every compatible record reaches the model so it can report each
    // unit's real status instead of picking arbitrarily. Status filters apply
    // to aggregate listings ("Quais equipamentos estão disponíveis?").
    final hasTerm = searchTerm != null && searchTerm.trim().isNotEmpty;
    final filters = <AssistantReadFilter>[
      if (!hasTerm)
        ..._equipmentStatusFilters(AssistantTextNormalizer.fold(text)),
      if (hasTerm)
        AssistantReadFilter(
          field: 'name',
          operator: 'contains',
          value: searchTerm.trim(),
        ),
    ];
    return PlayQueryPlanStep(
      module: PlayModule.equipment,
      priority: 4,
      filters: filters,
      sorting: const [AssistantReadSort(field: 'name', ascending: true)],
      pagination: const AssistantReadPagination(),
      reason:
          'Consulta de equipamentos do estoque'
          '${_filterReason(filters)}.',
    );
  }

  /// C5.11 — maps natural status wording to the equipment `status` filter.
  /// "indisponível" is checked before "disponível" (substring overlap) and
  /// maps to the three non-available statuses.
  static List<AssistantReadFilter> _equipmentStatusFilters(String folded) {
    if (folded.contains('manutencao')) {
      return const [
        AssistantReadFilter(
          field: 'status',
          operator: 'eq',
          value: 'maintenance',
        ),
      ];
    }
    if (folded.contains('indisponivel') ||
        folded.contains('indisponiveis') ||
        folded.contains('parado') ||
        folded.contains('parados') ||
        folded.contains('em uso')) {
      return const [
        AssistantReadFilter(
          field: 'status',
          operator: 'in',
          value: 'reserved,maintenance,inactive',
        ),
      ];
    }
    if (folded.contains('alugado')) {
      return const [
        AssistantReadFilter(field: 'status', operator: 'eq', value: 'reserved'),
      ];
    }
    if (folded.contains('inativo') || folded.contains('inativos')) {
      return const [
        AssistantReadFilter(field: 'status', operator: 'eq', value: 'inactive'),
      ];
    }
    if (folded.contains('disponivel') ||
        folded.contains('disponiveis') ||
        folded.contains('livre')) {
      return const [
        AssistantReadFilter(
          field: 'status',
          operator: 'eq',
          value: 'available',
        ),
      ];
    }
    return const [];
  }

  static String _filterReason(List<AssistantReadFilter> filters) {
    if (filters.isEmpty) return ' (listagem)';
    final parts = [
      for (final filter in filters)
        '${filter.field} ${filter.operator} ${filter.value}',
    ];
    return ' (${parts.join(', ')})';
  }

  /// CP-4 — contract read step. Read-only: the step can only carry filters, and
  /// no contract write step exists anywhere in this planner.
  static PlayQueryPlanStep _contractStep({
    List<AssistantReadFilter> statusFilters = const [],
  }) {
    return PlayQueryPlanStep(
      module: PlayModule.contract,
      priority: 5,
      filters: statusFilters,
      sorting: const [AssistantReadSort(field: 'createdAt', ascending: false)],
      pagination: const AssistantReadPagination(),
      reason: 'Consulta de contratos${_filterReason(statusFilters)}.',
    );
  }

  /// CP-4 — maps natural status wording to the contract `status` filter.
  ///
  /// Order matters: "inativo" contains "ativo", and "vencido" is a plain-language
  /// synonym for the `expired` status, so both are matched before the generic
  /// active branch. Contract statuses are `draft`, `generated`, `sent`,
  /// `signed`, `cancelled`, `expired`.
  static List<AssistantReadFilter> _contractStatusFilters(String folded) {
    if (folded.contains('cancelad')) {
      return const [
        AssistantReadFilter(field: 'status', operator: 'eq', value: 'cancelled'),
      ];
    }
    if (folded.contains('expirad') ||
        folded.contains('vencid') ||
        folded.contains('inativ')) {
      return const [
        AssistantReadFilter(field: 'status', operator: 'eq', value: 'expired'),
      ];
    }
    if (folded.contains('assinad')) {
      return const [
        AssistantReadFilter(field: 'status', operator: 'eq', value: 'signed'),
      ];
    }
    if (folded.contains('rascunho')) {
      return const [
        AssistantReadFilter(field: 'status', operator: 'eq', value: 'draft'),
      ];
    }
    if (folded.contains('enviad')) {
      return const [
        AssistantReadFilter(field: 'status', operator: 'eq', value: 'sent'),
      ];
    }
    if (folded.contains('gerad')) {
      return const [
        AssistantReadFilter(field: 'status', operator: 'eq', value: 'generated'),
      ];
    }
    if (folded.contains('ativ')) {
      return const [
        AssistantReadFilter(
          field: 'status',
          operator: 'in',
          value: 'generated,sent,signed',
        ),
      ];
    }
    return const [];
  }

  /// CP-5 — operational-lot read step. Read-only: the step can only carry
  /// filters, and no lot write step exists anywhere in this planner.
  static PlayQueryPlanStep _operationalLotStep({
    List<AssistantReadFilter> statusFilters = const [],
  }) {
    return PlayQueryPlanStep(
      module: PlayModule.operationalLot,
      priority: 5,
      filters: statusFilters,
      sorting: const [AssistantReadSort(field: 'createdAt', ascending: false)],
      pagination: const AssistantReadPagination(),
      reason: 'Consulta de lotes operacionais${_filterReason(statusFilters)}.',
    );
  }

  /// CP-5 — maps natural status wording to the operational-lot `status` filter.
  ///
  /// Order matters: `cancelado`/`finalizado` are terminal and are matched before
  /// the generic "em operação" branch, and `planejado` before the broad active
  /// branch. Statuses are `planned`, `preparing`, `ready`, `inOperation`,
  /// `returning`, `review`, `finalized`, `cancelled`.
  static List<AssistantReadFilter> _operationalLotStatusFilters(String folded) {
    if (folded.contains('cancelad')) {
      return const [
        AssistantReadFilter(field: 'status', operator: 'eq', value: 'cancelled'),
      ];
    }
    if (folded.contains('finaliz') || folded.contains('encerrad')) {
      return const [
        AssistantReadFilter(field: 'status', operator: 'eq', value: 'finalized'),
      ];
    }
    if (folded.contains('conferencia') || folded.contains('revisao')) {
      return const [
        AssistantReadFilter(field: 'status', operator: 'eq', value: 'review'),
      ];
    }
    if (folded.contains('retorno')) {
      return const [
        AssistantReadFilter(field: 'status', operator: 'eq', value: 'returning'),
      ];
    }
    if (folded.contains('em operacao')) {
      return const [
        AssistantReadFilter(
          field: 'status',
          operator: 'eq',
          value: 'inOperation',
        ),
      ];
    }
    if (folded.contains('pronto')) {
      return const [
        AssistantReadFilter(field: 'status', operator: 'eq', value: 'ready'),
      ];
    }
    if (folded.contains('preparac') || folded.contains('preparand')) {
      return const [
        AssistantReadFilter(field: 'status', operator: 'eq', value: 'preparing'),
      ];
    }
    if (folded.contains('planejad')) {
      return const [
        AssistantReadFilter(field: 'status', operator: 'eq', value: 'planned'),
      ];
    }
    // "inativo" contains "ativo": the plural/singular terminal wording must be
    // matched before the generic active branch, otherwise "lotes inativos"
    // answered with the *active* lots — the opposite of what was asked.
    if (folded.contains('inativ')) {
      return _operationalLotInactiveFilters;
    }
    if (folded.contains('ativ')) {
      return const [
        AssistantReadFilter(
          field: 'status',
          operator: 'in',
          value: 'planned,preparing,ready,inOperation,returning,review',
        ),
      ];
    }
    return const [];
  }

  /// Complement of the operational-lot active set, taken from the ERP's own
  /// `OperationalLotStatus` definition: terminal statuses are exactly the ones
  /// `isLocked` reports. Used for "lotes inativos" — a lot has no `inactive`
  /// status, so "não ativo" can only mean finalized or cancelled.
  static const List<AssistantReadFilter> _operationalLotInactiveFilters = [
    AssistantReadFilter(
      field: 'status',
      operator: 'in',
      value: 'finalized,cancelled',
    ),
  ];

  /// CP-5 — vehicle read step. Read-only: the step can only carry filters, and
  /// no vehicle write step exists anywhere in this planner.
  static PlayQueryPlanStep _vehicleStep({
    List<AssistantReadFilter> statusFilters = const [],
  }) {
    return PlayQueryPlanStep(
      module: PlayModule.vehicle,
      priority: 5,
      filters: statusFilters,
      sorting: const [AssistantReadSort(field: 'plate', ascending: true)],
      pagination: const AssistantReadPagination(),
      reason: 'Consulta de veículos da frota${_filterReason(statusFilters)}.',
    );
  }

  /// CP-5 — maps natural status wording to the vehicle `status` filter.
  ///
  /// Order matters: `inativo` contains `ativo`, so `inativ` is matched before
  /// the generic available branch. Plural forms are matched explicitly because
  /// `disponiveis` does **not** contain `disponivel` — without the plural the
  /// question "quais veículos estão disponíveis?" produced no filter at all and
  /// answered with the whole fleet, maintenance included. Statuses are
  /// `available`, `maintenance`, `unavailable`, `inactive`.
  static List<AssistantReadFilter> _vehicleStatusFilters(String folded) {
    if (folded.contains('manutencao')) {
      return const [
        AssistantReadFilter(
          field: 'status',
          operator: 'eq',
          value: 'maintenance',
        ),
      ];
    }
    if (folded.contains('indisponivel') || folded.contains('indisponiveis')) {
      return const [
        AssistantReadFilter(
          field: 'status',
          operator: 'eq',
          value: 'unavailable',
        ),
      ];
    }
    if (folded.contains('inativ')) {
      return const [
        AssistantReadFilter(field: 'status', operator: 'eq', value: 'inactive'),
      ];
    }
    if (folded.contains('disponivel') ||
        folded.contains('disponiveis') ||
        folded.contains('livre')) {
      return const [
        AssistantReadFilter(field: 'status', operator: 'eq', value: 'available'),
      ];
    }
    if (folded.contains('ativ')) {
      return const [
        AssistantReadFilter(field: 'status', operator: 'eq', value: 'available'),
      ];
    }
    return const [];
  }

  static PlayQueryPlan _unsupported({
    required PlayQueryPlannerInput input,
    required DateTime? windowFrom,
    required DateTime? windowTo,
    required String? dateLabel,
    String reason = '',
    List<String>? candidateModules,
    List<String>? disabledCapabilities,
  }) {
    return PlayQueryPlan(
      id: _planId('unsupported'),
      kind: PlayQueryPlannerKind.unsupported,
      intentTypeName: input.intentTypeName,
      dateFrom: windowFrom,
      dateTo: windowTo,
      dateLabel: dateLabel,
      candidateModules: candidateModules ?? const [],
      disabledCapabilities: disabledCapabilities ?? const [],
      reason: reason,
    );
  }

  /// Deterministic plan id derived from content — never a timestamp.
  static String _planId(String slug) => 'play-qp-$slug';

  static bool _hasAny(String text, List<String> needles) {
    for (final needle in needles) {
      if (text.contains(needle)) return true;
    }
    return false;
  }

  static String? _stringField(Object? value) {
    if (value == null) return null;
    final s = value.toString().trim();
    return s.isEmpty ? null : s;
  }

  static DateTime? _dayFromField(PlayQueryPlannerInput input, String key) {
    final raw = _stringField(input.fields[key]);
    if (raw == null) return null;
    final parsed = DateTime.tryParse(raw);
    if (parsed == null) return null;
    return DateTime(parsed.year, parsed.month, parsed.day);
  }

  /// FEATURE-025 — full ISO datetime field (time-of-day preserved).
  static DateTime? _dateTimeField(PlayQueryPlannerInput input, String key) {
    final raw = _stringField(input.fields[key]);
    if (raw == null) return null;
    return DateTime.tryParse(raw);
  }

  static String _windowReason(DateTime? from, DateTime? to, String? label) {
    if (from == null && to == null) return '';
    if (label != null && label.isNotEmpty) return ' no período "$label"';
    final parts = <String>[
      if (from != null) _iso(from),
      if (to != null && !_sameDay(from, to)) _iso(to),
    ];
    return ' no período ${parts.join(' a ')}';
  }

  static bool _sameDay(DateTime? a, DateTime? b) {
    if (a == null || b == null) return false;
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  static String _iso(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }
}
