import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:eventpro/features/agenda/models/agenda_block.dart';
import 'package:eventpro/features/agenda/providers/agenda_blocks_provider.dart';

import 'agenda_test_helpers.dart';
import 'fakes/fake_agenda_block_repository.dart';

AgendaBlock _sampleBlock({
  String id = 'block-1',
  String title = 'Bloqueio original',
  AgendaBlockKind kind = AgendaBlockKind.block,
}) {
  return AgendaBlock(
    id: id,
    title: title,
    notes: 'Observação original',
    start: DateTime(2026, 8, 20, 8, 0),
    end: DateTime(2026, 8, 20, 12, 0),
    createdAt: DateTime(2026, 8, 1),
    updatedAt: DateTime(2026, 8, 1),
    kind: kind,
  );
}

void main() {
  group('NewAgendaBlockScreen - criação', () {
    testWidgets('valida campos obrigatórios', (tester) async {
      await pumpAgendaApp(tester, initialLocation: '/agenda/new');

      await tapAgendaSaveButton(tester);

      expect(find.text('Informe um título para o compromisso'), findsOneWidget);
      expect(find.text('Informe o início do compromisso'), findsOneWidget);
      expect(find.text('Informe o fim do compromisso'), findsOneWidget);
    });

    testWidgets('cria bloqueio e retorna para a agenda com feedback', (
      tester,
    ) async {
      await pumpAgendaApp(tester, initialLocation: '/agenda');

      await tester.tap(find.byKey(const Key('agenda_new_commitment_button')));
      await tester.pumpAndSettle();

      await fillAgendaBlockForm(tester, title: 'Ensaio geral');
      await tapAgendaSaveButton(tester);

      expect(find.text('Bloqueio criado com sucesso'), findsOneWidget);
      expect(find.text('Ensaio geral'), findsOneWidget);
      // A Agenda do Dia (cards) + a assistente conversacional estão presentes.
      expect(find.byKey(const Key('agenda_query_field')), findsOneWidget);
    });

    testWidgets('protege contra duplo clique ao salvar', (tester) async {
      final repository = FakeAgendaBlockRepository();
      final container = await pumpAgendaApp(
        tester,
        initialLocation: '/agenda/new',
        repository: repository,
      );

      await fillAgendaBlockForm(tester, title: 'Bloqueio único');

      final saveButton = find.byKey(const Key('agenda_block_save_button'));
      await tester.ensureVisible(saveButton);
      await tester.pumpAndSettle();

      await tester.tap(saveButton);
      await tester.tap(saveButton, warnIfMissed: false);
      await tester.pumpAndSettle();

      final blocks = container.read(agendaBlocksProvider).value ?? const [];
      expect(blocks.where((b) => b.title == 'Bloqueio único').length, 1);
    });

    testWidgets('não navega e exibe erro quando o salvamento falha', (
      tester,
    ) async {
      final repository = FakeAgendaBlockRepository()
        ..shouldFailOnNextOperation = true;

      await pumpAgendaApp(
        tester,
        initialLocation: '/agenda/new',
        repository: repository,
      );

      await fillAgendaBlockForm(tester, title: 'Bloqueio com falha');
      await tapAgendaSaveButton(tester);

      expect(
        find.text('Não foi possível salvar o bloqueio. Tente novamente.'),
        findsOneWidget,
      );
      expect(find.byKey(const Key('agenda_block_title_field')), findsOneWidget);
      // Permanecer no formulário: a Central de Operações (assistente IA da
      // agenda) não é exibida.
      expect(find.byKey(const Key('agenda_query_field')), findsNothing);
    });
  });

  group('NewAgendaBlockScreen - edição', () {
    testWidgets('carrega os dados existentes do bloqueio', (tester) async {
      await pumpAgendaApp(
        tester,
        blocks: [_sampleBlock()],
        today: DateTime(2026, 8, 20, 8),
        initialLocation: '/agenda/block-1/edit',
      );

      final titleField = find.descendant(
        of: find.byKey(const Key('agenda_block_title_field')),
        matching: find.byType(TextFormField),
      );
      expect(
        tester.widget<TextFormField>(titleField).controller?.text,
        'Bloqueio original',
      );
    });

    testWidgets('salva alterações e retorna à agenda com feedback', (
      tester,
    ) async {
      await pumpAgendaApp(
        tester,
        blocks: [_sampleBlock()],
        today: DateTime(2026, 8, 20, 8),
        initialLocation: '/agenda/block-1/edit',
      );

      await tester.enterText(
        find.byKey(const Key('agenda_block_title_field')),
        'Bloqueio atualizado',
      );
      await tapAgendaSaveButton(tester);
      await tester.pump();
      await tester.pump();
      await tester.pump();

      expect(find.text('Bloqueio atualizado com sucesso'), findsOneWidget);
      expect(
        inAgendaDayPanel(find.text('Bloqueio atualizado')),
        findsOneWidget,
      );
    });
  });

  group('NewAgendaBlockScreen - tipo do compromisso', () {
    testWidgets('cria um evento real como EVENTO, não como bloqueio', (
      tester,
    ) async {
      final container = await pumpAgendaApp(
        tester,
        initialLocation: '/agenda/new',
      );

      expect(find.text('Novo bloqueio'), findsOneWidget);

      await tester.tap(find.text('Evento'));
      await tester.pumpAndSettle();

      expect(find.text('Novo evento'), findsOneWidget);

      await fillAgendaBlockForm(
        tester,
        title: 'INAUGURACAO IGREJA MATRIZ',
      );
      await tapAgendaSaveButton(tester);

      final blocks = container.read(agendaBlocksProvider).value ?? const [];
      final created = blocks.singleWhere(
        (b) => b.title == 'INAUGURACAO IGREJA MATRIZ',
      );
      expect(created.kind, AgendaBlockKind.event);
    });

    testWidgets('editar um evento abre "Editar evento" e preserva o tipo', (
      tester,
    ) async {
      final container = await pumpAgendaApp(
        tester,
        blocks: [
          _sampleBlock(
            title: 'LEILAO DO AMOR - ZEBU LEILÕES',
            kind: AgendaBlockKind.event,
          ),
        ],
        today: DateTime(2026, 8, 20, 8),
        initialLocation: '/agenda/block-1/edit',
      );

      // Um evento nunca é apresentado como bloqueio ao editar.
      expect(find.text('Editar evento'), findsOneWidget);
      expect(find.text('Editar bloqueio'), findsNothing);

      await tester.enterText(
        find.byKey(const Key('agenda_block_title_field')),
        'LEILAO DO AMOR - ZEBU LEILOES',
      );
      await tapAgendaSaveButton(tester);
      await tester.pump();
      await tester.pump();
      await tester.pump();

      final saved = (container.read(agendaBlocksProvider).value ?? const [])
          .singleWhere((b) => b.id == 'block-1');
      expect(saved.kind, AgendaBlockKind.event);
      expect(saved.title, 'LEILAO DO AMOR - ZEBU LEILOES');
    });

    testWidgets('editar um bloqueio continua abrindo "Editar bloqueio"', (
      tester,
    ) async {
      await pumpAgendaApp(
        tester,
        blocks: [_sampleBlock()],
        today: DateTime(2026, 8, 20, 8),
        initialLocation: '/agenda/block-1/edit',
      );

      expect(find.text('Editar bloqueio'), findsOneWidget);
    });
  });
}
