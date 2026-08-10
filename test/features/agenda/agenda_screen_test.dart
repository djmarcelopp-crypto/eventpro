import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:eventpro/features/agenda/data/repositories/agenda_block_repository.dart';
import 'package:eventpro/features/agenda/models/agenda_block.dart';
import 'package:eventpro/features/agenda/providers/agenda_block_clock_provider.dart';
import 'package:eventpro/features/agenda/providers/agenda_blocks_provider.dart';
import 'package:eventpro/features/quotes/models/quote.dart';
import 'package:eventpro/features/quotes/models/quote_event_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_status.dart';

import '../quotes/quotes_test_helpers.dart';
import 'agenda_test_helpers.dart';
import 'fakes/fake_agenda_block_repository.dart';

class _HangingAgendaBlocksNotifier extends AgendaBlocksNotifier {
  @override
  Future<List<AgendaBlock>> build() {
    return Completer<List<AgendaBlock>>().future;
  }
}

class _ThrowingAgendaBlocksNotifier extends AgendaBlocksNotifier {
  @override
  Future<List<AgendaBlock>> build() async {
    throw Exception('Falha simulada de leitura da agenda');
  }
}

/// CP-F hardening helper: counts calls delegated to a wrapped
/// [AgendaBlockRepository], so tests can prove that querying the Agenda
/// Inteligente never touches the repository (i.e. never reads/writes
/// persisted state) beyond the initial bootstrap/hydration read.
class _CountingAgendaBlockRepository implements AgendaBlockRepository {
  _CountingAgendaBlockRepository(this._delegate);

  final AgendaBlockRepository _delegate;
  int listAllCallCount = 0;
  int writeCallCount = 0;

  @override
  Future<List<AgendaBlock>> listAll() {
    listAllCallCount++;
    return _delegate.listAll();
  }

  @override
  Future<AgendaBlock?> findById(String id) => _delegate.findById(id);

  @override
  Future<void> insert(AgendaBlock block) {
    writeCallCount++;
    return _delegate.insert(block);
  }

  @override
  Future<void> update(AgendaBlock block) {
    writeCallCount++;
    return _delegate.update(block);
  }

  @override
  Future<void> delete(String id) {
    writeCallCount++;
    return _delegate.delete(id);
  }
}

Quote _quoteWithEvent({
  required String id,
  required QuoteStatus status,
  DateTime? date,
  String? startTime,
  String? endTime,
  String? name,
}) {
  return sampleQuoteDraft(id: id, status: status).copyWith(
    eventSnapshot: QuoteEventSnapshot(
      name: name,
      date: date,
      startTime: startTime,
      endTime: endTime,
    ),
  );
}

AgendaBlock _sampleBlock({
  String id = 'block-1',
  String title = 'Montagem de palco',
  DateTime? start,
  DateTime? end,
}) {
  return AgendaBlock(
    id: id,
    title: title,
    start: start ?? DateTime(2026, 8, 20, 8, 0),
    end: end ?? DateTime(2026, 8, 20, 12, 0),
    createdAt: DateTime(2026, 8, 1),
    updatedAt: DateTime(2026, 8, 1),
  );
}

Future<void> askQuestion(WidgetTester tester, String phrase) async {
  await tester.ensureVisible(find.byKey(const Key('agenda_query_field')));
  await tester.pumpAndSettle();
  await tester.enterText(find.byKey(const Key('agenda_query_field')), phrase);
  // MASTER REFERENCE FINAL v1.0: NÃO há botão de envio. A consulta é disparada
  // pelo ENTER (TextInputAction.done / onSubmitted).
  await tester.testTextInput.receiveAction(TextInputAction.done);
  await tester.pumpAndSettle();
}

void main() {
  group('AgendaScreen', () {
    testWidgets('exibe estado vazio quando não há ocupações', (tester) async {
      await pumpAgendaApp(tester);

      expect(
        find.text('Nenhum evento ou bloqueio na agenda'),
        findsOneWidget,
      );
      expect(find.text('Novo bloqueio'), findsOneWidget);
    });

    testWidgets('botão "Novo bloqueio" do estado vazio abre o formulário', (
      tester,
    ) async {
      await pumpAgendaApp(tester);

      final newBlockButton = find.text('Novo bloqueio');
      await tester.ensureVisible(newBlockButton);
      await tester.pumpAndSettle();
      await tester.tap(newBlockButton);
      await tester.pumpAndSettle();

      expect(find.text('Novo bloqueio'), findsOneWidget);
      expect(find.byKey(const Key('agenda_block_title_field')), findsOneWidget);
    });

    testWidgets('exibe orçamento sent como Proposta', (tester) async {
      final quote = _quoteWithEvent(
        id: 'quote-1',
        status: QuoteStatus.sent,
        date: DateTime(2026, 8, 10),
        startTime: '09:00',
        endTime: '11:00',
        name: 'Aniversário Ana',
      );

      await pumpAgendaApp(tester, quotes: [quote]);

      // O estado (Proposta) é comunicado pelo LED circular semântico.
      expect(
        find.byKey(const Key('agenda_item_led_proposal')),
        findsWidgets,
      );
      expect(find.text('Aniversário Ana'), findsOneWidget);
      expect(
        find.byKey(const Key('agenda_occupancy_item_quote-quote-1')),
        findsOneWidget,
      );
    });

    testWidgets('exibe orçamento approved como Confirmado', (tester) async {
      final quote = _quoteWithEvent(
        id: 'quote-2',
        status: QuoteStatus.approved,
        date: DateTime(2026, 8, 12),
        name: 'Casamento Bruno',
      );

      await pumpAgendaApp(tester, quotes: [quote]);

      // Confirmação comunicada pelo LED circular (verde = confirmed).
      expect(
        find.byKey(const Key('agenda_item_led_confirmed')),
        findsWidgets,
      );
      expect(find.text('Casamento Bruno'), findsOneWidget);
    });

    testWidgets('exibe bloqueio manual', (tester) async {
      await pumpAgendaApp(tester, blocks: [_sampleBlock()]);

      // Bloqueio comunicado pelo LED circular (cinza = block).
      expect(
        find.byKey(const Key('agenda_item_led_block')),
        findsWidgets,
      );
      expect(find.text('Montagem de palco'), findsOneWidget);
    });

    testWidgets(
      'ignora orçamentos rejeitados, cancelados ou sem data do evento',
      (tester) async {
        final rejected = _quoteWithEvent(
          id: 'quote-rejected',
          status: QuoteStatus.rejected,
          date: DateTime(2026, 8, 15),
        );
        final cancelled = _quoteWithEvent(
          id: 'quote-cancelled',
          status: QuoteStatus.cancelled,
          date: DateTime(2026, 8, 16),
        );
        final noDate = _quoteWithEvent(
          id: 'quote-no-date',
          status: QuoteStatus.sent,
        );

        await pumpAgendaApp(
          tester,
          quotes: [rejected, cancelled, noDate],
        );

        expect(
          find.text('Nenhum evento ou bloqueio na agenda'),
          findsOneWidget,
        );
      },
    );

    testWidgets('ordena ocupações por hora no dia selecionado', (tester) async {
      final manha = _sampleBlock(
        id: 'block-manha',
        title: 'Bloqueio da manhã',
        start: DateTime(2026, 8, 1, 8, 0),
        end: DateTime(2026, 8, 1, 10, 0),
      );
      final tarde = _sampleBlock(
        id: 'block-tarde',
        title: 'Bloqueio da tarde',
        start: DateTime(2026, 8, 1, 14, 0),
        end: DateTime(2026, 8, 1, 16, 0),
      );

      await pumpAgendaApp(tester, blocks: [manha, tarde]);

      // A AGENDA DO DIA exibe os cards do dia selecionado ordenados por hora.
      expect(find.text('Bloqueio da manhã'), findsOneWidget);
      expect(find.text('Bloqueio da tarde'), findsOneWidget);

      final manhaY = tester.getTopLeft(find.text('Bloqueio da manhã')).dy;
      final tardeY = tester.getTopLeft(find.text('Bloqueio da tarde')).dy;
      expect(manhaY, lessThan(tardeY));
    });

    testWidgets('exibe indicador de carregamento', (tester) async {
      await pumpAgendaApp(
        tester,
        hydrateBlocks: false,
        settleAfterPump: false,
        extraOverrides: [
          agendaBlocksProvider.overrideWith(
            () => _HangingAgendaBlocksNotifier(),
          ),
        ],
      );

      expect(find.byKey(const Key('agenda_loading_indicator')), findsOneWidget);
      expect(find.byKey(const Key('agenda_occupancy_list')), findsNothing);
    });

    testWidgets('exibe estado de erro com opção de tentar novamente', (
      tester,
    ) async {
      await pumpAgendaApp(
        tester,
        hydrateBlocks: false,
        extraOverrides: [
          agendaBlocksProvider.overrideWith(
            () => _ThrowingAgendaBlocksNotifier(),
          ),
        ],
      );

      expect(
        find.text('Não foi possível carregar a agenda.'),
        findsOneWidget,
      );
      expect(find.byKey(const Key('agenda_retry_button')), findsOneWidget);
    });

    testWidgets('toca ocupação de orçamento abre o detalhe do orçamento', (
      tester,
    ) async {
      final quote = _quoteWithEvent(
        id: 'quote-tap',
        status: QuoteStatus.sent,
        date: DateTime(2026, 8, 10),
        name: 'Evento tocável',
      );

      await pumpAgendaApp(tester, quotes: [quote]);

      final title = find.text('Evento tocável');
      await tester.ensureVisible(title);
      await tester.pumpAndSettle();
      await tester.tap(title);
      await tester.pumpAndSettle();

      // PLAY 024 §3 — o clique abre o PAINEL DE DETALHES (bottom-sheet modal)
      // com horário/local/observações/conflito/disponibilidade/responsável/
      // anexos e a seção de NOTAS RÁPIDAS.
      expect(
        find.byKey(const Key('agenda_quick_note_field')),
        findsOneWidget,
      );
      expect(find.text('NOTAS RÁPIDAS'), findsOneWidget);
      expect(find.text('Disponível neste horário'), findsOneWidget);
    });

    testWidgets('toca bloqueio manual abre o detalhe do bloqueio', (
      tester,
    ) async {
      await pumpAgendaApp(tester, blocks: [_sampleBlock()]);

      final title = find.text('Montagem de palco');
      await tester.ensureVisible(title);
      await tester.pumpAndSettle();
      await tester.tap(title);
      await tester.pumpAndSettle();

      // PLAY 024 §3 — abre o painel de detalhes (bottom-sheet modal).
      expect(
        find.byKey(const Key('agenda_quick_note_field')),
        findsOneWidget,
      );
      expect(find.text('NOTAS RÁPIDAS'), findsOneWidget);
    });
  });

  group('AgendaScreen — Agenda Inteligente', () {
    testWidgets('responde consulta de dia livre com agenda vazia', (
      tester,
    ) async {
      await pumpAgendaApp(tester);

      await askQuestion(tester, 'Como está minha agenda no dia 20/08/2026?');

      expect(
        find.text('Sua agenda está livre em 20/08/2026.'),
        findsOneWidget,
      );
      expect(
        find.text('Nenhum evento ou bloqueio na agenda'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('responde consulta de dia parcialmente ocupado', (
      tester,
    ) async {
      final block = _sampleBlock(
        start: DateTime(2026, 8, 20, 9, 0),
        end: DateTime(2026, 8, 20, 11, 0),
      );

      await pumpAgendaApp(tester, blocks: [block]);

      await askQuestion(tester, 'Como está minha agenda no dia 20/08/2026?');

      expect(
        find.text(
          'Sua agenda está parcialmente ocupada em 20/08/2026. '
          'Existe 1 ocupação.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('responde consulta de semana com resumo de dias', (
      tester,
    ) async {
      final busyDay = _sampleBlock(
        title: 'Bloqueio da semana',
        start: DateTime(2026, 8, 19, 0, 0),
        end: DateTime(2026, 8, 20, 0, 0),
      );

      await pumpAgendaApp(
        tester,
        blocks: [busyDay],
        extraOverrides: [
          agendaBlockClockProvider.overrideWithValue(
            () => DateTime(2026, 8, 19, 10, 0),
          ),
        ],
      );

      await askQuestion(tester, 'Quais dias desta semana estão livres?');

      expect(
        find.text('Nesta semana: 6 dias livres e 1 ocupado.'),
        findsOneWidget,
      );
    });

    testWidgets('mostra erro para pergunta ambígua', (tester) async {
      await pumpAgendaApp(tester);

      await askQuestion(tester, 'Tenho agenda hoje ou amanhã?');

      expect(
        find.text(
          'Não entendi exatamente o que você quis perguntar — a frase '
          'tem mais de uma interpretação possível. Pode reformular de '
          'forma mais específica (ex.: "Tenho agenda livre no sábado?")?',
        ),
        findsOneWidget,
      );
    });

    testWidgets('mostra erro para pergunta não suportada', (tester) async {
      await pumpAgendaApp(tester);

      await askQuestion(tester, 'Qual é a previsão do tempo?');

      expect(
        find.text(
          'Ainda não sei responder esse tipo de pergunta sobre a agenda. '
          'Tente perguntar sobre um dia, uma semana, um mês ou um '
          'intervalo de datas específico.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('impede duplo clique durante a consulta', (tester) async {
      await pumpAgendaApp(tester);

      await tester.ensureVisible(find.byKey(const Key('agenda_query_field')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('agenda_query_field')),
        'Como está minha agenda no dia 20/08/2026?',
      );
      await tester.pumpAndSettle();

      // MASTER FINAL: sem botão de envio — ENTER dispara a consulta. Realiza
      // DUAS submissões próximas para validar o guarda de duplo disparo.
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      expect(
        find.text('Sua agenda está livre em 20/08/2026.'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('limpa a resposta quando a pergunta é alterada', (
      tester,
    ) async {
      await pumpAgendaApp(tester);

      await askQuestion(tester, 'Como está minha agenda no dia 20/08/2026?');
      expect(
        find.text('Sua agenda está livre em 20/08/2026.'),
        findsOneWidget,
      );

      await tester.enterText(
        find.byKey(const Key('agenda_query_field')),
        'Como está minha agenda no dia 21/08/2026?',
      );
      await tester.pumpAndSettle();

      expect(
        find.text('Sua agenda está livre em 20/08/2026.'),
        findsNothing,
      );
      expect(find.byKey(const Key('agenda_query_response')), findsNothing);
    });

    testWidgets('mantém a lista de ocupações após consultar a agenda', (
      tester,
    ) async {
      await pumpAgendaApp(tester, blocks: [_sampleBlock()]);

      await askQuestion(tester, 'Como está minha agenda no dia 20/08/2026?');

      expect(
        find.byKey(const Key('agenda_item_led_block')),
        findsWidgets,
      );
      expect(find.text('Montagem de palco'), findsOneWidget);
      expect(
        find.byKey(const Key('agenda_occupancy_item_block-block-1')),
        findsOneWidget,
      );

      final title = find.text('Montagem de palco');
      await tester.ensureVisible(title);
      await tester.pumpAndSettle();
      await tester.tap(title);
      await tester.pumpAndSettle();

      // PLAY 024 §3 — o clique abre o painel de detalhes (bottom-sheet modal).
      expect(
        find.byKey(const Key('agenda_quick_note_field')),
        findsOneWidget,
      );
    },
    );
  });

  group('AgendaScreen — Agenda Inteligente (hardening CP-F)', () {
    testWidgets(
      'consultar a agenda não realiza nenhuma leitura ou escrita adicional '
      'no repositório de bloqueios',
      (tester) async {
        final countingRepository = _CountingAgendaBlockRepository(
          FakeAgendaBlockRepository(initialBlocks: [_sampleBlock()]),
        );

        await pumpAgendaApp(tester, repository: countingRepository);

        final callsAfterBootstrap = countingRepository.listAllCallCount;

        await askQuestion(tester, 'Como está minha agenda no dia 20/08/2026?');
        await askQuestion(tester, 'Quais dias desta semana estão livres?');
        await askQuestion(tester, 'Qual é a previsão do tempo?');

        expect(countingRepository.listAllCallCount, callsAfterBootstrap);
        expect(countingRepository.writeCallCount, 0);
      },
    );

    testWidgets(
      'consultar a agenda não altera a lista de bloqueios hidratada',
      (tester) async {
        final block = _sampleBlock();
        final container = await pumpAgendaApp(tester, blocks: [block]);

        final blocksBefore = container.read(agendaBlocksProvider).value;

        await askQuestion(tester, 'Como está minha agenda no dia 20/08/2026?');

        final blocksAfter = container.read(agendaBlocksProvider).value;
        expect(blocksAfter, equals(blocksBefore));
        expect(blocksAfter!.single.id, block.id);
      },
    );

    testWidgets(
      'campo, botão e resposta expõem rótulos acessíveis para leitores de tela',
      (tester) async {
        await pumpAgendaApp(tester, blocks: [_sampleBlock()]);

        // O campo exibe o rótulo semântico (não depende de percepção visual de
        // cor/placeholder) e ainda mostra o hint textual ao usuário.
        expect(
          find.bySemanticsLabel('Pergunta'),
          findsOneWidget,
        );
        // PLAY 024 v1.1 §2 — placeholder conversacional do campo.
        expect(
          find.text('Pergunte sobre sua agenda...'),
          findsOneWidget,
        );

        await askQuestion(tester, 'Como está minha agenda no dia 20/08/2026?');

        final responseFinder = find.byKey(const Key('agenda_query_response'));
        expect(responseFinder, findsOneWidget);

        final responseText = tester.widget<Text>(responseFinder).data!;
        expect(responseText, isNotEmpty);
        // A mensagem em si (não apenas a cor) deve carregar o significado,
        // para não depender de percepção visual de cor.
        expect(responseText, contains('Sua agenda está'));
      },
    );
  });

  group('AgendaScreen — Central de Operações (calendário painel + dia)', () {
    testWidgets('exibe o calendário como painel operacional junto com a Agenda do Dia', (
      tester,
    ) async {
      await pumpAgendaApp(tester, blocks: [_sampleBlock()]);

      // MASTER REFERENCE FINAL v1.0: calendário e Agenda do Dia são exibidos
      // juntos — Agenda + legenda na coluna ESQUERDA; Calendário no topo da
      // coluna DIREITA (com a Agenda Pro Intelligence abaixo). O seletor
      // "Dia | Mês | Lista" está presente (Dia é o estado disponível; Mês/Lista
      // aparecem disabled — previsto, não implementado).
      expect(find.byKey(const Key('agenda_calendar')), findsOneWidget);
      expect(
        find.byKey(const Key('agenda_occupancy_item_block-block-1')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('agenda_view_mode_toggle')),
        findsOneWidget,
      );
      expect(find.text('Dia'), findsOneWidget);
    });

    testWidgets('tocar o card do bloqueio abre o detalhe', (tester) async {
      await pumpAgendaApp(tester, blocks: [_sampleBlock()]);

      final title = find.text('Montagem de palco');
      await tester.ensureVisible(title);
      await tester.pumpAndSettle();
      await tester.tap(title);
      await tester.pumpAndSettle();

      // PLAY 024 §3 — abre o painel de detalhes (bottom-sheet modal).
      expect(
        find.byKey(const Key('agenda_quick_note_field')),
        findsOneWidget,
      );
    });

    testWidgets('painel não lança erro com agenda vazia', (tester) async {
      await pumpAgendaApp(tester);

      expect(find.text('Nenhum evento ou bloqueio na agenda'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('AgendaScreen — Modo MASTER (COMMERCIAL) 08/08', () {
    testWidgets('abre no cenário comercial com os 3 eventos da MASTER', (
      tester,
    ) async {
      await pumpAgendaApp(tester, commercialMode: true);

      // Data congelada do cenário comercial.
      expect(find.text('SÁBADO, 8 DE AGOSTO'), findsOneWidget);

      // Os 3 cards da MASTER (títulos).
      expect(
        find.text('Convenção Anual da Alfa Group'),
        findsOneWidget,
      );
      expect(
        find.text('Lançamento Coleção Inverno 2026'),
        findsOneWidget,
      );
      expect(
        find.text('Jantar de Confraternização – Time Comercial'),
        findsOneWidget,
      );

      // Contagem de compromissos do dia.
      expect(find.text('3 compromisso(s) neste dia'), findsOneWidget);
    });

    testWidgets('14:00 (proposta) recebe a tag CONFLITO na MASTER', (
      tester,
    ) async {
      await pumpAgendaApp(tester, commercialMode: true);

      expect(find.text('CONFLITO'), findsOneWidget);
      // A proposta é sinalizada pelo LED ambar (proposal).
      expect(
        find.byKey(const Key('agenda_item_led_proposal')),
        findsOneWidget,
      );
    });

    testWidgets('IA sincroniza com a Agenda (mesma coleção) — sem texto fixo', (
      tester,
    ) async {
      await pumpAgendaApp(tester, commercialMode: true);

      // PLAY 024 v1.1 §2 — saudação enxuta e conversacional (similar a
      // ChatGPT); as métricas foram movidas para a própria Agenda.
      expect(find.text('Bom dia, Marcelo.'), findsOneWidget);
      expect(find.text('Sua agenda está pronta.'), findsOneWidget);
      // A saudação anterior (com métricas) não existe mais.
      expect(find.text('Hoje você possui 3 compromissos.'), findsNothing);
      expect(find.text('Existe 1 conflito que requer atenção.'), findsNothing);
    });

    testWidgets('navegar entre meses NÃO altera o "HOJE" (8 de agosto)', (
      tester,
    ) async {
      await pumpAgendaApp(tester, commercialMode: true);

      expect(find.text('SÁBADO, 8 DE AGOSTO'), findsOneWidget);

      await tester.tap(find.byKey(const Key('agenda_next_month_button')));
      await tester.pumpAndSettle();

      // "HOJE" permanece independente (8 de agosto) após navegação de mês.
      expect(find.text('SÁBADO, 8 DE AGOSTO'), findsOneWidget);
    });
  });
}
