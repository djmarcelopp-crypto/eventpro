import 'package:eventpro/features/agenda/assistant/local_agenda_action_planner.dart';
import 'package:eventpro/features/agenda/assistant/local_agenda_event_writer.dart';
import 'package:eventpro/features/agenda/assistant/local_agenda_tools.dart';
import 'package:eventpro/features/agenda/data/repositories/agenda_block_repository.dart';
import 'package:eventpro/features/agenda/models/agenda_block.dart';
import 'package:eventpro/features/agenda/providers/agenda_block_repository_provider.dart';
import 'package:eventpro/features/agenda/providers/agenda_blocks_provider.dart';
import 'package:eventpro/features/agenda/utils/agenda_query_service.dart';
import 'package:eventpro/features/assistant/domain/agent_core/agent_core.dart';
import 'package:eventpro/features/assistant/services/agent_core/agenda_agent_tools.dart';
import 'package:eventpro/features/assistant/services/agent_core/agent_core_play_bridge.dart';
import 'package:eventpro/features/assistant/services/agent_core/agent_tool_router.dart';
import 'package:eventpro/features/assistant/services/agent_core/deterministic_agent_reasoner.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../agenda/fakes/fake_agenda_block_repository.dart';
import '../../quotes/fakes/fake_quote_repository.dart';

AgendaBlock _block(String id, String title, DateTime start, DateTime end) =>
    AgendaBlock(
      id: id,
      title: title,
      start: start,
      end: end,
      createdAt: start,
      updatedAt: start,
    );

/// Builds the **real** FASE 1 chain for one test:
///
///   DeterministicAgentReasoner (brain)
///     → AgentCoreEngine (loop + Write Guard)
///     → AgentToolRouter (executor)
///     → CreateEventAgentTool / QueryAgendaAgentTool / CheckAvailabilityAgentTool
///     → LocalAgendaActionPlanner + LocalAgendaEventWriter (EXECUTE → READ-BACK)
///     → AgendaBlocksNotifier → repository (only the backend is faked)
///
/// Only the persistence backend and the external LLM are replaced. The agent
/// loop, the tool calling, the confirmation gate and the verification are the
/// production ones.
class _Harness {
  _Harness({List<AgendaBlock> initial = const []})
    : repository = FakeAgendaBlockRepository(initialBlocks: initial) {
    container = ProviderContainer(
      overrides: [agendaBlockRepositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(container.dispose);

    final tools = LocalAgendaTools(
      AgendaQueryService(repository, FakeQuoteRepository()),
    );
    final planner = LocalAgendaActionPlanner(
      tools,
      writer: LocalAgendaEventWriter(
        write: (draft) =>
            container.read(agendaBlocksProvider.notifier).addBlock(draft),
        readAll: repository.listAll,
        clock: () => clock,
      ),
    );

    const registry = AgentToolRegistry();
    final capabilities = AssistantCapabilities.localPlayUi(demoFriendly: true)
        .copyWith(canExecuteCreateEvent: true);

    engine = AgentCoreEngine(
      reasoner: DeterministicAgentReasoner(clock: () => clock),
      executor: AgentToolRouter([
        QueryAgendaAgentTool(tools, clock: () => clock),
        CheckAvailabilityAgentTool(tools, clock: () => clock),
        CreateEventAgentTool(planner),
      ]),
      tools: registry.enabled(capabilities: capabilities),
      policy: const AgentPolicy(maxSteps: 6),
    );
    bridge = AgentCorePlayBridge(
      engine: engine,
      scope: AgentCoreReplyScope.allTurns,
    );
  }

  static final clock = DateTime(2026, 10, 5, 12);

  final AgendaBlockRepository repository;
  late final ProviderContainer container;
  late final AgentCoreEngine engine;
  late final AgentCorePlayBridge bridge;

  Future<void> warmUp() async {
    await container.read(agendaBlocksProvider.future);
    container
        .read(agendaBlocksProvider.notifier)
        .hydrate(await repository.listAll());
  }

  Future<List<AgendaBlock>> persisted() => repository.listAll();
}

void main() {
  group('FASE 1 — caso Isabella (fluxo completo do Agent Core)', () {
    test('"Agenda hoje buscar a Isabella às 11h na escola." é executado, '
        'verificado e só então respondido', () async {
      final h = _Harness();
      await h.warmUp();

      // 1) ENTENDER + DECIDIR + TOOL CALL: o cérebro consulta a disponibilidade
      //    e, com o resultado, pede o create_event — que fica retido no Write
      //    Guard esperando confirmação.
      final preview = await h.bridge.run(
        'Agenda hoje buscar a Isabella às 11h na escola.',
      );

      expect(
        preview.calledTools,
        containsAllInOrder(['check_availability', 'create_event']),
      );
      expect(preview.stopReason, AgentStopReason.needsConfirmation);
      expect(preview.intent, 'create_event');
      expect(preview.altersErp, isFalse);
      expect(preview.executes, isFalse);
      expect(preview.replyText, contains('Buscar Isabella'));
      expect(preview.replyText, contains('05/10/2026'));
      expect(preview.replyText, contains('11:00'));
      expect(preview.replyText, contains('Escola'));
      expect(preview.replyText, isNot(contains('criado com sucesso')));
      expect(await h.persisted(), isEmpty,
          reason: 'nada pode ser gravado antes da confirmação');

      // 2) EXECUTAR + READ-BACK + VALIDAR: só agora a agenda é alterada.
      final executed = await h.bridge.run('sim');

      expect(executed.stopReason, AgentStopReason.completed);
      expect(executed.executes, isTrue);
      expect(executed.altersErp, isTrue);
      expect(executed.verified, isTrue);
      expect(executed.replyText, contains('criado com sucesso'));

      // 3) O registro verificado existe e bate com o que foi combinado.
      final blocks = await h.persisted();
      expect(blocks, hasLength(1));
      expect(blocks.single.title, 'Buscar Isabella');
      expect(blocks.single.start, DateTime(2026, 10, 5, 11));
      expect(blocks.single.end, DateTime(2026, 10, 5, 12));
      expect(blocks.single.notes, contains('Escola'));
    });

    test('um write "ok" sem registro relido não vira sucesso', () async {
      final repository = FakeAgendaBlockRepository();
      final h = _Harness();
      await h.warmUp();

      // Agenda que "grava" mas nunca devolve o registro: o read-back falha.
      final tools = LocalAgendaTools(
        AgendaQueryService(repository, FakeQuoteRepository()),
      );
      final lying = AgentCoreEngine(
        reasoner: DeterministicAgentReasoner(clock: () => _Harness.clock),
        executor: AgentToolRouter([
          QueryAgendaAgentTool(tools, clock: () => _Harness.clock),
          CheckAvailabilityAgentTool(tools, clock: () => _Harness.clock),
          CreateEventAgentTool(
            LocalAgendaActionPlanner(
              tools,
              writer: LocalAgendaEventWriter(
                write: (_) async => true,
                readAll: () async => const [],
                clock: () => _Harness.clock,
              ),
            ),
          ),
        ]),
        tools: h.engine.tools,
      );
      final bridge = AgentCorePlayBridge(
        engine: lying,
        scope: AgentCoreReplyScope.allTurns,
      );

      await bridge.run('Agenda hoje buscar a Isabella às 11h na escola.');
      final result = await bridge.run('sim');

      expect(result.stopReason, AgentStopReason.error);
      expect(result.executes, isFalse);
      expect(result.altersErp, isFalse);
      expect(result.replyText, isNot(contains('criado com sucesso')));
    });
  });

  group('FASE 1 — multi-turno (intenção preservada, slots acumulados)', () {
    test('"Consegue marcar um compromisso?" → "Hoje às 11." → '
        '"Buscar a Isabella na escola." mantém CREATE_EVENT', () async {
      final h = _Harness();
      await h.warmUp();

      // Turno 1 — intenção sem dados: pergunta o que falta e mantém o fio.
      final first = await h.bridge.run('Consegue marcar um compromisso?');
      expect(first.stopReason, AgentStopReason.needsInput);
      expect(first.intent, 'create_event');
      expect(first.replyText, contains('nome do compromisso'));
      expect(h.bridge.session.memory.activeIntent, 'create_event');

      // Turno 2 — o horário completa os slots; ainda falta o título.
      final second = await h.bridge.run('Hoje às 11.');
      expect(second.stopReason, AgentStopReason.needsInput);
      expect(second.intent, 'create_event');
      expect(h.bridge.session.memory.activeIntent, 'create_event');
      expect(h.bridge.session.memory.slots['dayIso'], '2026-10-05');
      expect(h.bridge.session.memory.slots['startMinutes'], 11 * 60);
      expect(await h.persisted(), isEmpty);

      // Turno 3 — "buscar" apareceu, mas NÃO descarta a intenção: fecha os slots
      // e chega ao pedido de confirmação.
      final third = await h.bridge.run('Buscar a Isabella na escola.');
      expect(third.stopReason, AgentStopReason.needsConfirmation);
      expect(third.intent, 'create_event');
      expect(third.replyText, contains('Buscar Isabella'));
      expect(third.replyText, contains('05/10/2026'));
      expect(third.replyText, contains('11:00'));
      expect(third.replyText, contains('Escola'));
      expect(await h.persisted(), isEmpty);

      // Turno 4 — confirmação: executa, relê e responde do registro real.
      final executed = await h.bridge.run('sim');
      expect(executed.executes, isTrue);
      expect(executed.verified, isTrue);

      final blocks = await h.persisted();
      expect(blocks, hasLength(1));
      expect(blocks.single.title, 'Buscar Isabella');
      expect(blocks.single.start, DateTime(2026, 10, 5, 11));
    });

    test('recusa no meio do fluxo não grava e não deixa lixo no contexto',
        () async {
      final h = _Harness();
      await h.warmUp();

      await h.bridge.run('Consegue marcar um compromisso?');
      await h.bridge.run('Hoje às 11.');
      await h.bridge.run('Buscar a Isabella na escola.');
      final denied = await h.bridge.run('não, deixa pra lá');

      expect(denied.stopReason, AgentStopReason.refused);
      expect(await h.persisted(), isEmpty);
      expect(h.bridge.session.memory.hasPendingWrite, isFalse);
    });
  });

  group('FASE 1 — regressão: consulta continua leitura', () {
    test('"Como está minha agenda hoje?" usa READ tool e nunca cria', () async {
      final h = _Harness(
        initial: [
          _block(
            'som',
            'Passagem de som Rancho',
            DateTime(2026, 10, 5, 17, 5),
            DateTime(2026, 10, 5, 18),
          ),
        ],
      );
      await h.warmUp();

      final result = await h.bridge.run('Como está minha agenda hoje?');

      expect(result.stopReason, AgentStopReason.completed);
      expect(result.calledTools, ['query_agenda']);
      expect(result.calledTools, isNot(contains('create_event')));
      expect(result.executes, isFalse);
      expect(result.altersErp, isFalse);
      expect(result.replyText, contains('Passagem de som Rancho'));
      expect(result.replyText, isNot(contains('Posso gravar')));
      expect(await h.persisted(), hasLength(1));

      // Nenhum write ficou armado por causa da consulta.
      expect(h.bridge.session.memory.activeIntent, isNull);
      expect(h.bridge.session.memory.hasPendingWrite, isFalse);
    });

    test('"O que tenho amanhã?" continua leitura depois de uma ação', () async {
      final h = _Harness();
      await h.warmUp();

      await h.bridge.run('Consegue marcar um compromisso?');
      final read = await h.bridge.run('O que tenho amanhã?');

      expect(read.calledTools, ['query_agenda']);
      expect(read.calledTools, isNot(contains('create_event')));
      expect(read.executes, isFalse);
    });
  });
}
