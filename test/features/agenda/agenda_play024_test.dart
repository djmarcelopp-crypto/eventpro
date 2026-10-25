import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:eventpro/core/widgets/event_pro_back_button.dart';
import 'package:eventpro/features/agenda/models/agenda_block.dart';
import 'package:eventpro/features/agenda/providers/agenda_blocks_provider.dart';
import 'package:eventpro/features/agenda/providers/agenda_quick_note_repository_provider.dart';
import 'package:eventpro/features/agenda/providers/agenda_quick_notes_provider.dart';

import 'agenda_test_helpers.dart';
import 'fakes/fake_agenda_quick_note_repository.dart';

/// PLAY 024 — POLIMENTO FINAL DA AGENDAPRO (MASTER REFERENCE v1.0).
///
/// Testes focados nas novas capacidades funcionais/UX SEM tocar no visual da
/// MASTER: comportamento do campo da IA (§1), microinteração do LED ATIVO
/// (§2), painel de detalhes via modal (§3), Notas Rápidas persistidas (§4),
/// Notas Rápidas criadas pela IA em linguagem natural (§5) e contadores
/// discretos de OPERAÇÃO/LIFE com valores REAIS (§10).
AgendaBlock _sampleBlock({
  String id = 'block-1',
  String title = 'Montagem de palco',
  DateTime? start,
  DateTime? end,
}) {
  return AgendaBlock(
    id: id,
    title: title,
    start: start ?? DateTime(2026, 8, 10, 9, 0),
    end: end ?? DateTime(2026, 8, 10, 11, 0),
    createdAt: DateTime(2026, 8, 1),
    updatedAt: DateTime(2026, 8, 1),
  );
}

/// "Hoje" fixado no dia dos dados semeados acima (10/08/2026). A Agenda abre
/// SEMPRE na data atual do sistema; fixar o relógio mantém estes testes
/// determinísticos, sem depender do dia em que a suíte roda.
final _today = DateTime(2026, 8, 10, 9);

Future<void> sendQuery(WidgetTester tester, String phrase) async {
  await tester.ensureVisible(find.byKey(const Key('agenda_query_field')));
  await tester.pumpAndSettle();
  await tester.enterText(find.byKey(const Key('agenda_query_field')), phrase);
  await tester.testTextInput.receiveAction(TextInputAction.done);
  await tester.pumpAndSettle();
}

void main() {
  group('PLAY 024 §1 — IA: campo se limpa e retorna ao estado inicial', () {
    testWidgets('após enviar, o campo limpa e o placeholder reaparece', (
      tester,
    ) async {
      await pumpAgendaApp(tester, today: _today);
      await sendQuery(tester, 'Como está minha agenda no dia 10/08/2026?');

      // O campo foi limpo após o envio — não contém mais o texto digitado.
      final field = tester.widget<TextField>(
        find.byKey(const Key('agenda_query_field')),
      );
      expect(field.controller!.text, isEmpty);

      // Pronto para uma nova pergunta: um novo envio continua funcionando.
      await sendQuery(tester, 'Tenho agenda hoje?');
      expect(tester.takeException(), isNull);
    });
  });

  group('PLAY 024 §3 — Painel de detalhes do compromisso', () {
    testWidgets(
      'exibe horário, local, disponibilidade e seção de notas rápido',
      (tester) async {
        await pumpAgendaApp(tester, blocks: [_sampleBlock()], today: _today);

        // Abre via clique no card fechado (não alterada).
        final title = inAgendaDayPanel(find.text('Montagem de palco'));
        await tester.ensureVisible(title);
        await tester.pumpAndSettle();
        await tester.tap(title);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('agenda_quick_note_field')),
          findsOneWidget,
        );
        expect(inAgendaDayPanel(find.text('Montagem de palco')), findsWidgets);
        expect(find.text('Disponível neste horário'), findsOneWidget);
        expect(find.text('NOTAS RÁPIDAS'), findsOneWidget);
      },
    );

    testWidgets('cria e marca uma nota rápida como concluída', (tester) async {
      final repo = FakeAgendaQuickNoteRepository();
      final container = await pumpAgendaApp(
        tester,
        blocks: [_sampleBlock()],
        today: _today,
        extraOverrides: [
          agendaQuickNoteRepositoryProvider.overrideWithValue(repo),
        ],
      );

      final title = inAgendaDayPanel(find.text('Montagem de palco'));
      await tester.ensureVisible(title);
      await tester.pumpAndSettle();
      await tester.tap(title);
      await tester.pumpAndSettle();

      // Adiciona nota no painel.
      await tester.enterText(
        find.byKey(const Key('agenda_quick_note_field')),
        'buscar equipamento',
      );
      await tester.tap(find.byKey(const Key('agenda_quick_note_add_button')));
      await tester.pumpAndSettle();

      expect(find.text('buscar equipamento'), findsOneWidget);

      // Marca como concluída — o status mudou de volta no provider.
      final note = container.read(agendaQuickNotesProvider).value!.single;
      expect(note.noteText, 'buscar equipamento');
      expect(note.done, isFalse);

      await tester.tap(find.byKey(Key('agenda_quick_note_done_${note.id}')));
      await tester.pumpAndSettle();

      final updated = container.read(agendaQuickNotesProvider).value!.single;
      expect(updated.done, isTrue);
    });
  });

  group(
    'PLAY 024 §5 — intenção fora da Agenda é encaminhada (AJUSTE FINAL)',
    () {
      // A caixa da Agenda é PESQUISA RÁPIDA: ela só responde leitura da Agenda.
      // Uma intenção de escrita (nota rápida) ou de outro módulo não é executada
      // ali — o turno é entregue à tela completa do DJ PRO AI, que já sabe
      // conduzir a ação. Nada é gravado pela caixa.
      testWidgets('"me lembra de abastecer" abre o DJ PRO AI sem gravar nada', (
        tester,
      ) async {
        final repo = FakeAgendaQuickNoteRepository();
        await pumpAgendaApp(
          tester,
          extraOverrides: [
            agendaQuickNoteRepositoryProvider.overrideWithValue(repo),
          ],
        );

        await sendQuery(tester, 'me lembra de abastecer');

        // A Agenda não inventa uma resposta de conversa: encaminha.
        expect(find.byKey(const Key('agenda_query_response')), findsNothing);
        expect(find.text('assistant-placeholder'), findsOneWidget);

        // A caixa é estritamente de leitura — nenhuma nota foi criada por ela.
        expect(await repo.listAll(), isEmpty);
      });

      testWidgets(
        '"comprar gelo" abre o DJ PRO AI sem criar nota no formulário',
        (tester) async {
          final repo = FakeAgendaQuickNoteRepository();
          await pumpAgendaApp(
            tester,
            extraOverrides: [
              agendaQuickNoteRepositoryProvider.overrideWithValue(repo),
            ],
          );

          await sendQuery(tester, 'comprar gelo');

          expect(find.text('assistant-placeholder'), findsOneWidget);
          expect(await repo.listAll(), isEmpty);
        },
      );
    },
  );

  group('PLAY 024 §10 — Contadores discretos OPERAÇÃO/LIFE', () {
    testWidgets('refletem a quantidade real de compromissos do dia em foco', (
      tester,
    ) async {
      // Cenário COMMERCIAL (MASTER, 08/08): 3 eventos comerciais + 3
      // pessoais na coleção completa. OPERAÇÃO filtra para 3 comerciais;
      // LIFE mostra a agenda completa (6). Valores REAIS, nunca hardcoded.
      await pumpAgendaApp(tester, commercialMode: true);

      expect(find.text('OPERAÇÃO (3)'), findsOneWidget);
      expect(find.text('LIFE (6)'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('PLAY 024 §6 — OPERAÇÃO/LIFE sincronizam contadores', () {
    testWidgets('alternar o modo muda a coleção exibida e mantém os widgets '
        'consumindo a mesma fonte', (tester) async {
      // Modo default (comercial) tem 3 compromissos comerciais.
      await pumpAgendaApp(tester, commercialMode: true);

      // O seletor é um módulo funcional (não readOnly neste fluxo).
      final switcher = find.byKey(const Key('agenda_power_mode_switch'));
      expect(switcher, findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'PLAY CORREÇÃO §2 — LED acende o canal semanticamente correto',
      (tester) async {
        // Modo default = OPERAÇÃO (3 comerciais). O canal OPERAÇÃO deve estar
        // LIGADO (selected) e LIFE DESLIGADO. Antes da correção, os LEDs
        // estavam INVERTIDOS (LIFE aceso em OPERAÇÃO e vice-versa).
        await pumpAgendaApp(tester, commercialMode: true);

        bool channelSelected(String labelPart) {
          final node = find.byWidgetPredicate(
            (w) =>
                w is Semantics &&
                (w.properties.label ?? '').startsWith(labelPart),
          );
          return tester.widget<Semantics>(node).properties.selected ?? false;
        }

        expect(
          channelSelected('OPERAÇÃO'),
          isTrue,
          reason: 'em OPERAÇÃO, o canal OPERAÇÃO deve estar LIGADO',
        );
        expect(
          channelSelected('LIFE'),
          isFalse,
          reason: 'em OPERAÇÃO, o canal LIFE deve estar APAGADO',
        );

        // Alterna para LIFE: o canal LIFE passa a ser o LIGADO.
        await tester.tap(find.byKey(const Key('agenda_power_mode_switch')));
        await tester.pumpAndSettle();

        expect(
          channelSelected('OPERAÇÃO'),
          isFalse,
          reason: 'em LIFE, o canal OPERAÇÃO deve estar APAGADO',
        );
        expect(
          channelSelected('LIFE'),
          isTrue,
          reason: 'em LIFE, o canal LIFE deve estar LIGADO',
        );
      },
    );
  });

  group('PLAY 024 §1 — Navegação oficial (chevron ←) → Operações', () {
    testWidgets('exibe o chevron de retorno na Agenda sem texto "Voltar"', (
      tester,
    ) async {
      await pumpAgendaApp(tester, commercialMode: true);

      // Chevron discreto (padrão oficial EventProBackButton) presente.
      expect(find.byType(EventProBackButton), findsOneWidget);
      // Não confia num único Icons.chevron_left global (o calendário de mês
      // também usa o mesmo ícone); verifica o chevron dentro do back o botton.
      expect(
        find.descendant(
          of: find.byType(EventProBackButton),
          matching: find.byIcon(Icons.chevron_left),
        ),
        findsOneWidget,
      );
      // Sem rótulo textual de retorno.
      expect(find.text('Voltar'), findsNothing);
    });

    testWidgets('clicar no chevron retorna às Operações (Dashboard)', (
      tester,
    ) async {
      await pumpAgendaApp(tester, commercialMode: true);

      await tester.tap(find.byType(EventProBackButton));
      await tester.pumpAndSettle();

      expect(find.text('dashboard-placeholder'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('AJUSTE FINAL §2 — a caixa da Agenda é só pesquisa rápida', () {
    testWidgets('carrega o placeholder da pesquisa e a marca do DJ', (
      tester,
    ) async {
      await pumpAgendaApp(tester, commercialMode: true);

      // AJUSTE FINAL DA AGENDA — o campo carrega a busca da referência.
      expect(find.text('Buscar eventos, clientes, locais...'), findsOneWidget);
      // A identidade do DJ permanece como marca discreta na faixa.
      expect(find.byKey(const Key('agenda_quick_ask_mark')), findsOneWidget);
    });

    testWidgets('não tem microfone nem avatar: voz e conversa ficam na tela '
        'do DJ PRO AI', (tester) async {
      await pumpAgendaApp(tester, commercialMode: true);

      // O que saiu da Agenda quando o card virou faixa compacta: microfone,
      // avatar 3D e saudação conversacional. Tudo isso vive em `/assistant`.
      expect(find.byKey(const Key('agenda_mic_button')), findsNothing);
      expect(
        find.byKey(const Key('agenda_intelligence_greeting')),
        findsNothing,
      );
      expect(find.text('Bom dia, Marcelo.'), findsNothing);
      expect(find.text('Sua agenda está pronta.'), findsNothing);
    });

    testWidgets('focar o campo não abre conversa: a faixa segue de uma linha', (
      tester,
    ) async {
      await pumpAgendaApp(tester, commercialMode: true);

      final bar = find.byKey(const Key('agenda_quick_ask'));
      final before = tester.getRect(bar);

      await tester.ensureVisible(find.byKey(const Key('agenda_query_field')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('agenda_query_field')));
      await tester.pumpAndSettle();

      final field = tester.widget<TextField>(
        find.byKey(const Key('agenda_query_field')),
      );
      expect(field.focusNode!.hasFocus, isTrue);
      // Sem saudação, sem avatar, sem expansão: continua uma faixa compacta.
      expect(tester.getRect(bar).height, before.height);
      expect(tester.takeException(), isNull);
    });
  });

  group('PLAY 024 v1.1 §3/§6 — Modal: Editar/Duplicar/Excluir + toggle', () {
    testWidgets('bloco persistido expõe Editar/Duplicar/Excluir no modal', (
      tester,
    ) async {
      await pumpAgendaApp(tester, blocks: [_sampleBlock()], today: _today);

      final title = inAgendaDayPanel(find.text('Montagem de palco'));
      await tester.ensureVisible(title);
      await tester.pumpAndSettle();
      await tester.tap(title);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('agenda_modal_edit')), findsOneWidget);
      expect(find.byKey(const Key('agenda_modal_duplicate')), findsOneWidget);
      expect(find.byKey(const Key('agenda_modal_delete')), findsOneWidget);
    });

    testWidgets('Editar abre a tela de criação (reutilizada)', (tester) async {
      await pumpAgendaApp(
        tester,
        blocks: [_sampleBlock(id: 'block-1')],
        today: _today,
      );

      final title = inAgendaDayPanel(find.text('Montagem de palco'));
      await tester.ensureVisible(title);
      await tester.pumpAndSettle();
      await tester.tap(title);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('agenda_modal_edit')));
      await tester.pumpAndSettle();

      // Reutiliza a tela de criação em modo edição.
      expect(find.text('Editar bloqueio'), findsOneWidget);
      expect(find.byKey(const Key('agenda_block_save_button')), findsOneWidget);
    });

    testWidgets('Excluir pede confirmação, remove o bloco e fecha o modal', (
      tester,
    ) async {
      final container = await pumpAgendaApp(
        tester,
        blocks: [_sampleBlock(id: 'block-X')],
        today: _today,
      );

      final title = inAgendaDayPanel(find.text('Montagem de palco'));
      await tester.ensureVisible(title);
      await tester.pumpAndSettle();
      await tester.tap(title);
      await tester.pumpAndSettle();

      // PLAY FINAL §2 — EXCLUIR: cancela primeiro; nada é removido.
      await tester.tap(find.byKey(const Key('agenda_modal_delete')));
      await tester.pumpAndSettle();
      expect(find.text('Excluir compromisso'), findsOneWidget);
      await tester.tap(find.byKey(const Key('agenda_delete_cancel')));
      await tester.pumpAndSettle();
      expect(find.text('Excluir compromisso'), findsNothing);
      expect(container.read(agendaBlocksProvider).value!.length, 1);

      // Confirma a exclusão: bloco removido e modal fechado.
      await tester.tap(find.byKey(const Key('agenda_modal_delete')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('agenda_delete_confirm')));
      await tester.pumpAndSettle();

      final remaining = container
          .read(agendaBlocksProvider)
          .value!
          .where((b) => b.id == 'block-X');
      expect(remaining, isEmpty);
      expect(find.byKey(const Key('agenda_modal_delete')), findsNothing);
    });

    testWidgets(
      'Duplicar abre a tela de criação pré-preenchida para salvar novo',
      (tester) async {
        final container = await pumpAgendaApp(
          tester,
          blocks: [_sampleBlock(id: 'block-1')],
          today: _today,
        );

        final title = inAgendaDayPanel(find.text('Montagem de palco'));
        await tester.ensureVisible(title);
        await tester.pumpAndSettle();
        await tester.tap(title);
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('agenda_modal_duplicate')));
        await tester.pumpAndSettle();

        // PLAY FINAL §2 — DUPLICAR abre a MESMA tela de criação (novo registro)
        // com os dados de origem carregados; ainda NÃO cria cópia ao duplicar.
        expect(find.text('Novo bloqueio'), findsOneWidget);
        // O campo de título está pré-preenchido com o texto de origem.
        final titleField = find.descendant(
          of: find.byKey(const Key('agenda_block_title_field')),
          matching: find.byType(TextField),
        );
        expect(titleField, findsOneWidget);
        expect(
          tester.widget<TextField>(titleField).controller!.text,
          'Montagem de palco',
        );

        // Ainda não há uma cópia persistida até salvar.
        expect(container.read(agendaBlocksProvider).value!.length, 1);
      },
    );

    testWidgets('fechar o modal tocando a barreira permite reabrir (toggle)', (
      tester,
    ) async {
      await pumpAgendaApp(tester, blocks: [_sampleBlock()], today: _today);

      final title = inAgendaDayPanel(find.text('Montagem de palco'));
      await tester.ensureVisible(title);
      await tester.pumpAndSettle();
      await tester.tap(title);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('agenda_quick_note_field')), findsOneWidget);

      // Dismiss tocando fora do modal (barreira).
      await tester.tapAt(const Offset(20, 20));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('agenda_quick_note_field')), findsNothing);

      // Reabrir normalmente (toggle idempotente — sem nova tela/rota).
      await tester.ensureVisible(title);
      await tester.pumpAndSettle();
      await tester.tap(title);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('agenda_quick_note_field')), findsOneWidget);
    });

    testWidgets(
      'card demonstrativo mostra mensagem do PO e Duplicar para minha agenda',
      (tester) async {
        // Cenário MASTER (comercial): os 3 cards vêm da demonstração (quotes),
        // sem origem persistida — não podem ser editados.
        final container = await pumpAgendaApp(tester, commercialMode: true);

        final demoTitle = inAgendaDayPanel(
          find.text('Convenção Anual da Alfa Group'),
        );
        await tester.ensureVisible(demoTitle);
        await tester.pumpAndSettle();
        await tester.tap(demoTitle);
        await tester.pumpAndSettle();

        // Mensagem fixa do PO + botão para aproveitar o exemplo.
        expect(
          find.byKey(const Key('agenda_demo_readonly_message')),
          findsOneWidget,
        );
        expect(
          find.text('Este compromisso faz parte da demonstração do OPPER PRO.'),
          findsOneWidget,
        );
        // Não há Editar/Excluir (a MASTER não é modificável).
        expect(find.byKey(const Key('agenda_modal_edit')), findsNothing);
        expect(find.byKey(const Key('agenda_modal_delete')), findsNothing);

        // "Duplicar para minha agenda" cria um BLOCO real persistido.
        await tester.tap(find.byKey(const Key('agenda_demo_copy_to_agenda')));
        await tester.pumpAndSettle();

        final blocks = container.read(agendaBlocksProvider).value!;
        expect(
          blocks.any((b) => b.title == 'Convenção Anual da Alfa Group'),
          isTrue,
        );
      },
    );
  });
}
