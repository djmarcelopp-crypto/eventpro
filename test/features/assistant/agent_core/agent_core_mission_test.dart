import 'package:eventpro/features/agenda/assistant/local_agenda_tools.dart';
import 'package:eventpro/features/agenda/models/agenda_block.dart';
import 'package:eventpro/features/agenda/utils/agenda_query_service.dart';
import 'package:eventpro/features/assistant/domain/agent_core/agent_core.dart';
import 'package:eventpro/features/assistant/domain/play_module_query/play_module.dart';
import 'package:eventpro/features/assistant/domain/tool_registry/tool_registry.dart';
import 'package:eventpro/features/assistant/services/agent_core/agenda_agent_tools.dart';
import 'package:eventpro/features/assistant/services/agent_core/agent_core_play_bridge.dart';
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
import '../../quotes/fakes/fake_quote_repository.dart';

final _clock = DateTime(2026, 10, 5, 12);
final _saturday = DateTime(2026, 10, 10);

AgendaBlock _event(String title, DateTime start, DateTime end) => AgendaBlock(
  id: 'agenda-1',
  title: title,
  start: start,
  end: end,
  createdAt: start,
  updatedAt: start,
);

Quote _quote({
  String id = 'q1',
  String number = 'ORC-2026-0001',
  String client = 'João',
  String event = 'Casamento João',
  DateTime? date,
}) => Quote(
  id: id,
  number: number,
  status: QuoteStatus.draft,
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
      newStatus: QuoteStatus.draft,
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

Contract _contract(String quoteId) => Contract(
  id: 'ctr1',
  quoteId: quoteId,
  contractNumber: 'CTR-2026-0001',
  status: ContractStatus.signed,
  createdAt: _clock,
  updatedAt: _clock,
  signedAt: _clock,
);

/// FASE 2 — the full chain for a multi-module **mission**:
///
///   DeterministicAgentReasoner (fallback brain; in production DeepSeek decides)
///     → AgentCoreEngine (generic multi-step loop)
///     → Agenda + Orçamentos + Estoque + Contratos tools (real handlers)
///     → real repositories (only persistence is faked)
class _Harness {
  _Harness({
    required List<AgendaBlock> agenda,
    required List<Quote> quotes,
    List<QuoteEquipment> lines = const [],
    List<Equipment> equipment = const [],
    List<Contract> contracts = const [],
    AgentReasoner? reasoner,
  }) {
    final agendaRepo = FakeAgendaBlockRepository(initialBlocks: agenda);
    final quoteRepo = FakeQuoteRepository(initialQuotes: quotes);
    final linesRepo = FakeQuoteEquipmentRepository(initialItems: lines);
    final equipmentRepo = FakeEquipmentRepository(initialEquipment: equipment);
    final contractRepo = FakeContractRepository(initialContracts: contracts);

    final agendaTools = LocalAgendaTools(
      AgendaQueryService(agendaRepo, quoteRepo),
    );
    final availability = EquipmentAvailabilityService(
      equipmentRepository: equipmentRepo,
      quoteEquipmentRepository: linesRepo,
      quoteRepository: quoteRepo,
    );

    const registry = AgentToolRegistry();
    final capabilities = AssistantCapabilities.localPlayUi().copyWith(
      canPlayModelContext: true,
    );

    engine = AgentCoreEngine(
      reasoner: reasoner ?? DeterministicAgentReasoner(clock: () => _clock),
      executor: AgentToolRouter([
        QueryAgendaAgentTool(agendaTools, clock: () => _clock),
        CheckAvailabilityAgentTool(agendaTools, clock: () => _clock),
        FindQuoteAgentTool(quoteRepo),
        ListQuoteEquipmentAgentTool(quoteRepo, linesRepo, equipmentRepo),
        CheckEquipmentAvailabilityAgentTool(availability, equipmentRepo),
        ContractForQuoteAgentTool(quoteRepo, contractRepo),
      ]),
      tools: registry.enabled(capabilities: capabilities),
      policy: const AgentPolicy(maxSteps: 6),
    );
    bridge = AgentCorePlayBridge(
      engine: engine,
      scope: AgentCoreReplyScope.allTurns,
    );
  }

  late final AgentCoreEngine engine;
  late final AgentCorePlayBridge bridge;
}

/// Stands in for the production DeepSeek reasoner: it decides each step from
/// the **results already collected**, exactly as a model would. Because it is
/// the reasoner (not the engine) that picks the tools, this proves the loop is
/// generic: the brain drives the multi-tool chain.
class _ModelLikeReasoner implements AgentReasoner {
  _ModelLikeReasoner({required this.script, required this.finalText});

  /// The tool calls the model decides, in order, one per step.
  final List<AgentToolCall> script;
  final String finalText;

  final List<AgentReasonerRequest> requests = [];
  int _index = 0;

  @override
  Future<AgentReasonerResponse> complete(AgentReasonerRequest request) async {
    requests.add(request);
    if (_index < script.length) {
      return AgentReasonerResponse(toolCalls: [script[_index++]]);
    }
    return AgentReasonerResponse(content: finalText);
  }
}

void main() {
  group('FASE 2 — missão Agenda + Estoque', () {
    test(
      '"Tenho um evento sábado. Verifica se tenho os equipamentos '
      'necessários." encadeia agenda, orçamento e estoque e conclui com fato',
      () async {
        final h = _Harness(
          agenda: [
            _event(
              'Casamento João',
              DateTime(2026, 10, 10, 18),
              DateTime(2026, 10, 10, 23),
            ),
          ],
          quotes: [_quote()],
          lines: [_line('l1', 'q1', 'eq1', 2), _line('l2', 'q1', 'eq2', 1)],
          equipment: [
            _equipment('eq1', 'Caixa de Som', 2),
            _equipment('eq2', 'Microfone', 5),
          ],
        );

        final result = await h.bridge.run(
          'Tenho um evento sábado. Verifica se tenho os equipamentos necessários.',
        );

        // 1..5 — entender, consultar evento, consultar estoque, raciocinar.
        expect(
          result.calledTools,
          containsAllInOrder([
            'query_agenda',
            'find_quote',
            'list_quote_equipment',
            'check_equipment_availability',
          ]),
        );
        expect(result.stopReason, AgentStopReason.completed);
        // 6 — conclusão factual derivada dos resultados reais.
        expect(result.replyText, contains('Caixa de Som'));
        expect(result.toolResults.every((r) => r.ok), isTrue);
        // Missão é leitura: nada foi alterado.
        expect(result.executes, isFalse);
        expect(result.altersErp, isFalse);
      },
    );

    test('evento sem orçamento encerra a missão sem inventar estoque', () async {
      final h = _Harness(
        agenda: [
          _event(
            'Casamento João',
            DateTime(2026, 10, 10, 18),
            DateTime(2026, 10, 10, 23),
          ),
        ],
        // Orçamento de outro dia: não corresponde ao evento do sábado.
        quotes: [_quote(date: DateTime(2026, 11, 20))],
        lines: [_line('l1', 'q1', 'eq1', 1)],
        equipment: [_equipment('eq1', 'Caixa de Som', 2)],
      );

      final result = await h.bridge.run(
        'Tenho um evento sábado. Verifica se tenho os equipamentos necessários.',
      );

      expect(result.stopReason, AgentStopReason.completed);
      expect(
        result.calledTools,
        containsAllInOrder(['query_agenda', 'find_quote']),
      );
      expect(
        result.calledTools,
        isNot(contains('check_equipment_availability')),
      );
      expect(result.replyText.toLowerCase(), contains('orçamento'));
      expect(result.replyText.toLowerCase(), contains('não encontrei'));
    });
  });

  group('FASE 2 — missão Agenda + Contratos', () {
    test('"Para o casamento do João no sábado, verifica o contrato." '
        'encadeia agenda, orçamento e contrato', () async {
      final h = _Harness(
        agenda: [
          _event(
            'Casamento João',
            DateTime(2026, 10, 10, 18),
            DateTime(2026, 10, 10, 23),
          ),
        ],
        quotes: [_quote()],
        contracts: [_contract('q1')],
      );

      final result = await h.bridge.run(
        'Para o casamento do João no sábado, verifica o contrato.',
      );

      expect(
        result.calledTools,
        containsAllInOrder([
          'query_agenda',
          'find_quote',
          'check_event_contract',
        ]),
      );
      expect(result.stopReason, AgentStopReason.completed);
      expect(result.replyText, contains('CTR-2026-0001'));
      expect(result.replyText, contains('signed'));
      expect(result.executes, isFalse);
      expect(result.altersErp, isFalse);
    });

    test('evento sem contrato é reportado factualmente', () async {
      final h = _Harness(
        agenda: [
          _event(
            'Casamento João',
            DateTime(2026, 10, 10, 18),
            DateTime(2026, 10, 10, 23),
          ),
        ],
        quotes: [_quote()],
      );

      final result = await h.bridge.run(
        'Para o casamento do João no sábado, verifica o contrato.',
      );

      expect(result.stopReason, AgentStopReason.completed);
      expect(result.replyText.toLowerCase(), contains('não há contrato'));
    });
  });

  group('FASE 2 — loop genérico dirigido pelo modelo (multi-tool)', () {
    test('o reasoner decide 4 tools de módulos diferentes e o Agent Core '
        'executa todas, devolvendo resultado estruturado a cada passo', () async {
      final model = _ModelLikeReasoner(
        script: const [
          AgentToolCall(
            id: 'c1',
            name: 'query_agenda',
            arguments: {'dateFrom': '2026-10-10', 'dateTo': '2026-10-10'},
          ),
          AgentToolCall(
            id: 'c2',
            name: 'find_quote',
            arguments: {'dateFrom': '2026-10-10', 'dateTo': '2026-10-10'},
          ),
          AgentToolCall(
            id: 'c3',
            name: 'list_quote_equipment',
            arguments: {'quoteNumber': 'ORC-2026-0001'},
          ),
          AgentToolCall(
            id: 'c4',
            name: 'check_equipment_availability',
            arguments: {'equipmentNames': 'Caixa de Som, Microfone'},
          ),
        ],
        finalText: 'Conclusão do modelo a partir dos resultados.',
      );

      final h = _Harness(
        agenda: [
          _event(
            'Casamento João',
            DateTime(2026, 10, 10, 18),
            DateTime(2026, 10, 10, 23),
          ),
        ],
        quotes: [_quote()],
        lines: [_line('l1', 'q1', 'eq1', 2), _line('l2', 'q1', 'eq2', 1)],
        equipment: [
          _equipment('eq1', 'Caixa de Som', 2),
          _equipment('eq2', 'Microfone', 5),
        ],
        reasoner: model,
      );

      final result = await h.bridge.run('missão multi-tool');

      expect(result.calledTools, [
        'query_agenda',
        'find_quote',
        'list_quote_equipment',
        'check_equipment_availability',
      ]);
      expect(result.stopReason, AgentStopReason.completed);
      expect(result.replyText, 'Conclusão do modelo a partir dos resultados.');
      // O modelo só pôde concluir depois de receber os dados reais de cada tool.
      expect(result.toolResults, hasLength(4));
      expect(result.toolResults.every((r) => r.ok), isTrue);
      final lastRequest = model.requests.last;
      expect(lastRequest.messages.where((m) => m.role.isTool), hasLength(4));
    });
  });

  group('FASE 2 — cobertura de módulos no catálogo único', () {
    test('os 7 módulos prioritários têm tool de leitura no mesmo catálogo', () {
      const priorities = {
        PlayModule.agenda,
        PlayModule.client,
        PlayModule.quote,
        PlayModule.equipment,
        PlayModule.contract,
        PlayModule.operationalLot,
        PlayModule.vehicle,
      };
      final modules = PlayToolRegistry.tools.map((t) => t.module).toSet();
      expect(modules, containsAll(priorities));

      // Um único cérebro: nenhum módulo tem "IA própria", só tools. A FASE 3
      // acrescenta escritas operacionais ao MESMO catálogo — nunca um pipeline
      // por módulo.
      final writes = PlayToolRegistry.tools
          .where((t) => t.kind.isWrite)
          .toList();
      expect(writes.map((t) => t.id), [
        'agenda.createEvent',
        'client.createClient',
        'client.updateClient',
        'equipment.updateEquipment',
        'quote.createQuote',
        // IMG-1 — a geração de imagem passa pelo mesmo ritual das escritas (o
        // custo é confirmado antes), no MESMO catálogo. Continua não sendo um
        // pipeline próprio: é o handler que decide, com `mutatesErp: false`.
        'visual.generateImage',
      ]);
      // Nenhuma escrita operacional é capturada pela seleção determinística
      // legada (o reasoner do Agent Core é quem decide). A criação de evento na
      // agenda é a exceção histórica, com keywords próprias.
      final operational = writes.where((t) => t.id != 'agenda.createEvent');
      expect(operational.every((t) => t.keywords.isEmpty), isTrue);
    });
  });
}
