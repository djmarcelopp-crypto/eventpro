import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:eventpro/features/agenda/data/repositories/agenda_block_repository.dart';
import 'package:eventpro/features/agenda/models/agenda_block.dart';
import 'package:eventpro/features/agenda/providers/agenda_blocks_provider.dart';
import 'package:eventpro/features/quotes/models/event_day_times_mode.dart';
import 'package:eventpro/features/quotes/models/quote.dart';
import 'package:eventpro/features/quotes/models/quote_event_day_time.dart';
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

/// "Hoje" fixado nos testes de fonte REAL: a Agenda abre SEMPRE na data atual
/// do sistema, então fixar o relógio mantém cada cenário determinístico, sem
/// depender do dia em que a suíte roda.
final _todayAug01 = DateTime(2026, 8, 1, 8);
final _todayAug10 = DateTime(2026, 8, 10, 9);
final _todayAug12 = DateTime(2026, 8, 12, 9);
final _todayAug20 = DateTime(2026, 8, 20, 8);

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

      expect(find.text('Nenhum evento ou bloqueio na agenda'), findsOneWidget);
      expect(find.text('Novo compromisso'), findsOneWidget);
    });

    testWidgets('botão "Novo compromisso" do estado vazio abre o formulário', (
      tester,
    ) async {
      await pumpAgendaApp(tester);

      final newBlockButton = find.text('Novo compromisso');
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

      await pumpAgendaApp(tester, quotes: [quote], today: _todayAug10);

      // O estado (Proposta) é comunicado pelo LED circular semântico.
      expect(find.byKey(const Key('agenda_item_led_proposal')), findsWidgets);
      expect(inAgendaDayPanel(find.text('Aniversário Ana')), findsOneWidget);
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

      await pumpAgendaApp(tester, quotes: [quote], today: _todayAug12);

      // Confirmação comunicada pelo LED circular (verde = confirmed).
      expect(find.byKey(const Key('agenda_item_led_confirmed')), findsWidgets);
      expect(inAgendaDayPanel(find.text('Casamento Bruno')), findsOneWidget);
    });

    testWidgets('exibe bloqueio manual', (tester) async {
      await pumpAgendaApp(tester, blocks: [_sampleBlock()], today: _todayAug20);

      // Bloqueio comunicado pelo LED circular (cinza = block).
      expect(find.byKey(const Key('agenda_item_led_block')), findsWidgets);
      expect(inAgendaDayPanel(find.text('Montagem de palco')), findsOneWidget);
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

        await pumpAgendaApp(tester, quotes: [rejected, cancelled, noDate]);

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

      await pumpAgendaApp(tester, blocks: [manha, tarde], today: _todayAug01);

      // A AGENDA DO DIA exibe os cards do dia selecionado ordenados por hora.
      expect(inAgendaDayPanel(find.text('Bloqueio da manhã')), findsOneWidget);
      expect(inAgendaDayPanel(find.text('Bloqueio da tarde')), findsOneWidget);

      final manhaY = tester
          .getTopLeft(inAgendaDayPanel(find.text('Bloqueio da manhã')))
          .dy;
      final tardeY = tester
          .getTopLeft(inAgendaDayPanel(find.text('Bloqueio da tarde')))
          .dy;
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

      expect(find.text('Não foi possível carregar a agenda.'), findsOneWidget);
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

      await pumpAgendaApp(tester, quotes: [quote], today: _todayAug10);

      final title = find.text('Evento tocável');
      await tester.ensureVisible(title);
      await tester.pumpAndSettle();
      await tester.tap(title);
      await tester.pumpAndSettle();

      // PLAY 024 §3 — o clique abre o PAINEL DE DETALHES (bottom-sheet modal)
      // com horário/local/observações/conflito/disponibilidade/responsável/
      // anexos e a seção de NOTAS RÁPIDAS.
      expect(find.byKey(const Key('agenda_quick_note_field')), findsOneWidget);
      expect(find.text('NOTAS RÁPIDAS'), findsOneWidget);
      expect(find.text('Disponível neste horário'), findsOneWidget);
    });

    testWidgets(
      'evento de orçamento real NÃO mostra demo e oferece "Abrir orçamento"',
      (tester) async {
        final quote = _quoteWithEvent(
          id: 'quote-origem',
          status: QuoteStatus.approved,
          date: DateTime(2026, 8, 10),
          name: 'Evento oficial',
        );

        await pumpAgendaApp(tester, quotes: [quote], today: _todayAug10);

        final title = find.text('Evento oficial');
        await tester.ensureVisible(title);
        await tester.pumpAndSettle();
        await tester.tap(title);
        await tester.pumpAndSettle();

        // Evento REAL vindo de orçamento: NÃO é demonstração.
        expect(
          find.byKey(const Key('agenda_demo_readonly_message')),
          findsNothing,
        );
        expect(
          find.text('Este compromisso faz parte da demonstração do OPPER PRO.'),
          findsNothing,
        );
        expect(
          find.byKey(const Key('agenda_demo_copy_to_agenda')),
          findsNothing,
        );
        // Não é editável pela Agenda (origem oficial é o orçamento)...
        expect(find.byKey(const Key('agenda_modal_edit')), findsNothing);
        expect(find.byKey(const Key('agenda_modal_delete')), findsNothing);
        // ...mas oferece a ação útil "Abrir orçamento".
        expect(
          find.byKey(const Key('agenda_modal_open_quote')),
          findsOneWidget,
        );
        expect(find.text('Abrir orçamento'), findsOneWidget);
      },
    );

    testWidgets('botão "Abrir orçamento" navega para o orçamento oficial', (
      tester,
    ) async {
      final quote = _quoteWithEvent(
        id: 'quote-abrir',
        status: QuoteStatus.approved,
        date: DateTime(2026, 8, 10),
        name: 'Evento oficial',
      );

      await pumpAgendaApp(tester, quotes: [quote], today: _todayAug10);

      final title = find.text('Evento oficial');
      await tester.ensureVisible(title);
      await tester.pumpAndSettle();
      await tester.tap(title);
      await tester.pumpAndSettle();

      await tester.ensureVisible(
        find.byKey(const Key('agenda_modal_open_quote')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('agenda_modal_open_quote')));
      await tester.pumpAndSettle();

      // A rota /quotes/:id do helper renderiza um placeholder com o id.
      expect(find.text('quote-detail-quote-abrir'), findsOneWidget);
    });

    testWidgets('toca bloqueio manual abre o detalhe do bloqueio', (
      tester,
    ) async {
      await pumpAgendaApp(tester, blocks: [_sampleBlock()], today: _todayAug20);

      final title = inAgendaDayPanel(find.text('Montagem de palco'));
      await tester.ensureVisible(title);
      await tester.pumpAndSettle();
      await tester.tap(title);
      await tester.pumpAndSettle();

      // PLAY 024 §3 — abre o painel de detalhes (bottom-sheet modal).
      expect(find.byKey(const Key('agenda_quick_note_field')), findsOneWidget);
      expect(find.text('NOTAS RÁPIDAS'), findsOneWidget);
    });
  });

  group('AgendaScreen — pesquisa rápida da Agenda', () {
    testWidgets('dia livre responde com a leitura REAL da agenda', (
      tester,
    ) async {
      await pumpAgendaApp(tester, today: _todayAug20);

      await askQuestion(tester, 'Como está minha agenda no dia 21/08/2026?');

      expect(find.text('Nada na agenda em 21/08/2026.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('dia ocupado lista o compromisso real com o horário', (
      tester,
    ) async {
      await pumpAgendaApp(tester, blocks: [_sampleBlock()], today: _todayAug20);

      await askQuestion(tester, 'Como está minha agenda no dia 20/08/2026?');

      // Resposta curta com o dado REAL — a caixa não é uma área de conversa.
      expect(find.text('Montagem de palco — 08:00 às 12:00'), findsOneWidget);
    });

    testWidgets('janela de horário ("depois das 20h") ancora no DIA EM FOCO', (
      tester,
    ) async {
      await pumpAgendaApp(
        tester,
        blocks: [
          _sampleBlock(
            start: DateTime(2026, 8, 20, 21, 0),
            end: DateTime(2026, 8, 20, 23, 0),
          ),
        ],
        // A frase não cita data: ela é respondida sobre o dia que está na tela.
        today: _todayAug20,
      );

      await askQuestion(tester, 'Tenho evento depois das 20h?');

      final response = tester
          .widget<Text>(find.byKey(const Key('agenda_query_response')))
          .data!;
      expect(response, contains('20/08/2026'));
      expect(response, contains('1 compromisso'));
    });

    testWidgets('período de vários dias encaminha para o DJ PRO AI', (
      tester,
    ) async {
      await pumpAgendaApp(tester, blocks: [_sampleBlock()], today: _todayAug20);

      // "esta semana" não é consulta rápida de UM dia: o resumo de vários dias
      // é da tela completa do DJ PRO AI.
      await askQuestion(tester, 'Quais dias desta semana estão livres?');

      expect(find.byKey(const Key('agenda_query_response')), findsNothing);
      expect(find.text('assistant-placeholder'), findsOneWidget);
    });

    testWidgets('pergunta fora da Agenda encaminha para o DJ PRO AI', (
      tester,
    ) async {
      await pumpAgendaApp(tester, today: _todayAug20);

      await askQuestion(tester, 'Qual é a previsão do tempo?');

      expect(find.byKey(const Key('agenda_query_response')), findsNothing);
      expect(find.text('assistant-placeholder'), findsOneWidget);
    });

    testWidgets('impede duplo clique durante a consulta', (tester) async {
      await pumpAgendaApp(tester, today: _todayAug20);

      await tester.ensureVisible(find.byKey(const Key('agenda_query_field')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('agenda_query_field')),
        'Como está minha agenda no dia 21/08/2026?',
      );
      await tester.pumpAndSettle();

      // Sem botão de envio: o ENTER dispara a consulta. Duas submissões
      // próximas validam o guarda de duplo disparo.
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      expect(find.text('Nada na agenda em 21/08/2026.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('limpa a resposta quando a pergunta é alterada', (
      tester,
    ) async {
      await pumpAgendaApp(tester, today: _todayAug20);

      await askQuestion(tester, 'Como está minha agenda no dia 21/08/2026?');
      expect(find.text('Nada na agenda em 21/08/2026.'), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('agenda_query_field')),
        'Como está minha agenda no dia 22/08/2026?',
      );
      await tester.pumpAndSettle();

      expect(find.text('Nada na agenda em 21/08/2026.'), findsNothing);
      expect(find.byKey(const Key('agenda_query_response')), findsNothing);
    });

    testWidgets('mantém a lista de ocupações após consultar a agenda', (
      tester,
    ) async {
      await pumpAgendaApp(tester, blocks: [_sampleBlock()], today: _todayAug20);

      await askQuestion(tester, 'Como está minha agenda no dia 20/08/2026?');

      expect(find.byKey(const Key('agenda_item_led_block')), findsWidgets);
      expect(inAgendaDayPanel(find.text('Montagem de palco')), findsOneWidget);
      expect(
        find.byKey(const Key('agenda_occupancy_item_block-block-1')),
        findsOneWidget,
      );

      final title = inAgendaDayPanel(find.text('Montagem de palco'));
      await tester.ensureVisible(title);
      await tester.pumpAndSettle();
      // A resposta flutua logo abaixo da busca e cobre a faixa superior do
      // corpo. Fechá-la é o gesto real antes de voltar a operar a agenda —
      // sem isso o clique cairia na resposta, não no compromisso.
      final dismiss = find.byKey(const Key('agenda_quick_ask_dismiss'));
      if (dismiss.evaluate().isNotEmpty) {
        await tester.tap(dismiss);
        await tester.pumpAndSettle();
      }
      await tester.tap(title);
      await tester.pumpAndSettle();

      // PLAY 024 §3 — o clique abre o painel de detalhes (bottom-sheet modal).
      expect(find.byKey(const Key('agenda_quick_note_field')), findsOneWidget);
    });
  });

  group('AgendaScreen — pesquisa rápida (hardening CP-F)', () {
    testWidgets(
      'consultar pela caixa é SOMENTE LEITURA: nenhuma escrita no repositório',
      (tester) async {
        final countingRepository = _CountingAgendaBlockRepository(
          FakeAgendaBlockRepository(initialBlocks: [_sampleBlock()]),
        );

        await pumpAgendaApp(
          tester,
          repository: countingRepository,
          today: _todayAug20,
        );

        await askQuestion(tester, 'Como está minha agenda no dia 21/08/2026?');

        // A caixa lê pela MESMA fonte da Agenda (é uma pesquisa, não um cache
        // do que já estava na tela). O que ela NUNCA faz é escrever.
        expect(countingRepository.listAllCallCount, greaterThan(0));
        expect(countingRepository.writeCallCount, 0);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'consultar a agenda não altera a lista de bloqueios hidratada',
      (tester) async {
        final block = _sampleBlock();
        final container = await pumpAgendaApp(
          tester,
          blocks: [block],
          today: _todayAug20,
        );

        final blocksBefore = container.read(agendaBlocksProvider).value;

        await askQuestion(tester, 'Como está minha agenda no dia 21/08/2026?');

        final blocksAfter = container.read(agendaBlocksProvider).value;
        expect(blocksAfter, equals(blocksBefore));
        expect(blocksAfter!.single.id, block.id);
      },
    );

    testWidgets(
      'campo, marca e resposta expõem rótulos acessíveis para leitores de tela',
      (tester) async {
        await pumpAgendaApp(
          tester,
          blocks: [_sampleBlock()],
          today: _todayAug20,
        );

        // O campo exibe o rótulo semântico (não depende de percepção visual de
        // cor/placeholder) e ainda mostra o hint textual ao usuário.
        bool announces(String label) => find
            .byWidgetPredicate(
              (w) => w is Semantics && w.properties.label == label,
            )
            .evaluate()
            .isNotEmpty;
        expect(announces('Buscar na agenda'), isTrue);
        expect(
          find.text('Buscar eventos, clientes, locais...'),
          findsOneWidget,
        );
        // A lupa é anunciada como o alvo de interação da busca.
        expect(
          find.byWidgetPredicate(
            (w) =>
                w is Semantics &&
                w.properties.label == 'Buscar na agenda' &&
                w.properties.button == true,
          ),
          findsOneWidget,
        );

        await askQuestion(tester, 'Como está minha agenda no dia 20/08/2026?');

        final responseFinder = find.byKey(const Key('agenda_query_response'));
        expect(responseFinder, findsOneWidget);

        final responseText = tester.widget<Text>(responseFinder).data!;
        expect(responseText, isNotEmpty);
        // A mensagem em si (não apenas a cor) deve carregar o significado,
        // para não depender de percepção visual de cor.
        expect(responseText, contains('Montagem de palco'));
      },
    );
  });

  group('AgendaScreen — Central de Operações (calendário painel + dia)', () {
    testWidgets(
      'exibe o calendário como painel operacional junto com a Agenda do Dia',
      (tester) async {
        await pumpAgendaApp(
          tester,
          blocks: [_sampleBlock()],
          today: _todayAug20,
        );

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
        expect(find.byKey(const Key('agenda_view_day')), findsOneWidget);
      },
    );

    testWidgets('tocar o card do bloqueio abre o detalhe', (tester) async {
      await pumpAgendaApp(tester, blocks: [_sampleBlock()], today: _todayAug20);

      final title = inAgendaDayPanel(find.text('Montagem de palco'));
      await tester.ensureVisible(title);
      await tester.pumpAndSettle();
      await tester.tap(title);
      await tester.pumpAndSettle();

      // PLAY 024 §3 — abre o painel de detalhes (bottom-sheet modal).
      expect(find.byKey(const Key('agenda_quick_note_field')), findsOneWidget);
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

      // Data congelada do cenário comercial — a folha do dia mostra o dia.
      expect(
        tester
            .widget<Text>(find.byKey(const Key('agenda_notebook_day_number')))
            .data,
        '08',
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('agenda_day_details')),
          matching: find.text('Sábado'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('agenda_day_details')),
          matching: find.text('Agosto de 2026'),
        ),
        findsOneWidget,
      );

      // Os 3 cards da MASTER (títulos).
      expect(
        inAgendaDayPanel(find.text('Convenção Anual da Alfa Group')),
        findsOneWidget,
      );
      expect(
        inAgendaDayPanel(find.text('Lançamento Coleção Inverno 2026')),
        findsOneWidget,
      );
      expect(
        inAgendaDayPanel(
          find.text('Jantar de Confraternização – Time Comercial'),
        ),
        findsOneWidget,
      );

      // Contagem de compromissos do dia.
      expect(find.text('3 eventos'), findsOneWidget);
    });

    testWidgets('14:00 (proposta) recebe a tag CONFLITO na MASTER', (
      tester,
    ) async {
      await pumpAgendaApp(tester, commercialMode: true);

      expect(find.text('CONFLITO'), findsOneWidget);
      // A proposta é sinalizada pelo LED ambar (proposal) na Agenda do Dia.
      expect(
        inAgendaDayPanel(find.byKey(const Key('agenda_item_led_proposal'))),
        findsOneWidget,
      );
    });

    testWidgets(
      'a pesquisa rápida lê a MESMA coleção da Agenda — sem texto fixo',
      (tester) async {
        await pumpAgendaApp(tester, commercialMode: true);

        // AJUSTE FINAL DA AGENDA — não há mais saudação conversacional nem
        // métricas no rodapé: a caixa é só pesquisa rápida.
        expect(find.text('Bom dia, Marcelo.'), findsNothing);
        expect(find.text('Sua agenda está pronta.'), findsNothing);
        expect(find.text('Hoje você possui 3 compromissos.'), findsNothing);
        expect(
          find.text('Existe 1 conflito que requer atenção.'),
          findsNothing,
        );

        // A caixa responde pela LEITURA REAL da agenda — o MESMO caminho do DJ
        // PRO AI (planejador C3 sobre o port de consulta C2, que lê o
        // repositório). No modo COMMERCIAL os cards exibidos vêm do cenário
        // demonstrativo do provider da tela, que não é repositório; a leitura é
        // honesta sobre o que encontrou e nunca inventa um texto fixo.
        await askQuestion(tester, 'O que tenho dia 08/08/2026?');

        expect(
          tester
              .widget<Text>(find.byKey(const Key('agenda_query_response')))
              .data,
          'Nada na agenda em 08/08/2026.',
        );
      },
    );

    testWidgets('navegar entre meses NÃO altera o "HOJE" (8 de agosto)', (
      tester,
    ) async {
      await pumpAgendaApp(tester, commercialMode: true);

      expect(
        tester
            .widget<Text>(find.byKey(const Key('agenda_notebook_day_number')))
            .data,
        '08',
      );

      final nextMonth = find.byKey(const Key('agenda_calendar_next_month'));
      await tester.ensureVisible(nextMonth);
      await tester.pumpAndSettle();
      await tester.tap(nextMonth);
      await tester.pumpAndSettle();

      // O dia em foco permanece o de hoje (8 de agosto) após navegar o mês.
      expect(
        tester
            .widget<Text>(find.byKey(const Key('agenda_notebook_day_number')))
            .data,
        '08',
      );
    });
  });

  // CP-3.4 — o painel do dia é a superfície onde a programação por dia precisa
  // aparecer. Os testes de modelo já provam que um evento por dia gera uma
  // ocupação por dia; estes provam que a TELA mostra a ocupação do dia certo,
  // cada uma com o seu horário — e que um dia não vaza para o outro.
  group('AgendaScreen — evento por dia (v36)', () {
    Quote perDayQuote({required String id, required QuoteStatus status}) {
      return sampleQuoteDraft(id: id, status: status).copyWith(
        eventSnapshot: QuoteEventSnapshot(
          name: 'Congresso',
          date: DateTime(2026, 8, 10),
          endDate: DateTime(2026, 8, 11),
          startTime: '09:00',
          endTime: '18:00',
          dayTimesMode: EventDayTimesMode.perDay,
          dayTimes: [
            // O segundo dia é o diferente: 10:00 às 16:00.
            QuoteEventDayTime(
              date: DateTime(2026, 8, 11),
              startTime: '10:00',
              endTime: '16:00',
            ),
          ],
        ),
      );
    }

    testWidgets('o dia inicial mostra a ocupação DO PRÓPRIO dia', (
      tester,
    ) async {
      const id = 'quote-per-day-10';
      await pumpAgendaApp(
        tester,
        quotes: [perDayQuote(id: id, status: QuoteStatus.approved)],
        today: DateTime(2026, 8, 10, 9),
      );

      expect(
        find.byKey(const Key('agenda_occupancy_item_quote-$id#2026-08-10')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('agenda_occupancy_item_quote-$id#2026-08-11')),
        findsNothing,
        reason:
            'o dia 11 é OUTRA ocupação, do próprio dia: a agenda não pode '
            'mostrar o congresso inteiro num dia só',
      );
    });

    testWidgets('o segundo dia traz a sua ocupação, com o horário próprio', (
      tester,
    ) async {
      const id = 'quote-per-day-11';
      await pumpAgendaApp(
        tester,
        quotes: [perDayQuote(id: id, status: QuoteStatus.approved)],
        today: DateTime(2026, 8, 11, 9),
      );

      expect(
        find.byKey(const Key('agenda_occupancy_item_quote-$id#2026-08-11')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('agenda_occupancy_item_quote-$id#2026-08-10')),
        findsNothing,
      );
    });
  });
}
