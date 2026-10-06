import 'package:eventpro/features/agenda/assistant/local_agenda_tools.dart';
import 'package:eventpro/features/agenda/models/agenda_block.dart';
import 'package:eventpro/features/agenda/utils/agenda_query_service.dart';
import 'package:eventpro/features/assistant/domain/agent_core/agent_core.dart';
import 'package:eventpro/features/assistant/services/agent_core/agenda_agent_tools.dart';
import 'package:eventpro/features/assistant/services/agent_core/agent_core_play_bridge.dart';
import 'package:eventpro/features/assistant/services/agent_core/agent_core_routing_policy.dart';
import 'package:eventpro/features/assistant/services/agent_core/agent_mission_planner.dart';
import 'package:eventpro/features/assistant/services/agent_core/agent_tool_router.dart';
import 'package:eventpro/features/assistant/services/agent_core/deterministic_agent_reasoner.dart';
import 'package:eventpro/features/assistant/services/agent_core/erp_module_agent_tools.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:eventpro/features/contracts/models/contract.dart';
import 'package:eventpro/features/contracts/models/contract_status.dart';
import 'package:eventpro/features/equipment/models/equipment.dart';
import 'package:eventpro/features/equipment/models/equipment_status.dart';
import 'package:eventpro/features/equipment/models/quote_equipment.dart';
import 'package:eventpro/features/equipment/utils/equipment_availability_service.dart';
import 'package:eventpro/features/logistics/models/quote_vehicle.dart';
import 'package:eventpro/features/logistics/models/vehicle.dart';
import 'package:eventpro/features/logistics/models/vehicle_status.dart';
import 'package:eventpro/features/operations/models/operational_lot.dart';
import 'package:eventpro/features/operations/models/operational_lot_status.dart';
import 'package:eventpro/features/quotes/models/quote.dart';
import 'package:eventpro/features/quotes/models/quote_client_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_client_type.dart';
import 'package:eventpro/features/quotes/models/quote_event_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_status.dart';
import 'package:eventpro/features/quotes/models/quote_status_history_entry.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../agenda/fakes/fake_agenda_block_repository.dart';
import '../../contracts/fakes/fake_contract_repository.dart';
import '../../equipment/fakes/fake_equipment_repository.dart';
import '../../equipment/fakes/fake_quote_equipment_repository.dart';
import '../../logistics/fakes/fake_quote_vehicle_repository.dart';
import '../../logistics/fakes/fake_vehicle_repository.dart';
import '../../operations/fakes/fake_operational_lot_repository.dart';
import '../../quotes/fakes/fake_quote_repository.dart';

/// Clock fixed on Monday 2026-10-05, so "sábado" resolves to 2026-10-10 — the
/// real acceptance date, used only as test **data**, never as logic.
final _clock = DateTime(2026, 10, 5, 12);
final _saturday = DateTime(2026, 10, 10, 18);
final _saturdayEnd = DateTime(2026, 10, 10, 23);

AgendaBlock _event(String title, {DateTime? start, DateTime? end}) => AgendaBlock(
  id: 'agenda-$title',
  title: title,
  start: start ?? _saturday,
  end: end ?? _saturdayEnd,
  createdAt: _saturday,
  updatedAt: _saturday,
);

Quote _quote({
  String id = 'q1',
  String number = 'ORC-2026-0001',
  String client = 'João',
  String event = 'Casamento João',
  DateTime? date,
  QuoteStatus status = QuoteStatus.draft,
}) => Quote(
  id: id,
  number: number,
  status: status,
  clientSnapshot: QuoteClientSnapshot(
    sourceClientId: 'client-1',
    type: QuoteClientType.individual,
    displayName: client,
  ),
  eventSnapshot: QuoteEventSnapshot(name: event, date: date ?? _saturday),
  items: const [],
  subtotalCents: 0,
  discountCents: 0,
  freightCents: 0,
  totalCents: 250000,
  statusHistory: [
    QuoteStatusHistoryEntry(
      previousStatus: null,
      newStatus: status,
      changedAt: _clock,
    ),
  ],
  createdAt: _clock,
  updatedAt: _clock,
);

Equipment _equipment(String id, String name, int total) => Equipment(
  id: id,
  name: name,
  categoryId: 'cat',
  totalQuantity: total,
  status: EquipmentStatus.available,
  createdAt: _clock,
  updatedAt: _clock,
);

QuoteEquipment _line(String id, String quoteId, String equipmentId, int qty) =>
    QuoteEquipment(
      id: id,
      quoteId: quoteId,
      equipmentId: equipmentId,
      quantity: qty,
      createdAt: _clock,
      updatedAt: _clock,
    );

Contract _contract(String quoteId, {ContractStatus status = ContractStatus.signed}) =>
    Contract(
      id: 'ctr-$quoteId',
      quoteId: quoteId,
      contractNumber: 'CTR-2026-0001',
      status: status,
      createdAt: _clock,
      updatedAt: _clock,
      signedAt: status == ContractStatus.signed ? _clock : null,
    );

OperationalLot _lot({
  String id = 'lot1',
  String quoteId = 'q1',
  String number = 'LOT-2026-0001',
  OperationalLotStatus status = OperationalLotStatus.planned,
  String event = 'Casamento João',
  DateTime? date,
}) => OperationalLot(
  id: id,
  quoteId: quoteId,
  number: number,
  status: status,
  eventName: event,
  clientName: 'João',
  eventDate: date ?? _saturday,
  createdAt: _clock,
  updatedAt: _clock,
);

Vehicle _vehicle(
  String id,
  String plate, {
  String description = 'Caminhão',
  VehicleStatus status = VehicleStatus.available,
}) => Vehicle(
  id: id,
  plate: plate,
  vehicleTypeId: 'truck',
  payloadCapacityKg: 1500,
  volumeCapacityM3: 20,
  status: status,
  description: description,
  createdAt: _clock,
  updatedAt: _clock,
);

QuoteVehicle _quoteVehicle(String id, String quoteId, String vehicleId) =>
    QuoteVehicle(
      id: id,
      quoteId: quoteId,
      vehicleId: vehicleId,
      freightCostCents: 0,
      createdAt: _clock,
      updatedAt: _clock,
    );

/// FASE 4A — the full chain for an **operational mission**:
///
///   DeterministicAgentReasoner (fallback brain; DeepSeek in production)
///     → AgentCoreEngine (generic loop + mission lifecycle)
///     → Agenda + Orçamentos + Estoque + Contratos tools (real handlers)
///     → real repositories (only persistence is faked)
class _Harness {
  _Harness({
    List<AgendaBlock> agenda = const [],
    List<Quote> quotes = const [],
    List<QuoteEquipment> lines = const [],
    List<Equipment> equipment = const [],
    List<Contract> contracts = const [],
    List<OperationalLot> lots = const [],
    List<QuoteVehicle> quoteVehicles = const [],
    List<Vehicle> vehicles = const [],
    Set<String> omitHandlers = const {},
    int maxSteps = 12,
    AgentReasoner? reasoner,
  }) {
    final agendaRepo = FakeAgendaBlockRepository(initialBlocks: agenda);
    final quoteRepo = FakeQuoteRepository(initialQuotes: quotes);
    final linesRepo = FakeQuoteEquipmentRepository(initialItems: lines);
    final equipmentRepo = FakeEquipmentRepository(initialEquipment: equipment);
    final contractRepo = FakeContractRepository(initialContracts: contracts);
    final lotRepo = FakeOperationalLotRepository(initialLots: lots);
    final quoteVehicleRepo = FakeQuoteVehicleRepository(
      initialItems: quoteVehicles,
    );
    final vehicleRepo = FakeVehicleRepository(initialVehicles: vehicles);

    final agendaTools = LocalAgendaTools(AgendaQueryService(agendaRepo, quoteRepo));
    final availability = EquipmentAvailabilityService(
      equipmentRepository: equipmentRepo,
      quoteEquipmentRepository: linesRepo,
      quoteRepository: quoteRepo,
    );

    const registry = AgentToolRegistry();
    final capabilities = AssistantCapabilities.localPlayUi().copyWith(
      canPlayModelContext: true,
    );

    final handlers = <AgentToolHandler>[
      QueryAgendaAgentTool(agendaTools, clock: () => _clock),
      CheckAvailabilityAgentTool(agendaTools, clock: () => _clock),
      FindQuoteAgentTool(quoteRepo),
      ListQuoteEquipmentAgentTool(quoteRepo, linesRepo, equipmentRepo),
      CheckEquipmentAvailabilityAgentTool(availability, equipmentRepo),
      ContractForQuoteAgentTool(quoteRepo, contractRepo),
      ListEventLotsAgentTool(quoteRepo, lotRepo),
      ListEventVehiclesAgentTool(quoteRepo, quoteVehicleRepo, vehicleRepo),
    ].where((handler) => !omitHandlers.contains(handler.name)).toList();

    engine = AgentCoreEngine(
      reasoner: reasoner ?? DeterministicAgentReasoner(clock: () => _clock),
      executor: AgentToolRouter(handlers),
      tools: registry.enabled(capabilities: capabilities),
      policy: AgentPolicy(maxSteps: maxSteps),
    );
    bridge = AgentCorePlayBridge(
      engine: engine,
      scope: AgentCoreReplyScope.allTurns,
    );
  }

  late final AgentCoreEngine engine;
  late final AgentCorePlayBridge bridge;

  List<String> get factTypes => [
    for (final fact in bridge.session.mission?.facts ?? const []) fact.type,
  ];
}

void main() {
  group('FASE 4A — missão simples (multi-tool, fact-driven)', () {
    test('uma frase natural abre uma missão e encadeia mais de uma ferramenta '
        'sem que o usuário diga quais usar', () async {
      final h = _Harness(
        agenda: [_event('Casamento João')],
        quotes: [_quote()],
        lines: [_line('l1', 'q1', 'eq1', 2)],
        equipment: [_equipment('eq1', 'Caixa de Som', 4)],
        contracts: [_contract('q1')],
      );

      final result = await h.bridge.run(
        'Verifica o evento do João sábado e me fala se está tudo certo.',
      );

      expect(result.calledTools.length, greaterThan(1));
      expect(result.calledTools, contains('find_quote'));
      expect(result.stopReason, AgentStopReason.completed);
      expect(result.replyText, contains('Casamento João'));
      // Conclusão estruturada, derivada de fatos reais.
      expect(result.mission, isNotNull);
      expect(h.factTypes, containsAll(['event_selected', 'quote']));
      // Missão é READ-ONLY.
      expect(result.executes, isFalse);
      expect(result.altersErp, isFalse);
    });
  });

  group('FASE 4A — missão multimódulo (Agenda+Cliente+Orçamento+Contrato+Estoque)',
      () {
    test('investiga todos os módulos disponíveis e consolida fatos', () async {
      final h = _Harness(
        agenda: [_event('Casamento João')],
        quotes: [_quote()],
        lines: [_line('l1', 'q1', 'eq1', 2), _line('l2', 'q1', 'eq2', 1)],
        equipment: [
          _equipment('eq1', 'Caixa de Som', 4),
          _equipment('eq2', 'Microfone', 4),
        ],
        contracts: [_contract('q1')],
      );

      final result = await h.bridge.run(
        'DJ, verifica o casamento do João sábado, dia 10/10/2026, '
        'e me diz se está tudo certo.',
      );

      expect(
        result.calledTools,
        containsAllInOrder([
          'query_agenda',
          'find_quote',
          'check_event_contract',
          'list_quote_equipment',
          'check_equipment_availability',
        ]),
      );
      expect(h.factTypes, containsAll([
        'event_selected',
        'quote',
        'contract',
        'equipment_demand',
        'equipment_availability',
      ]));
      expect(result.executes, isFalse);
      expect(result.altersErp, isFalse);
    });
  });

  group('FASE 4A — cobertura parcial (ferramenta ausente)', () {
    test('sem ferramenta de contrato, não declara que "está tudo certo"',
        () async {
      final h = _Harness(
        agenda: [_event('Casamento João')],
        quotes: [_quote()],
        lines: [_line('l1', 'q1', 'eq1', 1)],
        equipment: [_equipment('eq1', 'Caixa de Som', 4)],
        omitHandlers: {'check_event_contract'},
      );

      final result = await h.bridge.run(
        'Verifica o casamento do João sábado, dia 10/10/2026, se está tudo certo.',
      );

      expect(result.stopReason, AgentStopReason.completed);
      // Não pode afirmar sucesso total: contrato não pôde ser verificado.
      expect(result.mission, isNotNull);
      expect(
        result.mission!.coverage,
        isNot(AgentMissionCoverage.full),
      );
      expect(
        result.mission!.issuesOf(AgentMissionIssueKind.unverified),
        isNotEmpty,
      );
      expect(result.replyText.toLowerCase(), contains('não pude verificar'));
    });
  });

  group('FASE 4A — ferramenta com erro', () {
    test('falha de ferramenta vira pendência não verificada, nunca sucesso',
        () async {
      final h = _Harness(
        agenda: [_event('Casamento João')],
        quotes: [_quote()],
        lines: [_line('l1', 'q1', 'eq1', 1)],
        equipment: [_equipment('eq1', 'Caixa de Som', 4)],
        omitHandlers: {'check_equipment_availability'},
      );

      final result = await h.bridge.run(
        'Verifica o casamento do João sábado, 10/10/2026, se está tudo certo.',
      );

      expect(result.stopReason, AgentStopReason.completed);
      expect(result.mission!.status, isNot(AgentMissionStatus.completed));
      expect(
        result.replyText.toLowerCase(),
        anyOf(contains('não pude verificar'), contains('não pôde ser concluída')),
      );
      expect(result.executes, isFalse);
    });
  });

  group('FASE 4A — evento inexistente', () {
    test('informa que não encontrou o evento, sem inventar fatos', () async {
      final h = _Harness();

      final result = await h.bridge.run(
        'Verifica o casamento do João sábado, dia 10/10/2026, se está tudo certo.',
      );

      expect(result.stopReason, AgentStopReason.completed);
      expect(
        result.replyText.toLowerCase(),
        anyOf(contains('não encontrei'), contains('não consegui confirmar')),
      );
      // Nunca afirma "tudo certo" e nunca trouxe fatos de outros módulos.
      expect(result.replyText.toLowerCase(), isNot(contains('está tudo certo')));
      expect(h.factTypes, isNot(contains('quote')));
      expect(result.executes, isFalse);
    });
  });

  group('FASE 4A — eventos ambíguos', () {
    test('dois eventos possíveis → pergunta, sem escolher arbitrariamente',
        () async {
      final h = _Harness(
        agenda: [
          _event('Casamento João'),
          _event(
            'Casamento Maria',
            start: DateTime(2026, 10, 10, 20),
            end: DateTime(2026, 10, 11, 2),
          ),
        ],
        quotes: [_quote()],
      );

      final result = await h.bridge.run(
        'Verifica o casamento de sábado, dia 10/10/2026, se está tudo certo.',
      );

      expect(result.stopReason, AgentStopReason.needsInput);
      expect(result.replyText, contains('Casamento João'));
      expect(result.replyText, contains('Casamento Maria'));
      // Nenhum orçamento foi consultado: a missão espera a decisão do usuário.
      expect(result.calledTools, isNot(contains('find_quote')));
    });
  });

  group('FASE 4A — multi-turn (continua a MESMA missão)', () {
    test('a resposta do usuário resolve a ambiguidade e a missão prossegue',
        () async {
      final h = _Harness(
        agenda: [
          _event('Casamento João'),
          _event(
            'Casamento Maria',
            start: DateTime(2026, 10, 10, 20),
            end: DateTime(2026, 10, 11, 2),
          ),
        ],
        quotes: [_quote()],
        lines: [_line('l1', 'q1', 'eq1', 2)],
        equipment: [_equipment('eq1', 'Caixa de Som', 4)],
        contracts: [_contract('q1')],
      );

      final first = await h.bridge.run(
        'Verifica o casamento de sábado, dia 10/10/2026, se está tudo certo.',
      );
      expect(first.stopReason, AgentStopReason.needsInput);

      final missionId = h.bridge.session.mission!.id;

      final second = await h.bridge.run('O do João.');

      // Continua a MESMA missão — não começou outra do zero.
      expect(h.bridge.session.mission!.id, missionId);
      expect(second.calledTools, contains('find_quote'));
      expect(
        h.bridge.session.mission!.factOf('event_selected')?.attributes['title'],
        'Casamento João',
      );
      expect(second.executes, isFalse);
    });
  });

  group('FASE 4A — limite de passos', () {
    test('respeita maxSteps e encerra com conclusão parcial, sem escrita',
        () async {
      final h = _Harness(
        agenda: [_event('Casamento João')],
        quotes: [_quote()],
        lines: [_line('l1', 'q1', 'eq1', 2)],
        equipment: [_equipment('eq1', 'Caixa de Som', 4)],
        contracts: [_contract('q1')],
        maxSteps: 3,
      );

      final result = await h.bridge.run(
        'Verifica o casamento do João sábado, 10/10/2026, se está tudo certo.',
      );

      expect(result.stopReason, AgentStopReason.stepLimit);
      expect(result.calledTools.length, lessThanOrEqualTo(3));
      expect(result.executes, isFalse);
      expect(result.altersErp, isFalse);
    });
  });

  group('FASE 4A — READ simples não é sequestrado por missão', () {
    test('"Como está minha agenda amanhã?" continua um read rápido', () async {
      final h = _Harness(agenda: [_event('Casamento João')]);

      final result = await h.bridge.run('Como está minha agenda amanhã?');

      expect(result.calledTools, ['query_agenda']);
      expect(result.mission, isNull);
      expect(h.bridge.session.mission, isNull);
    });

    test('uma consulta de cliente não é uma missão', () async {
      final h = _Harness();

      final result = await h.bridge.run(
        'Verifica se o cliente João está cadastrado.',
      );

      expect(h.bridge.session.mission, isNull);
      expect(result.calledTools, isNot(contains('find_quote')));
    });
  });

  group('FASE 4A — detecção estrutural do objetivo (sem hardcode de frase)', () {
    final planner = AgentMissionPlanner();

    test('abre missão para eventos diferentes com a mesma estrutura', () {
      expect(
        planner.parseGoal('Verifica o casamento do João sábado'),
        isNotNull,
      );
      expect(
        planner.parseGoal('Verifica a formatura da Ana sábado'),
        isNotNull,
      );
      expect(
        planner.parseGoal('Como está tudo para o show do Rancho?'),
        isNotNull,
      );
      // Um nome sem evento não basta.
      expect(planner.parseGoal('Verifica a Ana'), isNull);
    });

    test('missões focadas da FASE 2 continuam com o fluxo próprio', () {
      expect(
        planner.parseGoal('Verifica os equipamentos do casamento do João'),
        isNull,
      );
      expect(
        planner.parseGoal('Confere o contrato do casamento do João'),
        isNull,
      );
    });

    test('comandos de escrita e reads simples nunca viram missão', () {
      expect(planner.parseGoal('Marca uma reunião amanhã às 14h'), isNull);
      expect(planner.parseGoal('Cadastra o cliente João'), isNull);
      expect(planner.parseGoal('Atualiza o equipamento Caixa de Som'), isNull);
      expect(planner.parseGoal('Como está minha agenda amanhã?'), isNull);
    });

    test('não existe classificador de frase: "está tudo certo" sozinho não '
        'abre missão; o que abre é a estrutura (âncora + sinal)', () {
      // A frase da completude, sem âncora de entidade, NÃO é missão…
      expect(planner.parseGoal('Está tudo certo?'), isNull);
      expect(planner.parseGoal('Tudo ok por aqui?'), isNull);
      expect(planner.parseGoal('Algum problema?'), isNull);
      // …e a mesma estrutura funciona com marcador interrogativo, sem verbos de
      // verificação e sem nenhuma palavra de completude.
      expect(
        planner.parseGoal('Como está o show do Rancho?'),
        isNotNull,
      );
      expect(
        planner.parseGoal('Qual a situação da formatura da Ana sábado?'),
        isNotNull,
      );
    });
  });

  group('FASE 4A — TESTE DE ACEITAÇÃO: casamento 10/10/2026', () {
    test(
      '"DJ, pega o casamento de sábado, dia 10/10/2026, e verifica se está '
      'tudo certo." identifica o evento, investiga os módulos e conclui',
      () async {
        final h = _Harness(
          agenda: [_event('Casamento João')],
          quotes: [_quote(status: QuoteStatus.sent)],
          lines: [_line('l1', 'q1', 'eq1', 2), _line('l2', 'q1', 'eq2', 1)],
          equipment: [
            _equipment('eq1', 'Caixa de Som', 4),
            // 1 microfone reservado em outro evento → sem saldo para este.
            _equipment('eq2', 'Microfone', 1),
          ],
          contracts: [_contract('q1')],
          lots: [_lot()],
          quoteVehicles: [_quoteVehicle('qv1', 'q1', 'v1')],
          vehicles: [
            _vehicle('v1', 'ABC-1234', description: 'Van de apoio'),
          ],
        );

        final result = await h.bridge.run(
          'DJ, pega o casamento de sábado, dia 10/10/2026, '
          'e verifica se está tudo certo.',
        );

        // 1. Evento correto identificado.
        final event = h.bridge.session.mission?.factOf('event_selected');
        expect(event, isNotNull);
        expect(event!.attributes['title'], 'Casamento João');
        expect(event.attributes['startIso'], contains('2026-10-10'));

        // 2. Dados relacionados investigados (agenda, orçamento, contrato,
        //    equipamentos) — a ordem não é requisito.
        expect(result.calledTools, contains('query_agenda'));
        expect(result.calledTools, contains('find_quote'));
        expect(result.calledTools, contains('check_event_contract'));
        expect(result.calledTools, contains('list_quote_equipment'));
        expect(result.calledTools, contains('check_equipment_availability'));
        // FASE 4B — operações e logística agora verificáveis.
        expect(result.calledTools, contains('list_event_lots'));
        expect(result.calledTools, contains('list_event_vehicles'));

        // 3. Fatos consolidados e conclusão baseada nos resultados.
        expect(result.mission, isNotNull);
        expect(h.factTypes, containsAll([
          'event_selected',
          'quote',
          'contract',
          'equipment_demand',
          'equipment_availability',
          'event_lots',
          'event_vehicles',
        ]));
        expect(result.replyText, contains('Casamento João'));
        expect(result.replyText, contains('João'));

        // 4. Pendência real encontrada (microfone sem saldo) — não inventa.
        expect(
          result.mission!.issuesOf(AgentMissionIssueKind.problem),
          isNotEmpty,
        );

        // 5. Nenhuma alteração no ERP.
        expect(result.executes, isFalse);
        expect(result.altersErp, isFalse);
        expect(result.steps.every((s) => s.results.every((r) => !r.mutatesErp)),
            isTrue);

        // Continuidade da missão -------------------------------------------
        final pendingResult = await h.bridge.run('E o que está faltando?');
        expect(pendingResult.calledTools, isEmpty); // responde dos fatos
        expect(pendingResult.replyText.toLowerCase(),
            anyOf(contains('falta'), contains('pendente')));

        final resolveResult = await h.bridge.run('E o que precisa ser resolvido?');
        expect(resolveResult.calledTools, isEmpty);
        expect(resolveResult.replyText.toLowerCase(), contains('resolvido'));
        expect(resolveResult.executes, isFalse);
      },
    );
  });

  group('FASE 4A — generalização (não é específico de casamento)', () {
    test('funciona igual para outro tipo de evento e outro cliente', () async {
      final h = _Harness(
        agenda: [_event('Formatura Ana')],
        quotes: [
          _quote(
            number: 'ORC-2026-0007',
            client: 'Ana',
            event: 'Formatura Ana',
            status: QuoteStatus.sent,
          ),
        ],
        lines: [_line('l7', 'q1', 'eq9', 1)],
        equipment: [_equipment('eq9', 'Projetor', 3)],
        contracts: [_contract('q1')],
      );

      final result = await h.bridge.run(
        'Verifica a formatura da Ana sábado, dia 10/10/2026, '
        'e me diz se está tudo certo.',
      );

      expect(
        h.bridge.session.mission?.factOf('event_selected')?.attributes['title'],
        'Formatura Ana',
      );
      expect(result.calledTools, contains('find_quote'));
      expect(result.replyText, contains('Formatura Ana'));
      expect(result.executes, isFalse);
    });
  });

  group('FASE 4A — a missão assume a resposta (routing estrutural)', () {
    test('turno de missão assume a resposta mesmo com uma única ferramenta '
        'distinta (evento não encontrado)', () async {
      final h = _Harness(); // sem dados: investiga e não encontra

      final result = await h.bridge.run(
        'Verifica o casamento do João sábado, dia 10/10/2026, se está tudo certo.',
      );

      expect(result.mission, isNotNull);
      // Só o query_agenda rodou, ainda assim o turno é uma missão: o desempate
      // é a existência da missão, não a contagem de nomes de ferramenta.
      expect(result.calledTools.toSet(), {'query_agenda'});
      expect(const AgentCoreRoutingPolicy().ownsReply(result), isTrue);
    });

    test('um turno de continuidade ("E o que está faltando?") é da missão e '
        'assume a resposta', () async {
      final h = _Harness(
        agenda: [_event('Casamento João')],
        quotes: [_quote(status: QuoteStatus.sent)],
        lines: [_line('l1', 'q1', 'eq1', 2)],
        equipment: [_equipment('eq1', 'Caixa de Som', 4)],
        contracts: [_contract('q1')],
      );

      await h.bridge.run(
        'Verifica o casamento do João sábado, dia 10/10/2026, se está tudo certo.',
      );

      final pending = await h.bridge.run('E o que está faltando?');

      expect(pending.calledTools, isEmpty); // respondido dos fatos
      expect(pending.mission, isNotNull); // continua pertencendo à missão
      expect(
        const AgentCoreRoutingPolicy().ownsReply(pending),
        isTrue,
      );
    });

    test('missão concluída não absorve uma investigação nova (novo missionId)',
        () async {
      final reasoner = _ScriptedReasoner(script: const [], finalText: 'ok');
      final h = _Harness(
        agenda: [_event('Casamento João')],
        quotes: [_quote()],
        reasoner: reasoner,
        maxSteps: 4,
      );

      reasoner.arm(const [
        AgentToolCall(
          id: 'a1',
          name: 'query_agenda',
          arguments: {'dateFrom': '2026-10-10', 'dateTo': '2026-10-10'},
        ),
        AgentToolCall(
          id: 'a2',
          name: 'find_quote',
          arguments: {'eventContains': 'Casamento João'},
        ),
      ]);
      await h.bridge.run('Investiga o dia 10/10/2026.');
      final firstId = h.bridge.session.mission?.id;
      expect(firstId, isNotNull);
      expect(
        h.bridge.session.mission!.status,
        isNot(AgentMissionStatus.investigating),
      );

      // Turno novo, sem relação com a missão anterior.
      reasoner.arm(const [
        AgentToolCall(
          id: 'b1',
          name: 'query_agenda',
          arguments: {'titleContains': 'Casamento'},
        ),
        AgentToolCall(
          id: 'b2',
          name: 'find_quote',
          arguments: {'eventContains': 'Casamento João'},
        ),
      ]);
      await h.bridge.run('Investiga de novo o casamento.');

      expect(h.bridge.session.mission?.id, isNot(firstId));
      // A missão nova não herdou a conclusão da anterior.
      expect(
        h.bridge.session.mission!.factsOf('event_selected'),
        isEmpty,
      );
    });

    test('falha total da missão vira status failed, nunca completed', () {
      final mission =
          AgentMission(
              id: 'm1',
              goal: 'Verifica o casamento do João sábado',
            )
            ..reference = 'João'
            ..addError('query_agenda indisponível')
            ..probes.add('agenda:scan');

      final result = const MissionConclusionBuilder().build(mission);

      expect(result.status, AgentMissionStatus.failed);
      expect(result.coverage, AgentMissionCoverage.none);
      expect(result.verifiedPoints, isEmpty);
      // O "não encontrei" é pendência registrada (evidência), não erro.
      expect(mission.unresolvedItems, isNotEmpty);
    });
  });

  group('FASE 4A — cérebro remoto (DeepSeek-like) também gera missão', () {
    test('um reasoner que encadeia reads abre a missão estruturalmente e o '
        'estado dela é enviado ao modelo', () async {
      final reasoner = _ScriptedReasoner(
        script: const [
          AgentToolCall(
            id: 'c1',
            name: 'query_agenda',
            arguments: {'dateFrom': '2026-10-10', 'dateTo': '2026-10-10'},
          ),
          AgentToolCall(
            id: 'c2',
            name: 'find_quote',
            arguments: {
              'eventContains': 'Casamento João',
              'dateFrom': '2026-10-10',
              'dateTo': '2026-10-10',
            },
          ),
        ],
        finalText: 'Conclusão do modelo a partir dos fatos consolidados.',
      );

      final h = _Harness(
        agenda: [_event('Casamento João')],
        quotes: [_quote()],
        reasoner: reasoner,
      );

      final result = await h.bridge.run('Investiga o evento de 10/10/2026.');

      // O engine reconheceu a investigação (2+ reads) sem o reasoner declarar.
      expect(h.bridge.session.mission, isNotNull);
      expect(result.mission, isNotNull);
      expect(h.factTypes, containsAll(['event', 'quote']));
      expect(result.replyText, 'Conclusão do modelo a partir dos fatos consolidados.');

      // O estado da missão chega ao modelo: ausente na 1ª chamada (missão ainda
      // não existia) e presente depois que a investigação começou.
      expect(reasoner.systemPrompts.first, isNot(contains('Missão atual')));
      expect(reasoner.systemPrompts.last, contains('Missão atual'));
      expect(reasoner.systemPrompts.last, contains('Casamento João'));
      // E a missão vai no request como dado estruturado.
      expect(reasoner.requests.last.mission, isNotNull);
      expect(result.executes, isFalse);
    });
  });

  group('FASE 4B — cobertura operacional/logística (evento → lote → veículos)',
      () {
    test('liga o evento ao lote operacional e aos veículos planejados e os '
        'reporta na conclusão', () async {
      final h = _Harness(
        agenda: [_event('Casamento João')],
        quotes: [_quote(status: QuoteStatus.sent)],
        lines: [_line('l1', 'q1', 'eq1', 2)],
        equipment: [_equipment('eq1', 'Caixa de Som', 5)],
        contracts: [_contract('q1')],
        lots: [_lot(number: 'LOT-2026-0009')],
        quoteVehicles: [_quoteVehicle('qv1', 'q1', 'v1')],
        vehicles: [_vehicle('v1', 'ABC-1234', description: 'Van de apoio')],
      );

      final result = await h.bridge.run(
        'Verifica o casamento do João sábado, dia 10/10/2026, se está tudo certo.',
      );

      expect(result.calledTools, contains('list_event_lots'));
      expect(result.calledTools, contains('list_event_vehicles'));
      expect(h.factTypes, containsAll(['event_lots', 'event_vehicles']));
      expect(result.replyText, contains('LOT-2026-0009'));
      expect(result.replyText, contains('ABC-1234'));
      // Tudo verificado e sem pendência real: cobertura completa.
      expect(result.mission!.coverage, AgentMissionCoverage.full);
      expect(result.mission!.issuesOf(AgentMissionIssueKind.problem), isEmpty);
      expect(result.executes, isFalse);
      expect(result.altersErp, isFalse);
    });

    test('não declara mais a lacuna antiga de logística/operações', () async {
      final h = _Harness(
        agenda: [_event('Casamento João')],
        quotes: [_quote(status: QuoteStatus.sent)],
        lines: [_line('l1', 'q1', 'eq1', 2)],
        equipment: [_equipment('eq1', 'Caixa de Som', 5)],
        contracts: [_contract('q1')],
        lots: [_lot()],
        quoteVehicles: [_quoteVehicle('qv1', 'q1', 'v1')],
        vehicles: [_vehicle('v1', 'ABC-1234')],
      );

      final result = await h.bridge.run(
        'Verifica o casamento do João sábado, dia 10/10/2026, se está tudo certo.',
      );

      // A FASE 4A dizia "não há ferramenta que vincule o evento ao lote ou aos
      // veículos". Com as tools reais, essa frase não pode mais existir.
      final reply = result.replyText.toLowerCase();
      expect(reply, isNot(contains('não há ferramenta')));
      expect(reply, isNot(contains('logística e operações')));
    });

    test('sem lote e sem veículo → ausência é evidência, nunca erro', () async {
      final h = _Harness(
        agenda: [_event('Casamento João')],
        quotes: [_quote(status: QuoteStatus.sent)],
        lines: [_line('l1', 'q1', 'eq1', 2)],
        equipment: [_equipment('eq1', 'Caixa de Som', 5)],
        contracts: [_contract('q1')],
      );

      final result = await h.bridge.run(
        'Verifica o casamento do João sábado, dia 10/10/2026, se está tudo certo.',
      );

      expect(h.factTypes, containsAll(['lot_absence', 'vehicle_absence']));
      expect(
        result.mission!.issuesOf(AgentMissionIssueKind.missing),
        isNotEmpty,
      );
      expect(result.mission!.issuesOf(AgentMissionIssueKind.problem), isEmpty);
      expect(result.replyText.toLowerCase(), contains('não há lote operacional'));
      expect(result.executes, isFalse);
    });

    test('veículo previsto em manutenção vira problema real', () async {
      final h = _Harness(
        agenda: [_event('Casamento João')],
        quotes: [_quote(status: QuoteStatus.sent)],
        lines: [_line('l1', 'q1', 'eq1', 2)],
        equipment: [_equipment('eq1', 'Caixa de Som', 5)],
        contracts: [_contract('q1')],
        lots: [_lot()],
        quoteVehicles: [_quoteVehicle('qv1', 'q1', 'v1')],
        vehicles: [
          _vehicle('v1', 'ABC-1234', status: VehicleStatus.maintenance),
        ],
      );

      final result = await h.bridge.run(
        'Verifica o casamento do João sábado, dia 10/10/2026, se está tudo certo.',
      );

      final problems = result.mission!.issuesOf(AgentMissionIssueKind.problem);
      expect(problems, isNotEmpty);
      expect(problems.map((i) => i.message).join(' '), contains('ABC-1234'));
      expect(result.mission!.status, isNot(AgentMissionStatus.completed));
      expect(result.executes, isFalse);
    });

    test('ferramenta de lote ausente → fica não verificado, nunca "tudo certo"',
        () async {
      final h = _Harness(
        agenda: [_event('Casamento João')],
        quotes: [_quote(status: QuoteStatus.sent)],
        lines: [_line('l1', 'q1', 'eq1', 2)],
        equipment: [_equipment('eq1', 'Caixa de Som', 5)],
        contracts: [_contract('q1')],
        quoteVehicles: [_quoteVehicle('qv1', 'q1', 'v1')],
        vehicles: [_vehicle('v1', 'ABC-1234')],
        omitHandlers: {'list_event_lots'},
      );

      final result = await h.bridge.run(
        'Verifica o casamento do João sábado, dia 10/10/2026, se está tudo certo.',
      );

      expect(h.factTypes, isNot(contains('event_lots')));
      expect(
        result.mission!.issuesOf(AgentMissionIssueKind.unverified)
            .map((i) => i.message)
            .join(' '),
        contains('lote operacional'),
      );
      expect(result.mission!.coverage, isNot(AgentMissionCoverage.full));
      expect(result.replyText.toLowerCase(), contains('não pude verificar'));
    });
  });
}

/// Stands in for the production DeepSeek reasoner: decides each step from the
/// results already collected, and records the requests so the tests can assert
/// the mission state reached the model.
class _ScriptedReasoner implements AgentReasoner {
  _ScriptedReasoner({required this.script, required this.finalText});

  final List<AgentToolCall> script;
  final String finalText;
  final List<AgentReasonerRequest> requests = [];

  /// Extra calls armed between turns (see [arm]).
  final List<AgentToolCall> _armed = [];

  /// Arms the next tool calls, so a second turn can be scripted independently.
  void arm(List<AgentToolCall> calls) => _armed
    ..clear()
    ..addAll(calls);

  /// The system prompt as seen at each call (snapshotted, because the engine
  /// reuses and mutates the same message list across steps).
  final List<String> systemPrompts = [];
  int _index = 0;

  @override
  Future<AgentReasonerResponse> complete(AgentReasonerRequest request) async {
    requests.add(request);
    systemPrompts.add(request.messages.first.content);
    if (_armed.isNotEmpty) {
      return AgentReasonerResponse(toolCalls: [_armed.removeAt(0)]);
    }
    if (_index < script.length) {
      return AgentReasonerResponse(toolCalls: [script[_index++]]);
    }
    return AgentReasonerResponse(content: finalText);
  }
}
