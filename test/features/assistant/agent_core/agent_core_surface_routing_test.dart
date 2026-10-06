import 'package:eventpro/features/agenda/assistant/local_agenda_action_planner.dart';
import 'package:eventpro/features/agenda/assistant/local_agenda_event_writer.dart';
import 'package:eventpro/features/agenda/assistant/local_agenda_tools.dart';
import 'package:eventpro/features/agenda/models/agenda_block.dart';
import 'package:eventpro/features/agenda/utils/agenda_query_service.dart';
import 'package:eventpro/features/assistant/domain/agent_core/agent_core.dart';
import 'package:eventpro/features/assistant/domain/model_provider/assistant_model.dart';
import 'package:eventpro/features/assistant/domain/model_provider/assistant_model_provider_port.dart';
import 'package:eventpro/features/assistant/domain/play_module_query/play_module_query.dart';
import 'package:eventpro/features/assistant/domain/tool_registry/play_tool_registry.dart';
import 'package:eventpro/features/assistant/presentation/play/play_local_pipeline.dart';
import 'package:eventpro/features/assistant/services/agent_core/agenda_agent_tools.dart';
import 'package:eventpro/features/assistant/services/agent_core/agent_core_play_bridge.dart';
import 'package:eventpro/features/assistant/services/agent_core/agent_core_routing_policy.dart';
import 'package:eventpro/features/assistant/services/agent_core/agent_tool_router.dart';
import 'package:eventpro/features/assistant/services/agent_core/deterministic_agent_reasoner.dart';
import 'package:eventpro/features/assistant/services/agent_core/erp_module_agent_tools.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:eventpro/features/assistant/services/local_play_model_orchestrator.dart';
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
import 'package:http/http.dart' as http;

import '../../agenda/fakes/fake_agenda_block_repository.dart';
import '../../contracts/fakes/fake_contract_repository.dart';
import '../../equipment/fakes/fake_equipment_repository.dart';
import '../../equipment/fakes/fake_quote_equipment_repository.dart';
import '../../quotes/fakes/fake_quote_repository.dart';

final _clock = DateTime(2026, 10, 5, 12);
final _saturday = DateTime(2026, 10, 10);

AgendaBlock _event(String title, DateTime start, DateTime end) => AgendaBlock(
  id: 'agenda-$title',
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

/// A module query port that returns nothing — enough for the legacy read path,
/// which the surface test only checks was NOT the owner.
class _EmptyModulePort implements PlayModuleQueryPort {
  @override
  Future<PlayModuleQueryResult> query({
    required PlayModuleQueryRequest request,
    required AssistantCapabilities capabilities,
  }) async => PlayModuleQueryResult(
    module: request.module,
    kind: PlayModuleQueryResultKind.notFound,
  );
}

class _UnavailableModelPort implements AssistantModelProviderPort {
  @override
  Future<AssistantModelResponse> complete(AssistantModelRequest request) async {
    throw http.ClientException('modelo indisponível (simulado)');
  }

  @override
  Stream<AssistantModelResponse> stream(AssistantModelRequest request) =>
      const Stream<AssistantModelResponse>.empty();

  @override
  Future<int> countTokens(AssistantModelRequest request) async => 0;

  @override
  bool supportsVision() => false;

  @override
  bool supportsAudio() => false;

  @override
  bool supportsTools() => false;

  @override
  bool supportsJson() => false;

  @override
  Future<AssistantModelProviderHealth> health() async =>
      AssistantModelProviderHealth(
        status: AssistantModelProviderHealthStatus.unavailable,
        checkedAt: DateTime.utc(2026, 10, 5),
      );
}

/// FASE 2.1 / FASE 4C — the **whole surface path** of one turn:
///
///   MENSAGEM → PlayLocalPipeline (ROUTER) → AgentCorePlayBridge
///     → AgentCoreEngine (REASONER) → tools reais → RESULTADOS → RACIOCÍNIO
///     → RESPOSTA. O pipeline legado só responde o turno em que o reasoner
///     não consultou o ERP (conversa), ficando como fallback controlado.
///
/// Only the persistence backend and the external LLM are faked; the router, the
/// reasoning loop, the tools and the reply selection are the production ones.
class _Surface {
  _Surface({
    required List<AgendaBlock> agenda,
    required List<Quote> quotes,
    List<QuoteEquipment> lines = const [],
    List<Equipment> equipment = const [],
    List<Contract> contracts = const [],
  }) {
    final agendaRepo = FakeAgendaBlockRepository(initialBlocks: agenda);
    final quoteRepo = FakeQuoteRepository(initialQuotes: quotes);
    final linesRepo = FakeQuoteEquipmentRepository(initialItems: lines);
    final equipmentRepo = FakeEquipmentRepository(initialEquipment: equipment);
    final contractRepo = FakeContractRepository(initialContracts: contracts);
    this.agendaRepo = agendaRepo;

    final agendaTools = LocalAgendaTools(
      AgendaQueryService(agendaRepo, quoteRepo),
    );
    final agendaActions = LocalAgendaActionPlanner(
      agendaTools,
      writer: LocalAgendaEventWriter(
        write: (draft) async {
          await agendaRepo.insert(draft);
          return true;
        },
        readAll: agendaRepo.listAll,
        clock: () => _clock,
      ),
    );
    final availability = EquipmentAvailabilityService(
      equipmentRepository: equipmentRepo,
      quoteEquipmentRepository: linesRepo,
      quoteRepository: quoteRepo,
    );
    final modulePort = _EmptyModulePort();

    // The catalogue is the single source of truth: the routing policy is fed
    // from it, exactly as the production provider does.
    final toolModules = <String, String>{
      for (final tool in PlayToolRegistry.tools)
        tool.wireName: tool.module.name,
    };
    final agentCapabilities =
        AssistantCapabilities.localPlayUi().copyWith(
          canExecuteCreateEvent: true,
        );

    bridge = AgentCorePlayBridge(
      engine: AgentCoreEngine(
        reasoner: DeterministicAgentReasoner(clock: () => _clock),
        executor: AgentToolRouter([
          QueryAgendaAgentTool(agendaTools, clock: () => _clock),
          CheckAvailabilityAgentTool(agendaTools, clock: () => _clock),
          CreateEventAgentTool(agendaActions),
          FindQuoteAgentTool(quoteRepo),
          ListQuoteEquipmentAgentTool(quoteRepo, linesRepo, equipmentRepo),
          CheckEquipmentAvailabilityAgentTool(availability, equipmentRepo),
          ContractForQuoteAgentTool(quoteRepo, contractRepo),
        ]),
        tools: const AgentToolRegistry().enabled(
          capabilities: agentCapabilities,
        ),
        policy: const AgentPolicy(maxSteps: 8),
      ),
      scope: AgentCoreReplyScope.routed,
      routing: AgentCoreRoutingPolicy(toolModules: toolModules),
    );

    pipeline = PlayLocalPipeline(
      capabilities: AssistantCapabilities.localPlayUi(demoFriendly: true)
          .copyWith(
            canPlayModelContext: true,
            canPlayDiagnosticSurfaces: false,
            canExecuteCreateEvent: true,
          ),
      moduleQueryPort: modulePort,
      agendaTools: agendaTools,
      agendaActions: agendaActions,
      agentCore: bridge,
      modelOrchestrator: LocalPlayModelOrchestrator(
        port: _UnavailableModelPort(),
        moduleQueryPort: modulePort,
      ),
      clock: () => _clock,
    );
  }

  late final AgentCorePlayBridge bridge;
  late final PlayLocalPipeline pipeline;
  late final FakeAgendaBlockRepository agendaRepo;
}

void main() {
  group('FASE 2.1 — a superfície encaminha a missão ao Agent Core', () {
    test('"Tenho um evento sábado. Verifica se tenho os equipamentos '
        'necessários." atravessa ROUTER → AGENT CORE → TOOLS → RESPOSTA',
        () async {
      final s = _Surface(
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

      final result = await s.pipeline.process(
        'Tenho um evento sábado. Verifica se tenho os equipamentos necessários.',
      );

      // A superfície encaminhou para o Agent Core (não para o legado).
      expect(result.agentCoreUsed, isTrue);
      // E o Agent Core encadeou as tools reais.
      expect(
        s.bridge.session.history,
        isNotEmpty,
        reason: 'o cérebro manteve o turno no histórico',
      );
      expect(
        result.replyText,
        contains('Caixa de Som'),
        reason: 'a resposta vem do resultado real do estoque',
      );
      expect(result.altersErp, isFalse);
      expect(result.executes, isFalse);
    });

    test('"Confere o contrato e os equipamentos do casamento do João." '
        'executa as duas verificações no mesmo cérebro', () async {
      final s = _Surface(
        agenda: [
          _event(
            'Casamento João',
            DateTime(2026, 10, 10, 18),
            DateTime(2026, 10, 10, 23),
          ),
        ],
        quotes: [_quote()],
        lines: [_line('l1', 'q1', 'eq1', 1)],
        // Estoque folgado: a verificação de equipamentos é positiva.
        equipment: [_equipment('eq1', 'Caixa de Som', 5)],
        contracts: [_contract('q1')],
      );

      final result = await s.pipeline.process(
        'Confere o contrato e os equipamentos do casamento do João.',
      );

      expect(result.agentCoreUsed, isTrue);
      expect(result.replyText, contains('CTR-2026-0001'));
      expect(result.replyText, contains('Caixa de Som'));
      expect(result.altersErp, isFalse);
    });
  });

  group('FASE 4C — a leitura simples também passa pelo cérebro', () {
    test(
        '"Como está minha agenda amanhã?" é assumida pelo Agent Core '
        '(query_agenda)', () async {
      final s = _Surface(
        agenda: [
          _event(
            'Passagem de som Rancho',
            DateTime(2026, 10, 6, 17, 5),
            DateTime(2026, 10, 6, 18),
          ),
        ],
        quotes: const [],
      );

      final result = await s.pipeline.process('Como está minha agenda amanhã?');

      // O número de tools deixou de tirar o turno do cérebro: uma leitura
      // simples continua sendo uma operação do agente.
      expect(result.agentCoreUsed, isTrue);
      expect(result.replyText.trim(), isNotEmpty);
      expect(result.replyText, contains('Passagem de som Rancho'));
      expect(result.altersErp, isFalse);
      expect(result.executes, isFalse);
    });
  });

  group('FASE 2.5 — escrita: Write Guard → confirmação → execução → read-back',
      () {
    test('1) preview retém o write no Guard e NADA é gravado', () async {
      final s = _Surface(agenda: const [], quotes: const []);

      final result = await s.pipeline.process(
        'Agenda hoje buscar a Isabella às 11h na escola.',
      );

      expect(result.agentCoreUsed, isTrue);
      // Ainda não gravou: pede confirmação.
      expect(result.altersErp, isFalse);
      expect(result.executes, isFalse);
      expect(result.replyText, contains('Buscar Isabella'));
      expect(result.replyText, contains('11:00'));
      expect(result.replyText, isNot(contains('criado com sucesso')));
      expect(await s.agendaRepo.listAll(), isEmpty);
    });

    test('2) confirmação executa, faz read-back e só então responde', () async {
      final s = _Surface(agenda: const [], quotes: const []);

      await s.pipeline.process(
        'Agenda hoje buscar a Isabella às 11h na escola.',
      );
      final executed = await s.pipeline.process('Sim, pode criar');

      expect(executed.agentCoreUsed, isTrue);
      expect(executed.executes, isTrue);
      expect(executed.altersErp, isTrue);
      expect(executed.replyText, contains('criado com sucesso'));

      // read-back: o registro verificado existe e bate com o combinado.
      final blocks = await s.agendaRepo.listAll();
      expect(blocks, hasLength(1));
      expect(blocks.single.title, 'Buscar Isabella');
      expect(blocks.single.start, DateTime(2026, 10, 5, 11));
      expect(blocks.single.end, DateTime(2026, 10, 5, 12));
    });

    test('3) recusa no meio do fluxo não grava', () async {
      final s = _Surface(agenda: const [], quotes: const []);

      await s.pipeline.process(
        'Agenda hoje buscar a Isabella às 11h na escola.',
      );
      final denied = await s.pipeline.process('não, deixa pra lá');

      expect(denied.agentCoreUsed, isTrue);
      expect(denied.executes, isFalse);
      expect(await s.agendaRepo.listAll(), isEmpty);
    });
  });
}
