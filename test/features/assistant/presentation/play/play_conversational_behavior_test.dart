import 'package:eventpro/features/agenda/assistant/local_agenda_action_planner.dart';
import 'package:eventpro/features/agenda/assistant/local_agenda_event_writer.dart';
import 'package:eventpro/features/agenda/assistant/local_agenda_tools.dart';
import 'package:eventpro/features/agenda/data/repositories/agenda_block_repository.dart';
import 'package:eventpro/features/agenda/models/agenda_block.dart';
import 'package:eventpro/features/agenda/providers/agenda_block_repository_provider.dart';
import 'package:eventpro/features/agenda/providers/agenda_blocks_provider.dart';
import 'package:eventpro/features/agenda/utils/agenda_query_service.dart';
import 'package:eventpro/features/assistant/domain/play_conversation/play_conversation.dart';
import 'package:eventpro/features/assistant/domain/play_module_query/play_module_query.dart';
import 'package:eventpro/features/assistant/domain/tool_registry/tool_registry.dart';
import 'package:eventpro/features/assistant/presentation/play/play.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../agenda/fakes/fake_agenda_block_repository.dart';
import '../../../quotes/fakes/fake_quote_repository.dart';
import 'play_reply_expectations.dart';

/// FASE CONVERSACIONAL — os 20 cenários de comportamento pedidos pelo Product
/// Owner, validados de ponta a ponta no pipeline real.
///
/// Os testes verificam **comportamento** (contexto preservado, ausência de
/// jargão, apresentação única, nenhuma ação sem confirmação), não frases soltas:
/// a redação do DJ pode mudar sem quebrar a garantia.
const _today = '2026-07-23';

/// C2 fake: a agenda devolve um compromisso real do dia — com título, janela e
/// local — e pode ser esvaziada para o cenário "consulta sem resultado".
class _AgendaModulePort implements PlayModuleQueryPort {
  bool emptyResults = false;

  @override
  Future<PlayModuleQueryResult> query({
    required PlayModuleQueryRequest request,
    required AssistantCapabilities capabilities,
  }) async {
    if (emptyResults ||
        request.module != PlayModule.agenda ||
        !_coversSeededDay(request)) {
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

  /// A agenda real responde pela janela pedida: o compromisso só existe no dia
  /// semeado, então "e amanhã?" devolve vazio — como na vida real.
  static bool _coversSeededDay(PlayModuleQueryRequest request) {
    final from = request.windowFrom;
    final to = request.windowTo;
    if (from == null || to == null) return true;
    // Calendar-day comparison: the seeded day is 23/07/2026 whatever the
    // timezone of the requested window.
    final seeded = DateTime.utc(2026, 7, 23);
    final windowFrom = DateTime.utc(from.year, from.month, from.day);
    final windowTo = DateTime.utc(to.year, to.month, to.day);
    return !seeded.isBefore(windowFrom) && !seeded.isAfter(windowTo);
  }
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

/// Fail-on-insert repository: the availability check (a read) keeps working,
/// so the failure really happens in the write step.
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

/// Pipeline completo do DJ PRO AI sobre a Agenda real: planner, writer e
/// `AgendaBlocksNotifier` de produção, com a persistência e o provedor de
/// modelo fakes. Nenhum modelo responde — é exatamente o caminho determinístico
/// onde as mensagens técnicas apareciam.
class _Harness {
  _Harness({List<AgendaBlock> initial = const []}) {
    final failing = _InsertFailingRepository(
      FakeAgendaBlockRepository(initialBlocks: initial),
    );
    repository = failing;
    container = ProviderContainer(
      overrides: [agendaBlockRepositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(container.dispose);

    final tools = LocalAgendaTools(
      AgendaQueryService(repository, FakeQuoteRepository()),
    );
    pipeline = PlayLocalPipeline(
      capabilities: AssistantCapabilities.localPlayUi(
        demoFriendly: true,
      ).copyWith(canPlayDiagnosticSurfaces: false, canExecuteCreateEvent: true),
      moduleQueryPort: modulePort,
      agendaTools: tools,
      agendaActions: LocalAgendaActionPlanner(
        tools,
        writer: LocalAgendaEventWriter(
          write: (draft) =>
              container.read(agendaBlocksProvider.notifier).addBlock(draft),
          readAll: repository.listAll,
          clock: () => _now,
        ),
      ),
      clock: () => _now,
    );
  }

  static final _now = DateTime.utc(2026, 7, 23, 12);

  final modulePort = _AgendaModulePort();
  late final _InsertFailingRepository repository;
  late final ProviderContainer container;
  late final PlayLocalPipeline pipeline;

  /// Reproduz o bootstrap do app: o notifier é hidratado da persistência real
  /// antes da conversa começar.
  Future<void> warmUp() async {
    await container.read(agendaBlocksProvider.future);
    container
        .read(agendaBlocksProvider.notifier)
        .hydrate(await repository.listAll());
  }

  Future<String> say(String text) async {
    final result = await pipeline.process(text);
    expectConversationalReply(result.replyText);
    return result.replyText;
  }

  Future<List<AgendaBlock>> persisted() => repository.listAll();
}

void main() {
  group('FASE CONVERSACIONAL — 1..6 conversa social', () {
    test('1 saudação é conversa, não intenção não identificada', () async {
      final h = _Harness();
      final reply = await h.say('oi');

      // Saudação canônica pela hora local (12:00 UTC → "Boa tarde").
      expect(
        reply.toLowerCase(),
        contains(
          PlaySocialReplyComposer.greetingFor(
            DateTime.utc(2026, 7, 23, 12),
          ).toLowerCase(),
        ),
      );
      expect(reply, contains('DJ PRO AI'));
      expect(reply, isNot(contains('Quer que eu consulte algo no OPPER PRO?')));
    });

    test('2 despedida responde como gente', () async {
      final h = _Harness();
      final reply = await h.say('até mais');

      expect(reply.toLowerCase(), contains('até mais'));
    });

    test('3 agradecimento é reconhecido', () async {
      final h = _Harness();
      final reply = await h.say('valeu');

      expect(reply.toLowerCase(), contains('nada'));
    });

    test('4 pergunta social não vira consulta', () async {
      final h = _Harness();
      final reply = await h.say('tudo bem?');

      expect(reply.toLowerCase(), contains('tudo'));
      expect(reply, isNot(contains('Quer que eu consulte algo no OPPER PRO?')));
    });

    test('5 "quem é você?" é respondido sem jargão', () async {
      final h = _Harness();
      final reply = await h.say('quem é você?');

      expect(reply, contains('DJ PRO AI'));
    });

    test('6 "o que você faz?" explica o que o DJ cuida', () async {
      final h = _Harness();
      final reply = (await h.say('o que você faz?')).toLowerCase();

      expect(reply, contains('agenda'));
      expect(reply, contains('orçamento'));
    });
  });

  group('FASE CONVERSACIONAL — 7..12 e 20 memória, follow-ups e consultas', () {
    test('7 contexto multi-turno: evento → onde → que horas', () async {
      final h = _Harness();
      await h.warmUp();

      final first = await h.say('Como está minha agenda hoje?');
      expect(first, contains('Passagem de som Rancho'));

      final place = await h.say('onde é?');
      expect(place, contains('Rancho do Vale'));

      final time = await h.say('que horas?');
      expect(time, contains('17:05'));
      expect(time, contains('18:00'));
    });

    test('8 follow-up "onde?" não reinicia a conversa', () async {
      final h = _Harness();
      await h.warmUp();

      await h.say('Como está minha agenda hoje?');
      final place = await h.say('onde vai ser?');

      expect(place, contains('Rancho do Vale'));
      expect(place, isNot(contains('DJ PRO AI, o assistente')));
    });

    test('9 follow-up "que horas termina?" usa o mesmo compromisso', () async {
      final h = _Harness();
      await h.warmUp();

      await h.say('Como está minha agenda hoje?');
      final end = await h.say('que horas termina?');

      expect(end, contains('18:00'));
    });

    test('10 "e amanhã?" troca a janela temporal, não o assunto', () async {
      final h = _Harness();
      await h.warmUp();

      await h.say('Como está minha agenda hoje?');
      final tomorrow = await h.say('e amanhã?');

      expect(tomorrow.toLowerCase(), contains('amanhã'));
      expect(tomorrow, isNot(contains('Passagem de som Rancho')));
    });

    test('11 consulta sem resultado não vira relatório técnico', () async {
      final h = _Harness();
      await h.warmUp();
      h.modulePort.emptyResults = true;

      final reply = await h.say('Como está minha agenda hoje?');

      expect(reply, isNot(contains('Passagem de som Rancho')));
      expect(reply.toLowerCase(), isNot(contains('nenhum registro')));
    });

    test('12 consulta com resultado responde com os dados reais', () async {
      final h = _Harness();
      await h.warmUp();

      final reply = await h.say('O que tenho hoje?');

      expect(reply, contains('Passagem de som Rancho'));
      expect(reply, contains('17h05'));
    });

    test('20 retomada de contexto depois de um turno social', () async {
      final h = _Harness();
      await h.warmUp();

      await h.say('Como está minha agenda hoje?');
      await h.say('valeu');
      final place = await h.say('onde é?');

      expect(place, contains('Rancho do Vale'));
    });
  });

  group('FASE CONVERSACIONAL — 17..19 apresentação, jargão e assunto', () {
    test('17 a apresentação acontece uma única vez na conversa', () async {
      final h = _Harness();
      final first = await h.say('oi');
      expect(first, contains('Sou o DJ PRO AI'));

      final second = await h.say('tudo bem?');
      expect(second, isNot(contains('Sou o DJ PRO AI')));
    });

    test('18 nenhum jargão técnico aparece em nenhum tipo de turno', () async {
      final h = _Harness();
      await h.warmUp();

      for (final turn in const [
        'oi',
        'tudo bem?',
        'quem é você?',
        'o que você faz?',
        'Como está minha agenda hoje?',
        'onde é?',
        'que horas termina?',
        'e amanhã?',
        'qual a previsão do tempo?',
        'até mais',
      ]) {
        final result = await h.pipeline.process(turn);
        expectConversationalReply(result.replyText, reason: turn);
      }
    });

    test('19 mudança de assunto não repete o evento anterior', () async {
      final h = _Harness();
      await h.warmUp();

      await h.say('Como está minha agenda hoje?');
      final quote = await h.say('Resumo do orçamento ORC-2026-0001');

      expect(quote, isNot(contains('Passagem de som Rancho')));
      expectConversationalReply(quote, reason: 'orçamento');
    });
  });

  group('FASE CONVERSACIONAL — 13..16 criar evento com segurança', () {
    test('13 CREATE_EVENT conduz o fluxo até a gravação real', () async {
      final h = _Harness();
      await h.warmUp();

      final missing = await h.say('Marca um aniversário amanhã às 18h');
      expect(missing.toLowerCase(), contains('término'));
      expect(await h.persisted(), isEmpty);

      final preview = await h.say('21h');
      expect(preview, contains('Posso criar'));
      expect(preview, contains('18:00'));
      expect(preview, contains('21:00'));
      expect(preview, isNot(contains('criado com sucesso')));
      expect(await h.persisted(), isEmpty);

      final created = await h.say('pode');

      expect(created, contains('criado com sucesso'));
      final blocks = await h.persisted();
      expect(blocks, hasLength(1));
      expect(blocks.single.start, DateTime(2026, 7, 24, 18));
      expect(blocks.single.end, DateTime(2026, 7, 24, 21));
    });

    test('14 confirmação é exigida antes de qualquer alteração', () async {
      final h = _Harness();
      await h.warmUp();

      final preview = await h.pipeline.process(
        'Agenda uma reunião amanhã das 14h às 15h',
      );

      expect(preview.altersErp, isFalse);
      expect(preview.executes, isFalse);
      expect(await h.persisted(), isEmpty);
      expectConversationalReply(preview.replyText);

      final created = await h.pipeline.process('sim, pode criar');

      expect(created.altersErp, isTrue);
      expect((await h.persisted()), hasLength(1));
    });

    test('15 recusa não grava nada e não finge sucesso', () async {
      final h = _Harness();
      await h.warmUp();

      await h.say('Agenda uma reunião amanhã das 14h às 15h');
      final denied = await h.say('não, deixa pra lá');

      expect(denied.toLowerCase(), contains('entendido'));
      expect(denied, isNot(contains('criado com sucesso')));
      expect(await h.persisted(), isEmpty);
    });

    test('16 falha de persistência é reportada, nunca escondida', () async {
      final h = _Harness();
      await h.warmUp();

      await h.say('Agenda uma reunião amanhã das 14h às 15h');
      h.repository.failInserts = true;
      final failed = await h.say('pode criar');

      expect(failed, isNot(contains('criado com sucesso')));
      expect(failed.toLowerCase(), contains('não consegui'));
      expect(await h.persisted(), isEmpty);
    });
  });

  group('FASE CONVERSACIONAL — CREATE_EVENT preserva o dia informado', () {
    test('data explícita é respeitada na gravação', () async {
      final h = _Harness();
      await h.warmUp();

      await h.say(
        'Quero agendar um aniversário para 10/10/2026 das 18h às 23h',
      );
      await h.say('pode criar');

      final blocks = await h.persisted();
      expect(blocks, hasLength(1));
      expect(blocks.single.start, DateTime(2026, 10, 10, 18));
      expect(blocks.single.end, DateTime(2026, 10, 10, 23));
    });

    test('compromisso existente não é duplicado nem sobrescrito', () async {
      final h = _Harness(
        initial: [
          _block(
            'b-1',
            'Ensaio',
            DateTime(2026, 7, 24, 14),
            DateTime(2026, 7, 24, 15),
          ),
        ],
      );
      await h.warmUp();

      await h.say('Agenda uma reunião amanhã das 14h às 15h');
      await h.say('pode criar');

      final blocks = await h.persisted();
      expect(blocks.where((b) => b.title == 'Ensaio'), hasLength(1));
    });
  });

  group('CP-1 — fallback vem do registry real de capacidades', () {
    test('o chavão genérico não é mais produzido em nenhum turno', () async {
      final h = _Harness();
      await h.say('oi');

      const turns = [
        'me fala sobre isso',
        'como está o meu financeiro?',
        'quanto tenho para receber?',
        'quais equipes vão trabalhar hoje?',
        'como está o contrato do Rancho?',
      ];
      for (final turn in turns) {
        final reply = await h.say(turn);
        expect(
          reply.trim(),
          isNot(PlayNaturalReplyComposer.nothingToSay),
          reason: 'turno "$turn" caiu no chavão antigo',
        );
        expect(
          reply,
          isNot(contains('Ainda não tenho essa informação por aqui')),
        );
      }
    });

    test(
      'módulo não conectado é dito como não conectado, e não como ausente',
      () async {
        final h = _Harness();
        await h.say('oi');

        final reply = await h.say('como está o meu financeiro?');

        expect(reply, contains('Financeiro'));
        expect(
          reply,
          contains(
            PlayToolRegistry.disconnectedSentence(PlayModule.financialEntry),
          ),
        );
      },
    );

    test('o fallback informa o que o DJ consegue consultar agora', () async {
      final h = _Harness();
      await h.say('oi');

      final reply = await h.say('me fala sobre isso');

      expect(reply, contains('consultar sua agenda'));
      expect(reply, contains('seus orçamentos'));
      expect(reply, contains('seus clientes'));
      expect(reply, contains('seu estoque'));
    });

    test('capability desligada não é prometida na conversa', () async {
      final tools = LocalAgendaTools(
        AgendaQueryService(FakeAgendaBlockRepository(), FakeQuoteRepository()),
      );
      final pipeline = PlayLocalPipeline(
        capabilities: const AssistantCapabilities(
          canExecuteStructuredAgendaRead: true,
          canPlayConversationalBase: true,
        ),
        agendaTools: tools,
        clock: () => DateTime.utc(2026, 7, 23, 12),
      );

      await pipeline.process('oi');
      final result = await pipeline.process('me fala sobre isso');

      expect(result.replyText, contains('consultar sua agenda'));
      expect(result.replyText, isNot(contains('orçamentos')));
      expect(result.replyText, isNot(contains('estoque')));
      expect(result.replyText, isNot(contains('clientes')));
    });

    test('"quem é você?" só promete o que está conectado', () async {
      final h = _Harness();

      // Primeiro turno: a apresentação entra junto, como no app real.
      final reply = await h.say('quem é você?');

      expect(reply, contains('DJ PRO AI'));
      expect(reply, contains('consultar sua agenda'));
      // CP-4: Contratos passou a ser um módulo conectado.
      expect(reply.toLowerCase(), contains('contratos'));
      expect(reply.toLowerCase(), isNot(contains('financeiro')));
    });

    test('"o que você sabe fazer?" também vem do registry', () async {
      final h = _Harness();

      final reply = await h.say('o que você sabe fazer?');

      expect(reply, contains('consultar sua agenda'));
      expect(reply.toLowerCase(), contains('contratos'));
      expect(reply.toLowerCase(), isNot(contains('financeiro')));
    });

    test(
      'abertura sem conversa social também não promete módulo solto',
      () async {
        final h = _Harness();

        final reply = await h.say('me fala sobre isso');

        expect(reply, contains('DJ PRO AI'));
        expect(reply, contains('consultar sua agenda'));
        expect(reply.toLowerCase(), contains('contratos'));
      },
    );

    test('os caminhos que já funcionavam seguem funcionando', () async {
      final h = _Harness();
      await h.warmUp();
      await h.say('oi');

      final agenda = await h.say('como está minha agenda hoje?');
      expectReplyHasSubstance(agenda, reason: 'consulta de agenda');
      expect(agenda, contains('Passagem de som Rancho'));

      final vazio = await h.say('e amanhã?');
      expectConversationalReply(vazio);
      expect(vazio, contains('livre'));
    });
  });

  group('CP-2 — conversa casual e posicionamento', () {
    test('risada e reconhecimento respondem como conversa, nunca no chavão', () async {
      final h = _Harness();
      await h.warmUp();
      await h.say('oi');

      for (final turn in const [
        'kkkk',
        'haha',
        'rsrs',
        'que legal',
        'que bom',
        'show',
        'top',
        'entendi',
        'combinado',
      ]) {
        final result = await h.pipeline.process(turn);
        expectConversationalReply(result.replyText, reason: turn);
        expect(
          PlayConversationalFallback.isFallback(result.replyText),
          isFalse,
          reason: 'turno "$turn" caiu no chavão',
        );
      }
    });

    test('"que legal" não é mais respondido como wellbeing', () async {
      final h = _Harness();
      await h.say('oi');

      final reply = (await h.say('que legal')).toLowerCase();

      // As respostas de wellbeing devolvem a pergunta ("E com você?").
      expect(reply, isNot(contains('e com você')));
      expect(reply, isNot(contains('do seu lado')));
    });

    test('posicionamento cita a janela que o turno anterior mostrou vazia', () async {
      final h = _Harness();
      await h.warmUp();
      await h.say('oi');

      await h.say('Como está minha agenda hoje?');
      final vazio = await h.say('e amanhã?');
      expect(vazio.toLowerCase(), contains('livre'));

      final pos = await h.say('então vou tirar o dia de folga');

      expect(PlayConversationalFallback.isFallback(pos), isFalse);
      expect(pos.toLowerCase(), contains('amanhã'));
    });

    test('posicionamento sem contexto não afirma disponibilidade', () async {
      final h = _Harness();
      await h.say('oi');

      final pos = (await h.say('então vou tirar o dia de folga')).toLowerCase();

      expect(PlayConversationalFallback.isFallback(pos), isFalse);
      expect(pos, isNot(contains('livre')));
      expect(pos, isNot(contains('tranquilo')));
    });

    test('turnos casuais seguidos não repetem a mesma frase', () async {
      final h = _Harness();
      await h.say('oi');

      final first = await h.say('kkkk');
      final second = await h.say('kkkk');

      expect(first, isNot(second));
    });

    test('guarda: saudação com consulta continua no pipeline', () async {
      final h = _Harness();
      await h.warmUp();

      final reply = await h.say('bom dia, como está minha agenda hoje?');

      expect(reply, contains('Passagem de som Rancho'));
    });

    test('guarda: vocabulário social não engole turno operacional', () async {
      final h = _Harness();
      await h.warmUp();
      await h.say('oi');

      for (final turn in const [
        'show do Rancho amanhã',
        'tem show amanhã?',
        'kkkk, o que tenho hoje?',
      ]) {
        final reply = (await h.say(turn)).toLowerCase();

        // Continua sendo a leitura da Agenda, não o reconhecimento casual.
        expect(reply, isNot(contains('que bom')), reason: turn);
        expect(reply, isNot(contains('pois é')), reason: turn);
      }
    });
  });
}
