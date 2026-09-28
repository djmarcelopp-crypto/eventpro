import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'package:eventpro/features/agenda/assistant/local_agenda_action_planner.dart';
import 'package:eventpro/features/agenda/assistant/local_agenda_event_writer.dart';
import 'package:eventpro/features/agenda/assistant/local_agenda_tools.dart';
import 'package:eventpro/features/agenda/data/repositories/agenda_block_repository.dart';
import 'package:eventpro/features/agenda/models/agenda_block.dart';
import 'package:eventpro/features/agenda/providers/agenda_block_repository_provider.dart';
import 'package:eventpro/features/agenda/providers/agenda_blocks_provider.dart';
import 'package:eventpro/features/agenda/utils/agenda_query_service.dart';
import 'package:eventpro/features/assistant/domain/model_provider/assistant_model.dart';
import 'package:eventpro/features/assistant/domain/model_provider/assistant_model_provider_port.dart';
import 'package:eventpro/features/assistant/domain/play_agenda_actions/play_agenda_actions.dart';
import 'package:eventpro/features/assistant/domain/play_module_query/play_module_query.dart';
import 'package:eventpro/features/assistant/presentation/play/play_local_pipeline.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:eventpro/features/assistant/services/local_play_model_orchestrator.dart';

import '../../../agenda/fakes/fake_agenda_block_repository.dart';
import '../../../quotes/fakes/fake_quote_repository.dart';
import 'play_reply_expectations.dart';

const _today = '2026-07-23';

/// C2 fake: a agenda do dia tem um compromisso com horário e local reais.
class _AgendaModulePort implements PlayModuleQueryPort {
  final List<PlayModuleQueryRequest> requests = [];

  @override
  Future<PlayModuleQueryResult> query({
    required PlayModuleQueryRequest request,
    required AssistantCapabilities capabilities,
  }) async {
    requests.add(request);
    if (request.module != PlayModule.agenda) {
      return PlayModuleQueryResult(
        module: request.module,
        kind: PlayModuleQueryResultKind.notFound,
      );
    }
    return PlayModuleQueryResult(
      module: PlayModule.agenda,
      kind: PlayModuleQueryResultKind.found,
      totalMatched: 1,
      records: const [
        PlayModuleQueryRecord(
          displayName: 'Passagem de som Rancho',
          attributes: {
            'title': 'Passagem de som Rancho',
            'startIso': '${_today}T17:05:00',
            'endIso': '${_today}T18:00:00',
            'venue': 'Rancho do Vale',
          },
        ),
      ],
    );
  }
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
        checkedAt: DateTime.utc(2026, 7, 23),
      );
}

AgendaBlock _block(String id, String title, DateTime start, DateTime end) {
  return AgendaBlock(
    id: id,
    title: title,
    start: start,
    end: end,
    createdAt: start,
    updatedAt: start,
  );
}

/// Repository that fails **only on insert**, so the availability check (a read)
/// keeps working and the failure really happens in the write step.
class _InsertFailingRepository implements AgendaBlockRepository {
  _InsertFailingRepository(this._inner);

  final FakeAgendaBlockRepository _inner;
  bool failInserts = false;

  @override
  Future<List<AgendaBlock>> listAll() => _inner.listAll();

  @override
  Future<AgendaBlock?> findById(String id) => _inner.findById(id);

  @override
  Future<void> insert(AgendaBlock block) async {
    if (failInserts) {
      throw StateError('falha simulada de gravação');
    }
    await _inner.insert(block);
  }

  @override
  Future<void> update(AgendaBlock block) => _inner.update(block);

  @override
  Future<void> delete(String id) => _inner.delete(id);
}

/// Builds the whole CAMADA 2 chain for one test: the real planner, the real
/// write port and the real `AgendaBlocksNotifier`, over a fake repository.
/// Only the persistence backend is faked — the flow is the production one.
class _Harness {
  _Harness({
    List<AgendaBlock> initial = const [],
    AgendaBlockRepository? repositoryOverride,
    AssistantCapabilities? capabilities,
    PlayAgendaActionPort? port,
    bool withAgendaTools = true,
  }) : repository =
           repositoryOverride ??
           FakeAgendaBlockRepository(initialBlocks: initial),
       modulePort = _AgendaModulePort() {
    container = ProviderContainer(
      overrides: [
        agendaBlockRepositoryProvider.overrideWithValue(repository),
      ],
    );
    addTearDown(container.dispose);

    final tools = withAgendaTools
        ? LocalAgendaTools(
            AgendaQueryService(repository, FakeQuoteRepository()),
          )
        : null;
    final agendaActions =
        port ??
        LocalAgendaActionPlanner(
          tools!,
          writer: LocalAgendaEventWriter(
            write: (draft) =>
                container.read(agendaBlocksProvider.notifier).addBlock(draft),
            readAll: repository.listAll,
            clock: () => _now,
          ),
        );

    pipeline = PlayLocalPipeline(
      capabilities:
          capabilities ??
          AssistantCapabilities.localPlayUi(demoFriendly: true).copyWith(
            canPlayModelContext: true,
            canPlayDiagnosticSurfaces: false,
            canExecuteCreateEvent: true,
          ),
      moduleQueryPort: modulePort,
      agendaTools: tools,
      agendaActions: agendaActions,
      modelOrchestrator: LocalPlayModelOrchestrator(
        port: _UnavailableModelPort(),
        moduleQueryPort: modulePort,
      ),
      clock: () => _now,
    );
  }

  static final _now = DateTime.utc(2026, 7, 23, 12);

  final AgendaBlockRepository repository;
  final _AgendaModulePort modulePort;
  late final ProviderContainer container;
  late final PlayLocalPipeline pipeline;

  /// Reproduces the app bootstrap: the notifier is hydrated from the real
  /// persistence before the conversation starts.
  Future<void> warmUp() async {
    await container.read(agendaBlocksProvider.future);
    container.read(agendaBlocksProvider.notifier).hydrate(
      await repository.listAll(),
    );
  }

  Future<List<AgendaBlock>> persisted() => repository.listAll();
}

void main() {
  group('CAMADA 2 — DJ PRO AI cria evento na agenda (fluxo real)', () {
    test('dados completos: apresenta o que será criado e só grava '
        'depois da confirmação', () async {
      final h = _Harness();
      await h.warmUp();

      final preview = await h.pipeline.process(
        'Quero agendar um aniversário para 10/10/2026 das 18h às 23h',
      );

      expect(preview.replyText, contains('Posso criar'));
      expect(preview.replyText, contains('Aniversário'));
      expect(preview.replyText, contains('10/10/2026'));
      expect(preview.replyText, contains('18:00'));
      expect(preview.replyText, contains('23:00'));
      // Nunca afirma sucesso antes da gravação real.
      expect(preview.replyText, isNot(contains('criado com sucesso')));
      expect(preview.altersErp, isFalse);
      expect(preview.executes, isFalse);
      expect(await h.persisted(), isEmpty);

      final executed = await h.pipeline.process('Sim, pode criar');

      expect(executed.replyText, contains('Evento criado com sucesso'));
      expect(executed.replyText, contains('18:00'));
      expect(executed.replyText, contains('23:00'));
      expect(executed.altersErp, isTrue);
      expect(executed.executes, isTrue);

      final blocks = await h.persisted();
      expect(blocks, hasLength(1));
      expect(blocks.single.title, 'Aniversário');
      expect(blocks.single.start, DateTime(2026, 10, 10, 18));
      expect(blocks.single.end, DateTime(2026, 10, 10, 23));
    });

    test('faltando informação: pergunta só o que falta e continua no mesmo fio',
        () async {
      final h = _Harness();
      await h.warmUp();

      final first = await h.pipeline.process('Marca um aniversário dia 10 às 18h');

      expect(first.replyText, contains('E o horário de término?'));
      expect(first.replyText, isNot(contains('Quer que eu consulte')));
      expect(await h.persisted(), isEmpty);

      final second = await h.pipeline.process('até as 22h');

      expect(second.replyText, contains('Posso criar'));
      expect(second.replyText, contains('Aniversário'));
      expect(second.replyText, contains('18:00'));
      expect(second.replyText, contains('22:00'));

      final third = await h.pipeline.process('pode criar');

      expect(third.replyText, contains('Evento criado com sucesso'));

      final blocks = await h.persisted();
      expect(blocks, hasLength(1));
      expect(blocks.single.title, 'Aniversário');
      expect(blocks.single.start.day, 10);
      expect(blocks.single.start.hour, 18);
      expect(blocks.single.end.hour, 22);
    });

    test('resposta que o DJ não entende não descarta o evento em andamento',
        () async {
      final h = _Harness();
      await h.warmUp();

      await h.pipeline.process('Marca um aniversário dia 10 às 18h');
      final confused = await h.pipeline.process('duas horas depois, mais ou menos');

      expect(confused.replyText, contains('não consegui entender'));
      expect(confused.replyText, contains('horário de término'));

      // O que já foi dito continua valendo: só falta o término.
      final preview = await h.pipeline.process('até 22h');

      expect(preview.replyText, contains('Posso criar'));
      expect(preview.replyText, contains('Aniversário'));
      expect(preview.replyText, contains('18:00'));
      expect(preview.replyText, contains('22:00'));
    });

    test('mudar de assunto no meio da criação abandona o rascunho', () async {
      final h = _Harness();
      await h.warmUp();

      await h.pipeline.process('Marca um aniversário dia 10 às 18h');
      final other = await h.pipeline.process('Como está minha agenda hoje?');

      expect(other.replyText, contains('Passagem de som Rancho'));
      expect(other.replyText, isNot(contains('horário de término')));

      // Sem rascunho pendente, "até 22h" não cria nada.
      final stray = await h.pipeline.process('até 22h');

      expect(stray.replyText, isNot(contains('criado com sucesso')));
      expect(await h.persisted(), isEmpty);
    });

    test('pergunta apenas o nome quando o usuário só deu data e horário',
        () async {
      final h = _Harness();
      await h.warmUp();

      final first = await h.pipeline.process('Marca para dia 20 às 19h');

      expect(first.replyText, contains('Qual será o nome do evento?'));

      final second = await h.pipeline.process('Formatura');

      expect(second.replyText, contains('E o horário de término?'));

      final third = await h.pipeline.process('até 23h');

      expect(third.replyText, contains('Posso criar'));
      expect(third.replyText, contains('Formatura'));

      await h.pipeline.process('sim');

      final blocks = await h.persisted();
      expect(blocks, hasLength(1));
      expect(blocks.single.title, 'Formatura');
      expect(blocks.single.start.hour, 19);
      expect(blocks.single.end.hour, 23);
    });

    test('detecta conflito real antes de confirmar e não cria nada', () async {
      final h = _Harness(
        initial: [
          _block(
            'show',
            'Show antigo',
            DateTime(2026, 10, 10, 21),
            DateTime(2026, 10, 10, 23),
          ),
        ],
      );
      await h.warmUp();

      final reply = await h.pipeline.process(
        'Agenda um show para 10/10/2026 das 21h30 às 22h30',
      );

      expect(reply.replyText, contains('colide com'));
      expect(reply.replyText, contains('Show antigo'));
      expect(reply.replyText, isNot(contains('Posso criar')));
      expect(reply.replyText, isNot(contains('criado com sucesso')));
      expect(reply.altersErp, isFalse);
      expect(await h.persisted(), hasLength(1));
    });

    test('recusa da confirmação: nada é criado e o pedido é descartado',
        () async {
      final h = _Harness();
      await h.warmUp();

      await h.pipeline.process(
        'Quero agendar um aniversário para 10/10/2026 das 18h às 23h',
      );
      final denied = await h.pipeline.process('não, deixa pra lá');

      expect(denied.replyText, contains('Não vou criar esse evento'));
      expect(denied.altersErp, isFalse);
      expect(await h.persisted(), isEmpty);

      // "sim" sozinho não pode ressuscitar o pedido recusado.
      final later = await h.pipeline.process('sim');

      expect(later.replyText, isNot(contains('criado com sucesso')));
      expect(await h.persisted(), isEmpty);
    });

    test('falha de persistência: admite o erro e não cria nada', () async {
      final repository = _InsertFailingRepository(FakeAgendaBlockRepository());
      final h = _Harness(repositoryOverride: repository);
      await h.warmUp();

      await h.pipeline.process(
        'Quero agendar um aniversário para 10/10/2026 das 18h às 23h',
      );

      repository.failInserts = true;
      final failed = await h.pipeline.process('pode criar');

      expect(failed.replyText, contains('Não consegui criar o evento porque'));
      expect(failed.replyText, contains('Nada foi alterado'));
      expect(failed.replyText, isNot(contains('criado com sucesso')));
      expect(failed.altersErp, isFalse);
      expect(failed.executes, isFalse);
      expect(await h.persisted(), isEmpty);
    });

    test('verificação real: write "ok" sem registro persistido não vira sucesso',
        () async {
      final h = _Harness();
      await h.warmUp();
      final repository = h.repository;
      final tools = LocalAgendaTools(
        AgendaQueryService(repository, FakeQuoteRepository()),
      );
      final lying = _Harness(
        port: LocalAgendaActionPlanner(
          tools,
          writer: LocalAgendaEventWriter(
            write: (_) async => true,
            readAll: () async => const [],
          ),
        ),
        withAgendaTools: false,
      );
      await lying.warmUp();

      await lying.pipeline.process(
        'Quero agendar um aniversário para 10/10/2026 das 18h às 23h',
      );
      final reply = await lying.pipeline.process('sim');

      expect(reply.replyText, contains('Não consegui criar o evento porque'));
      expect(reply.replyText, isNot(contains('criado com sucesso')));
      expect(reply.altersErp, isFalse);
    });

    test('limpar a conversa descarta a criação em andamento', () async {
      final h = _Harness();
      await h.warmUp();

      await h.pipeline.process('Marca um aniversário dia 10 às 18h');
      h.pipeline.clearContextMemory();

      final after = await h.pipeline.process('até as 22h');

      expect(after.replyText, isNot(contains('Posso criar')));
      expect(after.replyText, isNot(contains('criado com sucesso')));
      expect(await h.persisted(), isEmpty);
    });

    test('cancelar/editar ainda não é suportado e nada é alterado', () async {
      final h = _Harness();
      await h.warmUp();

      final cancel = await h.pipeline.process('cancela o show de sábado');

      expect(cancel.replyText, contains('Ainda não consigo cancelar eventos'));
      expect(cancel.replyText, contains('Nada foi alterado'));

      final edit = await h.pipeline.process('altera o evento de sexta');

      expect(edit.replyText, contains('Ainda não consigo alterar eventos'));
      expect(await h.persisted(), isEmpty);
    });

    test('capability desabilitada mantém o DJ somente leitura', () async {
      final h = _Harness(
        capabilities: AssistantCapabilities.localPlayUi(demoFriendly: true)
            .copyWith(canPlayModelContext: true),
      );
      await h.warmUp();

      final reply = await h.pipeline.process(
        'Agenda um show para 10/10/2026 das 21h às 22h',
      );

      expect(reply.replyText, isNot(contains('Posso criar')));
      expect(reply.replyText, isNot(contains('criado com sucesso')));
      expect(await h.persisted(), isEmpty);
    });

    test('sem port injetado o DJ continua apenas consultando', () async {
      final h = _Harness();
      await h.warmUp();
      final readOnly = PlayLocalPipeline(
        capabilities: AssistantCapabilities.localPlayUi(demoFriendly: true)
            .copyWith(canPlayModelContext: true, canExecuteCreateEvent: true),
        clock: () => DateTime.utc(2026, 7, 23, 12),
      );

      final reply = await readOnly.process(
        'Agenda um show para 10/10/2026 das 21h às 22h',
      );

      expect(reply.replyText, isNot(contains('Posso criar')));
      expect(reply.executes, isFalse);
      expect(await h.persisted(), isEmpty);
    });
  });

  group('CAMADA 2 — exemplos da homologação', () {
    test('"consegue montar um evento para 200 pessoas..." vira ação de agenda, '
        'não consulta de orçamento', () async {
      final h = _Harness();
      await h.warmUp();

      final reply = await h.pipeline.process(
        'consegue montar um evento para 200 pessoas para dia 10-10-2026',
      );

      expect(reply.replyText, isNot(contains('Quer que eu consulte algo')));
      expect(reply.replyText, contains('Qual o horário de início?'));
      // Nenhuma consulta de orçamento/agenda foi disparada por engano.
      expect(h.modulePort.requests, isEmpty);
      expect(await h.persisted(), isEmpty);
    });

    test('"quero que agende um aniversário..." pede só o término e cria ao '
        'confirmar', () async {
      final h = _Harness();
      await h.warmUp();

      final first = await h.pipeline.process(
        'quero que agende um aniversário para o dia 10-10-2026 às 18h',
      );

      expect(first.replyText, contains('E o horário de término?'));
      expect(first.replyText, isNot(contains('Quer que eu consulte algo')));

      final preview = await h.pipeline.process('até 23h');

      expect(preview.replyText, contains('Posso criar'));
      expect(preview.replyText, contains('10/10/2026'));
      expect(preview.replyText, contains('18:00'));
      expect(preview.replyText, contains('23:00'));

      final executed = await h.pipeline.process('confirmo');

      expect(executed.replyText, contains('Evento criado com sucesso'));

      final blocks = await h.persisted();
      expect(blocks.single.title, 'Aniversário');
      expect(blocks.single.start, DateTime(2026, 10, 10, 18));
      expect(blocks.single.end, DateTime(2026, 10, 10, 23));
    });

    test('"quero colocar João na agenda ..." cria o evento do João', () async {
      final h = _Harness();
      await h.warmUp();

      final preview = await h.pipeline.process(
        'Quero colocar João na agenda 12/10/2026 às 19h até 22h',
      );

      expect(preview.replyText, contains('Posso criar'));
      expect(preview.replyText, contains('João'));
      expect(preview.replyText, contains('19:00'));
      expect(preview.replyText, contains('22:00'));

      await h.pipeline.process('sim');

      final blocks = await h.persisted();
      expect(blocks, hasLength(1));
      expect(blocks.single.title, 'João');
      expect(blocks.single.start, DateTime(2026, 10, 12, 19));
      expect(blocks.single.end, DateTime(2026, 10, 12, 22));
    });

    test('"Agenda uma reunião amanhã às 14h" pede o término', () async {
      final h = _Harness();
      await h.warmUp();

      final reply = await h.pipeline.process(
        'Agenda uma reunião amanhã às 14h',
      );

      expect(reply.replyText, contains('E o horário de término?'));

      final preview = await h.pipeline.process('até 15h');

      expect(preview.replyText, contains('Posso criar'));
      expect(preview.replyText, contains('Reunião'));
      expect(preview.replyText, contains('14:00'));
      expect(preview.replyText, contains('15:00'));
    });
  });

  group('CAMADA 2 — homologação do CREATE_EVENT (horário, contexto e resumo)',
      () {
    test('08:00 + resposta seca 09:30 preserva o início e grava igual ao resumo',
        () async {
      final h = _Harness();
      await h.warmUp();

      final first = await h.pipeline.process(
        'Agenda um compromisso: reunião com cliente Daniella, '
        'aniversário de 1 ano, local escritório, 28/09/2026 das 8:00',
      );

      expect(first.replyText, contains('E o horário de término?'));
      expect(await h.persisted(), isEmpty);

      // Resposta seca: o DJ pediu o TÉRMINO, então é o término — e não um novo
      // início que apagaria o 08:00 já informado.
      final preview = await h.pipeline.process('9:30');

      const expected =
          "Posso criar 'Reunião com Daniella — aniversário de 1 ano' "
          'em 28/09/2026, das 08:00 às 09:30, no Escritório. Posso gravar?';
      expect(preview.replyText, expected);
      expect(preview.altersErp, isFalse);
      expect(preview.executes, isFalse);
      expect(await h.persisted(), isEmpty);

      final executed = await h.pipeline.process('sim');

      expect(executed.replyText, contains('Evento criado com sucesso'));
      expect(executed.replyText, contains('08:00'));
      expect(executed.replyText, contains('09:30'));
      expect(executed.altersErp, isTrue);
      expect(executed.executes, isTrue);

      final blocks = await h.persisted();
      expect(blocks, hasLength(1));
      expect(
        blocks.single.title,
        'Reunião com Daniella — aniversário de 1 ano',
      );
      expect(blocks.single.start, DateTime(2026, 9, 28, 8));
      expect(blocks.single.end, DateTime(2026, 9, 28, 9, 30));
      // Cliente e local preservados nos campos existentes do AgendaBlock.
      expect(blocks.single.notes, contains('Local: Escritório'));
      expect(blocks.single.notes, contains('Cliente: Daniella'));

      // EXECUTE + VERIFY: o resumo mostrado antes é exatamente o payload que
      // ficou gravado na agenda.
      expect(
        PlayAgendaEventSummary.confirmation(
          title: blocks.single.title,
          start: blocks.single.start,
          end: blocks.single.end,
          venue: 'Escritório',
        ),
        preview.replyText,
      );
    });

    test('término informado com conector de várias palavras não é descartado',
        () async {
      final h = _Harness();
      await h.warmUp();

      final preview = await h.pipeline.process(
        'Agenda uma reunião das 8h até as 9h30 em 28/09/2026',
      );

      // Não pergunta de novo o que o usuário já informou.
      expect(preview.replyText, isNot(contains('horário de término')));
      expect(preview.replyText, contains('08:00'));
      expect(preview.replyText, contains('09:30'));
    });

    test('horário truncado é perguntado de novo, nunca completado', () async {
      final h = _Harness();
      await h.warmUp();

      await h.pipeline.process('Agenda uma reunião em 28/09/2026 das 8:00');
      final truncated = await h.pipeline.process('até 9:3');

      expect(truncated.replyText, contains('horário de término'));
      expect(truncated.replyText, isNot(contains('09:00')));
      expect(truncated.replyText, isNot(contains('Posso criar')));
      expect(await h.persisted(), isEmpty);
    });
  });

  group('CAMADA 2 — nenhuma regressão nas consultas', () {
    test('pergunta de leitura continua sendo respondida pela agenda real',
        () async {
      final h = _Harness();
      await h.warmUp();

      final reply = await h.pipeline.process('Como está minha agenda hoje?');

      expect(reply.replyText, contains('Passagem de som Rancho'));
      expect(reply.replyText, isNot(contains('Posso criar')));
      expect(await h.persisted(), isEmpty);
    });

    test('pergunta de leitura com "livre/amanhã" não vira ação', () async {
      final h = _Harness();
      await h.warmUp();

      final reply = await h.pipeline.process('O que tenho amanhã?');

      expect(reply.replyText, isNot(contains('Qual será o nome do evento')));
      expect(reply.replyText, isNot(contains('Posso criar')));
      expect(await h.persisted(), isEmpty);
    });

    test('conversa casual mantém o comportamento anterior', () async {
      final h = _Harness();
      await h.warmUp();

      await h.pipeline.process('Como está minha agenda hoje?');
      final reply = await h.pipeline.process('qual a previsão do tempo?');

      // FASE CONVERSACIONAL — o assunto fora do ERP continua sem ser capturado
      // por uma ação de agenda; a resposta é a mesma fala humana de quando o DJ
      // não tem o que responder.
      expectConversationalReply(reply.replyText);
      expect(reply.replyText, isNot(contains('Posso criar')));
    });
  });
}
