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
import 'package:eventpro/features/assistant/services/agent_core/agent_core_gateway.dart';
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

Quote _quote() => Quote(
  id: 'q1',
  number: 'ORC-2026-0001',
  status: QuoteStatus.draft,
  clientSnapshot: const QuoteClientSnapshot(
    sourceClientId: 'client-1',
    type: QuoteClientType.individual,
    displayName: 'João',
  ),
  eventSnapshot: QuoteEventSnapshot(name: 'Casamento João', date: _saturday),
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

/// Builds the production brain (real engine, reasoner, tools) behind one
/// [AgentCoreGateway], so two different surfaces can be measured against **the
/// same** intelligence.
class _Harness {
  _Harness() {
    agendaRepo = FakeAgendaBlockRepository(
      initialBlocks: [
        _event(
          'Casamento João',
          DateTime(2026, 10, 10, 18),
          DateTime(2026, 10, 10, 23),
        ),
      ],
    );
    final quoteRepo = FakeQuoteRepository(initialQuotes: [_quote()]);
    final linesRepo = FakeQuoteEquipmentRepository(
      initialItems: [_line('l1', 'q1', 'eq1', 1)],
    );
    final equipmentRepo = FakeEquipmentRepository(
      initialEquipment: [_equipment('eq1', 'Caixa de Som', 5)],
    );
    final contractRepo = FakeContractRepository(
      initialContracts: [_contract('q1')],
    );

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

    final toolModules = <String, String>{
      for (final tool in PlayToolRegistry.tools)
        tool.wireName: tool.module.name,
    };
    final agentCapabilities = AssistantCapabilities.localPlayUi().copyWith(
      canExecuteCreateEvent: true,
    );

    gateway = AgentCoreGateway(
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
      routing: AgentCoreRoutingPolicy(toolModules: toolModules),
    );
  }

  late final FakeAgendaBlockRepository agendaRepo;
  late final AgentCoreGateway gateway;
}

void main() {
  group('FASE 2.5 — um cérebro, várias superfícies', () {
    test('PLAY e WhatsApp abrem conversas do MESMO cérebro', () {
      final h = _Harness();
      final play = h.gateway.open('play');
      final whatsapp = h.gateway.open('whatsapp:+5511999999999');

      expect(identical(play.engine, h.gateway.engine), isTrue);
      expect(identical(whatsapp.engine, h.gateway.engine), isTrue);
      expect(identical(play.engine, whatsapp.engine), isTrue);
      expect(identical(play.routing, whatsapp.routing), isTrue);

      // O cérebro é compartilhado; a conversa (sessão) não.
      expect(identical(play.session, whatsapp.session), isFalse);
      expect(play.surfaceId, 'play');
      expect(whatsapp.surfaceId, 'whatsapp:+5511999999999');
    });

    test('a mesma pergunta vinda de PLAY e de WhatsApp usa as mesmas tools',
        () async {
      final h = _Harness();
      final play = h.gateway.open('play');
      final whatsapp = h.gateway.open('whatsapp:+5511999999999');

      final fromPlay = await play.run('Como está minha agenda?');
      final fromWhatsApp = await whatsapp.run('Como está minha agenda?');

      expect(fromPlay.calledTools, contains('query_agenda'));
      expect(fromWhatsApp.calledTools, contains('query_agenda'));
      expect(fromPlay.replyText, fromWhatsApp.replyText);
    });

    test('as sessões são isoladas: um turno de PLAY não vaza no WhatsApp',
        () async {
      final h = _Harness();
      final play = h.gateway.open('play');
      final whatsapp = h.gateway.open('whatsapp:+5511999999999');

      await play.run('Como está minha agenda?');

      expect(play.session.history, isNotEmpty);
      expect(whatsapp.session.history, isEmpty);
      expect(whatsapp.session.memory.activeIntent, isNull);
    });

    test('o pipeline do PLAY conversa pelo cérebro aberto no gateway', () async {
      final h = _Harness();
      final play = h.gateway.open('play');
      final pipeline = PlayLocalPipeline(
        capabilities: AssistantCapabilities.localPlayUi(demoFriendly: true)
            .copyWith(
              canPlayModelContext: true,
              canPlayDiagnosticSurfaces: false,
              canExecuteCreateEvent: true,
            ),
        moduleQueryPort: _EmptyModulePort(),
        agentCore: play,
        modelOrchestrator: LocalPlayModelOrchestrator(
          port: _UnavailableModelPort(),
          moduleQueryPort: _EmptyModulePort(),
        ),
        clock: () => _clock,
      );

      final result = await pipeline.process(
        'Confere o contrato e os equipamentos do casamento do João.',
      );

      expect(result.agentCoreUsed, isTrue);
      // O turno foi registrado na conversa do gateway, provando que a
      // superfície usou o mesmo cérebro.
      expect(play.session.history, isNotEmpty);
      expect(identical(play.engine, h.gateway.engine), isTrue);
    });

    test('a decisão de quem responde vem do cérebro, não da superfície', () {
      final h = _Harness();
      final play = h.gateway.open('play');

      // FASE 4C: escopo `routed` — qualquer turno operacional é do cérebro,
      // inclusive uma leitura de uma única tool. Só a conversa sem tool segue
      // no caminho de fallback da superfície.
      const simpleRead = AgentRunResult(
        replyText: 'ok',
        stopReason: AgentStopReason.completed,
        steps: [
          AgentStep(
            index: 0,
            calls: [AgentToolCall(id: 'c1', name: 'query_agenda', arguments: {})],
          ),
        ],
      );
      const mission = AgentRunResult(
        replyText: 'ok',
        stopReason: AgentStopReason.completed,
        steps: [
          AgentStep(
            index: 0,
            calls: [
              AgentToolCall(id: 'c1', name: 'query_agenda', arguments: {}),
              AgentToolCall(id: 'c2', name: 'find_quote', arguments: {}),
            ],
          ),
        ],
      );
      const casual = AgentRunResult(
        replyText: 'oi',
        stopReason: AgentStopReason.completed,
      );
      const write = AgentRunResult(
        replyText: 'Posso criar?',
        stopReason: AgentStopReason.needsConfirmation,
      );

      expect(play.ownsReply(simpleRead), isTrue);
      expect(play.ownsReply(mission), isTrue);
      expect(play.ownsReply(write), isTrue);
      expect(play.ownsReply(casual), isFalse);
    });
  });
}
