import 'dart:convert';

import 'package:eventpro/features/assistant/domain/agent_core/agent_core.dart';
import 'package:eventpro/features/assistant/domain/play_module_query/play_module_query.dart';
import 'package:eventpro/features/assistant/services/agent_core/agent_tool_router.dart';
import 'package:eventpro/features/assistant/services/agent_core/deterministic_agent_reasoner.dart';
import 'package:eventpro/features/assistant/services/agent_core/module_read_agent_tool.dart';
import 'package:eventpro/features/assistant/services/agent_core/module_write_agent_tool.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:eventpro/features/clients/assistant/client_write_adapter.dart';
import 'package:eventpro/features/clients/client_type.dart';
import 'package:eventpro/features/clients/models/client.dart';
import 'package:eventpro/features/clients/providers/client_repository_provider.dart';
import 'package:eventpro/features/clients/providers/clients_provider.dart';
import 'package:eventpro/features/clients/utils/client_query_service.dart';
import 'package:eventpro/features/equipment/assistant/equipment_write_adapter.dart';
import 'package:eventpro/features/equipment/models/equipment.dart';
import 'package:eventpro/features/equipment/models/equipment_category.dart';
import 'package:eventpro/features/equipment/models/equipment_status.dart';
import 'package:eventpro/features/equipment/utils/equipment_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../clients/fakes/fake_client_repository.dart';
import '../../equipment/fakes/fake_equipment_category_repository.dart';
import '../../equipment/fakes/fake_equipment_repository.dart';

final _clock = DateTime(2026, 10, 5, 12);

Client _client(String id, String name, {String? phone}) => Client(
  id: id,
  createdAt: _clock,
  type: ClientType.individual,
  name: name,
  phone: phone,
);

Equipment _item(String id, String name, {int quantity = 4}) => Equipment(
  id: id,
  name: name,
  categoryId: 'cat-audio',
  totalQuantity: quantity,
  status: EquipmentStatus.available,
  createdAt: _clock,
  updatedAt: _clock,
);

/// The client READ surface of the brain, over the **real** `ClientQueryService`
/// (only the repository is faked), exactly like the production
/// `ModuleReadAgentTool` wiring.
class _ClientReadPort implements PlayModuleQueryPort {
  _ClientReadPort(this._service);

  final ClientQueryService _service;
  final List<String?> queries = [];

  @override
  Future<PlayModuleQueryResult> query({
    required PlayModuleQueryRequest request,
    required AssistantCapabilities capabilities,
  }) async {
    String? nameContains;
    for (final filter in request.filters) {
      if (filter.field == 'name' && filter.operator == 'contains') {
        nameContains = filter.value;
      }
    }
    queries.add(nameContains);
    final page = await _service.query(
      nameContains: nameContains,
      offset: request.pagination.offset,
      limit: request.pagination.limit,
    );
    return PlayModuleQueryResult(
      module: request.module,
      kind: page.items.isEmpty
          ? PlayModuleQueryResultKind.notFound
          : PlayModuleQueryResultKind.found,
      records: [
        for (final client in page.items)
          PlayModuleQueryRecord(
            displayName: client.name,
            attributes: {'name': client.name},
          ),
      ],
      totalMatched: page.totalMatched,
    );
  }
}

/// FASE 3 — the whole brain chain for a write mission:
///
///   DeterministicAgentReasoner (fallback brain; DeepSeek decides in prod)
///     → AgentCoreEngine (loop + Write Guard + confirmation)
///     → ModuleWriteAgentTool → module write port (ERP services)
///     → READ-BACK / VERIFY
///     → factual reply
///
/// Only the persistence backend is faked. The reasoner, the loop, the Write
/// Guard, the write ports, the read services and the verification are the
/// production ones.
class _WriteSurface {
  _WriteSurface({
    List<Client> clients = const [],
    List<Equipment> equipment = const [],
    bool canCreateClient = true,
    bool canUpdateClient = true,
    bool canUpdateEquipment = true,
  }) {
    clientsRepo = FakeClientRepository(initialClients: clients);
    equipmentRepo = FakeEquipmentRepository(initialEquipment: equipment);
    categoriesRepo = FakeEquipmentCategoryRepository(
      initialCategories: [
        EquipmentCategory(
          id: 'cat-audio',
          name: 'Som',
          createdAt: _clock,
          updatedAt: _clock,
        ),
      ],
    );
    equipmentService = EquipmentService(
      equipmentRepository: equipmentRepo,
      categoryRepository: categoriesRepo,
    );
    clientReadPort = _ClientReadPort(ClientQueryService(clientsRepo));

    container = ProviderContainer(
      overrides: [clientRepositoryProvider.overrideWithValue(clientsRepo)],
    );
    addTearDown(container.dispose);
    container.read(clientsProvider.notifier).hydrate(clients);

    final capabilities = AssistantCapabilities.localPlayUi().copyWith(
      canExecuteCreateEvent: true,
      canExecuteCreateClient: canCreateClient,
      canExecuteUpdateClient: canUpdateClient,
      canExecuteUpdateEquipment: canUpdateEquipment,
    );

    engine = AgentCoreEngine(
      reasoner: DeterministicAgentReasoner(clock: () => _clock),
      executor: AgentToolRouter([
        if (canCreateClient)
          ModuleWriteAgentTool(
            ClientCreateWritePort(
              create: (draft) =>
                  container.read(clientsProvider.notifier).createClient(draft),
              readById: clientsRepo.findById,
            ),
          ),
        if (canUpdateClient)
          ModuleWriteAgentTool(
            ClientUpdateWritePort(
              readAll: clientsRepo.listAll,
              update: (client) =>
                  container.read(clientsProvider.notifier).updateClient(client),
              readById: clientsRepo.findById,
            ),
          ),
        if (canUpdateEquipment)
          ModuleWriteAgentTool(
            EquipmentUpdateWritePort(
              readAll: equipmentRepo.listAll,
              readById: equipmentRepo.findById,
              update: equipmentService.update,
            ),
          ),
        ModuleReadAgentTool(
          name: 'search_client',
          module: PlayModule.client,
          port: clientReadPort,
          nameFilterField: 'name',
        ),
      ]),
      tools: const AgentToolRegistry().enabled(capabilities: capabilities),
      policy: const AgentPolicy(maxSteps: 8),
    );
  }

  late final FakeClientRepository clientsRepo;
  late final FakeEquipmentRepository equipmentRepo;
  late final FakeEquipmentCategoryRepository categoriesRepo;
  late final EquipmentService equipmentService;
  late final _ClientReadPort clientReadPort;
  late final ProviderContainer container;
  late final AgentCoreEngine engine;

  AgentSession newSession() => AgentSession();

  Future<List<Client>> persistedClients() => clientsRepo.listAll();
}

/// Stands in for the production model: it decides each step from the results
/// already collected, and phrases the final answer from the **verified tool
/// result** — never from its own assumption.
class _ModelLikeReasoner implements AgentReasoner {
  _ModelLikeReasoner({required this.steps, required this.conclude});

  final List<AgentToolCall> steps;
  final String Function(AgentReasonerRequest request) conclude;
  final List<AgentReasonerRequest> requests = [];
  int _index = 0;

  @override
  Future<AgentReasonerResponse> complete(AgentReasonerRequest request) async {
    requests.add(request);
    if (_index < steps.length) {
      return AgentReasonerResponse(toolCalls: [steps[_index++]]);
    }
    return AgentReasonerResponse(content: conclude(request));
  }
}

/// Reads the verified record out of the last `create_client` observation.
String _verifiedRecordText(AgentReasonerRequest request) {
  for (final message in request.messages.reversed) {
    if (!message.role.isTool || message.name != 'create_client') continue;
    final envelope = jsonDecode(message.content);
    if (envelope is! Map) break;
    final data = envelope['data'];
    if (data is! Map) break;
    final record = data['record'];
    if (record is! Map) break;
    return 'Cliente ${record['name']} cadastrado e confirmado no sistema.';
  }
  return 'Nada foi gravado.';
}

void main() {
  group('FASE 3 — teste comportamental: "DJ, crie um cliente..."', () {
    test('mensagem → decisão de create_client → preview → Write Guard → '
        'confirmação → execute → read-back → verified=true → resposta factual',
        () async {
      final s = _WriteSurface();
      final session = s.newSession();

      final preview = await s.engine.run(
        AgentTurn(text: 'DJ, crie um cliente chamado João da Silva.', session: session),
      );

      // Chegou ao Write Guard com o preview da operação; nada gravado.
      expect(preview.stopReason, AgentStopReason.needsConfirmation);
      expect(preview.intent, 'create_client');
      expect(preview.calledTools, contains('create_client'));
      expect(preview.replyText, contains('João da Silva'));
      expect(preview.executes, isFalse);
      expect(preview.altersErp, isFalse);
      expect(preview.verified, isFalse);
      expect(await s.persistedClients(), isEmpty);

      final executed = await s.engine.run(
        AgentTurn(text: 'sim', session: session),
      );

      expect(executed.stopReason, AgentStopReason.completed);
      expect(executed.executes, isTrue);
      expect(executed.altersErp, isTrue);
      expect(executed.verified, isTrue);
      expect(executed.replyText, contains('João da Silva'));
      expect(executed.replyText, isNot(contains('Não consegui')));

      // READ-BACK real: o registro existe e bate com o combinado.
      final persisted = await s.persistedClients();
      expect(persisted, hasLength(1));
      expect(persisted.single.name, 'João da Silva');
    });

    test('"não" no Write Guard não grava nada', () async {
      final s = _WriteSurface();
      final session = s.newSession();

      await s.engine.run(
        AgentTurn(text: 'cria um cliente chamado João da Silva', session: session),
      );
      final denied = await s.engine.run(
        AgentTurn(text: 'não, deixa pra lá', session: session),
      );

      expect(denied.stopReason, AgentStopReason.refused);
      expect(denied.executes, isFalse);
      expect(denied.altersErp, isFalse);
      expect(await s.persistedClients(), isEmpty);
      expect(session.memory.hasPendingWrite, isFalse);
    });

    test('read-back não confirmado NÃO vira sucesso', () async {
      // Persistência "mentirosa": aceita a gravação em outro lugar, então o
      // read-back da mesma persistência não encontra o registro.
      final other = FakeClientRepository();
      final surfaceRepo = FakeClientRepository();
      final port = ClientCreateWritePort(
        create: (draft) async {
          final created = draft.copyWith(id: 'ghost-1');
          await other.insert(created);
          return created;
        },
        readById: surfaceRepo.findById,
      );
      final engine = AgentCoreEngine(
        reasoner: DeterministicAgentReasoner(clock: () => _clock),
        executor: AgentToolRouter([ModuleWriteAgentTool(port)]),
        tools: const AgentToolRegistry().enabled(
          capabilities: AssistantCapabilities.localPlayUi().copyWith(
            canExecuteCreateClient: true,
          ),
        ),
      );
      final session = AgentSession();

      await engine.run(
        AgentTurn(text: 'cria um cliente chamado João da Silva', session: session),
      );
      final result = await engine.run(AgentTurn(text: 'sim', session: session));

      expect(result.verified, isFalse);
      expect(result.executes, isFalse);
      expect(result.stopReason, AgentStopReason.error);
      expect(result.replyText, isNot(contains('cadastrado e confirmado')));
      expect(result.replyText, isNot(contains('criado com sucesso')));
      expect(await surfaceRepo.listAll(), isEmpty);
    });
  });

  group('FASE 3 — multi-turn: o contexto não é perdido', () {
    test('"Cria um cliente." → "João da Silva." → "Pode confirmar."', () async {
      final s = _WriteSurface();
      final session = s.newSession();

      final askName = await s.engine.run(
        AgentTurn(text: 'Cria um cliente.', session: session),
      );
      expect(askName.stopReason, AgentStopReason.needsInput);
      expect(askName.intent, 'create_client');
      expect(askName.replyText.toLowerCase(), contains('nome'));
      expect(session.memory.activeIntent, 'create_client');
      expect(await s.persistedClients(), isEmpty);

      final confirm = await s.engine.run(
        AgentTurn(text: 'João da Silva.', session: session),
      );
      expect(confirm.stopReason, AgentStopReason.needsConfirmation);
      expect(confirm.replyText, contains('João da Silva'));
      expect(await s.persistedClients(), isEmpty);

      final done = await s.engine.run(
        AgentTurn(text: 'Pode confirmar.', session: session),
      );
      expect(done.verified, isTrue);
      expect(done.executes, isTrue);
      final persisted = await s.persistedClients();
      expect(persisted, hasLength(1));
      expect(persisted.single.name, 'João da Silva');
    });
  });

  group('FASE 3 — CLIENTES: update com READ prévio (missão multi-step)', () {
    test('READ (localizar) → decisão → WRITE → READ-BACK → conclusão fact', () async {
      final s = _WriteSurface(
        clients: [_client('c1', 'João da Silva', phone: '11999998888')],
      );
      final session = s.newSession();

      final located = await s.engine.run(
        AgentTurn(
          text: 'DJ, atualiza o telefone do João para 16999999999.',
          session: session,
        ),
      );

      // Passo 1: o cérebro LEU o cadastro para localizar o cliente exato antes
      // de propor a alteração — e retomou o write com o alvo resolvido.
      expect(located.calledTools, contains('search_client'));
      expect(s.clientReadPort.queries, contains('João'));
      expect(located.stopReason, AgentStopReason.needsConfirmation);
      expect(located.intent, 'update_client');
      expect(located.replyText, contains('16999999999'));
      // Nada foi alterado no preview.
      expect((await s.persistedClients()).single.phone, '11999998888');

      final done = await s.engine.run(AgentTurn(text: 'sim', session: session));

      expect(done.verified, isTrue);
      expect(done.executes, isTrue);
      expect(done.replyText, contains('João da Silva'));
      expect((await s.persistedClients()).single.phone, '16999999999');
    });

    test('cliente inexistente: nada é alterado e o cérebro diz que não achou',
        () async {
      final s = _WriteSurface();
      final session = s.newSession();

      final result = await s.engine.run(
        AgentTurn(
          text: 'atualiza o telefone do Roberto para 16999999999',
          session: session,
        ),
      );

      expect(result.executes, isFalse);
      expect(result.altersErp, isFalse);
      expect(result.replyText.toLowerCase(), contains('não encontrei'));
      expect(await s.persistedClients(), isEmpty);
    });
  });

  group('FASE 3 — INVENTÁRIO: update de status com read-back', () {
    test('"coloca o equipamento X em manutenção" → confirmação → verified',
        () async {
      final s = _WriteSurface(
        equipment: [_item('e1', 'Caixa de Som')],
      );
      final session = s.newSession();

      final preview = await s.engine.run(
        AgentTurn(
          text: 'coloca o equipamento Caixa de Som em manutenção',
          session: session,
        ),
      );

      expect(preview.stopReason, AgentStopReason.needsConfirmation);
      expect(preview.intent, 'update_equipment');
      expect(preview.replyText, contains('Manutenção'));
      expect(
        (await s.equipmentRepo.findById('e1'))!.status,
        EquipmentStatus.available,
      );

      final done = await s.engine.run(AgentTurn(text: 'sim', session: session));

      expect(done.verified, isTrue);
      expect(done.executes, isTrue);
      expect(done.replyText, contains('Caixa de Som'));
      expect(
        (await s.equipmentRepo.findById('e1'))!.status,
        EquipmentStatus.maintenance,
      );
    });
  });

  group('FASE 3 — operação proibida / ferramenta inexistente', () {
    test('ferramenta de escrita no catálogo sem handler: nada é executado',
        () async {
      // A tool existe no catálogo (a capability está ligada), mas o executor
      // não tem handler para ela — o Guard tem de recusar em vez de assumir.
      final engine = AgentCoreEngine(
        reasoner: DeterministicAgentReasoner(clock: () => _clock),
        executor: AgentToolRouter(const []),
        tools: const AgentToolRegistry().enabled(
          capabilities: AssistantCapabilities.localPlayUi().copyWith(
            canExecuteCreateClient: true,
          ),
        ),
      );
      final session = AgentSession();

      final result = await engine.run(
        AgentTurn(
          text: 'cria um cliente chamado João da Silva',
          session: session,
        ),
      );

      expect(result.stopReason, AgentStopReason.error);
      expect(result.executes, isFalse);
      expect(result.altersErp, isFalse);
      expect(result.verified, isFalse);
      expect(result.replyText.toLowerCase(), contains('não'));
      expect(session.memory.hasPendingWrite, isFalse);
    });

    test('capability desligada: nenhum write acontece e a resposta é honesta',
        () async {
      final s = _WriteSurface(canCreateClient: false, canUpdateClient: false);
      final session = s.newSession();

      final result = await s.engine.run(
        AgentTurn(
          text: 'cria um cliente chamado João da Silva',
          session: session,
        ),
      );

      // Sem a tool de escrita no catálogo, não há Write Guard a abrir: a
      // chamada é reportada como indisponível e nada é gravado.
      expect(result.executes, isFalse);
      expect(result.altersErp, isFalse);
      expect(result.verified, isFalse);
      expect(result.replyText, isNot(contains('cadastrado e confirmado')));
      expect(await s.persistedClients(), isEmpty);
    });
  });

  group('FASE 3 — missão multi-tool: READ → WRITE → READ-BACK → conclusão', () {
    test('verifica o cadastro (READ), decide, cria (WRITE) e conclui do '
        'registro verificado', () async {
      final s = _WriteSurface();
      final model = _ModelLikeReasoner(
        steps: [
          const AgentToolCall(
            id: 'r1',
            name: 'search_client',
            arguments: {'nameContains': 'Maria'},
          ),
          const AgentToolCall(
            id: 'w1',
            name: 'create_client',
            arguments: {'name': 'Maria Souza'},
          ),
        ],
        conclude: _verifiedRecordText,
      );
      final engine = AgentCoreEngine(
        reasoner: model,
        executor: s.engine.executor,
        tools: s.engine.tools,
        policy: const AgentPolicy(maxSteps: 8),
      );
      final session = AgentSession();

      final first = await engine.run(
        AgentTurn(text: 'confirma se a Maria já é cliente e cadastra', session: session),
      );

      // O READ rodou, o WRITE foi retido no Guard.
      expect(first.calledTools, ['search_client', 'create_client']);
      expect(first.stopReason, AgentStopReason.needsConfirmation);
      expect(await s.persistedClients(), isEmpty);

      final second = await engine.run(AgentTurn(text: 'sim', session: session));

      expect(second.executes, isTrue);
      expect(second.verified, isTrue);
      // A frase final saiu do registro realmente relido — não da suposição.
      expect(second.replyText, 'Cliente Maria Souza cadastrado e confirmado no sistema.');
      final persisted = await s.persistedClients();
      expect(persisted, hasLength(1));
      expect(persisted.single.name, 'Maria Souza');
    });
  });

  group('FASE 3 — regressão: leitura continua leitura', () {
    test('"quais clientes eu tenho?" NÃO dispara nenhuma escrita', () async {
      final s = _WriteSurface(clients: [_client('c1', 'João da Silva')]);
      final session = s.newSession();

      final result = await s.engine.run(
        AgentTurn(text: 'quais clientes eu tenho?', session: session),
      );

      expect(result.executes, isFalse);
      expect(result.altersErp, isFalse);
      expect(result.calledTools, isNot(contains('create_client')));
      expect(result.calledTools, isNot(contains('update_client')));
      expect(session.memory.activeIntent, isNull);
      expect(session.memory.hasPendingWrite, isFalse);
      expect(await s.persistedClients(), hasLength(1));
    });

    test('depois de uma atualização, uma consulta não reabre a escrita',
        () async {
      final s = _WriteSurface(
        clients: [_client('c1', 'João da Silva', phone: '11999998888')],
      );
      final session = s.newSession();

      await s.engine.run(
        AgentTurn(text: 'atualiza o telefone do João para 16999999999', session: session),
      );
      await s.engine.run(AgentTurn(text: 'sim', session: session));

      final read = await s.engine.run(
        AgentTurn(text: 'quais clientes eu tenho?', session: session),
      );

      expect(read.executes, isFalse);
      expect(read.altersErp, isFalse);
      expect(session.memory.hasPendingWrite, isFalse);
    });
  });
}
