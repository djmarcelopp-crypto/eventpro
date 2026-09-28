import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:eventpro/features/quotes/models/proposal_template.dart';
import 'package:eventpro/features/quotes/pick_proposal_template_screen.dart';

void main() {
  Widget wrap(ProposalTemplate? initial) {
    return MaterialApp(
      theme: ThemeData(
        colorScheme: const ColorScheme.dark(),
        scaffoldBackgroundColor: const Color(0xFF121212),
      ),
      home: PickProposalTemplateScreen(initial: initial),
    );
  }

  group('PickProposalTemplateScreen', () {
    testWidgets('exibe título e novo subtítulo de IA', (tester) async {
      await tester.pumpWidget(wrap(null));

      expect(find.byKey(const Key('proposal_template_screen')), findsOneWidget);
      expect(find.text('Qual modelo de proposta?'), findsOneWidget);
      expect(
        find.text(
          'A IA recomenda automaticamente o melhor modelo para cada cliente.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('exibe os quatro modelos sem numeração', (tester) async {
      await tester.pumpWidget(wrap(null));

      expect(find.text('Essencial'), findsWidgets);
      expect(find.text('Executiva'), findsWidgets);
      expect(find.text('Institucional'), findsWidgets);
      expect(find.text('Signature'), findsWidgets);

      expect(find.text('01'), findsNothing);
      expect(find.text('02'), findsNothing);
      expect(find.text('03'), findsNothing);
      expect(find.text('04'), findsNothing);
    });

    testWidgets('propaga dados de páginas e descrição dos cards', (
      tester,
    ) async {
      await tester.pumpWidget(wrap(null));

      expect(find.text('2 páginas'), findsOneWidget);
      expect(
        find.text('Ideal para envio rápido e aprovação ágil.'),
        findsOneWidget,
      );
      expect(find.text('5 páginas'), findsOneWidget);
      expect(
        find.text('O equilíbrio perfeito entre objetividade e impacto.'),
        findsOneWidget,
      );
      expect(find.text('até 3 páginas'), findsOneWidget);
      expect(
        find.text('Linguagem formal para órgãos públicos e licitações.'),
        findsOneWidget,
      );
      expect(find.text('8–12 páginas'), findsOneWidget);
      expect(
        find.text('A experiência completa para grandes eventos.'),
        findsOneWidget,
      );
    });

    testWidgets('recomenda a executiva por padrão com badge discreto', (
      tester,
    ) async {
      await tester.pumpWidget(wrap(null));

      // Badge RECOMENDADO aparece uma única vez (cápsula fina).
      expect(find.text('RECOMENDADO'), findsOneWidget);

      // Resumo reflete a seleção padrão.
      expect(find.text('Proposta selecionada'), findsOneWidget);
      expect(
        find.text('5 páginas • leitura aproximada de 3 minutos'),
        findsOneWidget,
      );
    });

    testWidgets('seleção muda o resumo e mantém botão CONTINUAR', (
      tester,
    ) async {
      await tester.pumpWidget(wrap(null));

      final signature = find.text('Signature').first;
      await tester.ensureVisible(signature);
      await tester.tap(signature);
      await tester.pumpAndSettle();

      // Signature agora está selecionada: nome e páginas aparecem no card e no
      // resumo, e o botão CONTINUAR segue presente.
      expect(find.text('Signature'), findsNWidgets(2));
      expect(find.text('8–12 páginas'), findsNWidgets(2));
      expect(find.text('CONTINUAR'), findsOneWidget);
    });

    testWidgets('botão CONTINUAR notifica escolha selecionada', (tester) async {
      ProposalTemplate? chosen;

      void onContinue(ProposalTemplate template) {
        chosen = template;
      }

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(
            colorScheme: const ColorScheme.dark(),
            scaffoldBackgroundColor: const Color(0xFF121212),
          ),
          home: PickProposalTemplateScreen(
            initial: ProposalTemplate.institutional,
            onContinue: onContinue,
          ),
        ),
      );

      final continueButton = find.byKey(
        const Key('proposal_template_continue_button'),
      );
      await tester.ensureVisible(continueButton);
      await tester.tap(continueButton);
      await tester.pump();

      expect(chosen, ProposalTemplate.institutional);
    });

    test('enum carrega atributos de leitura e recomendação', () {
      expect(ProposalTemplate.executive.recommended, isTrue);
      expect(
        ProposalTemplate.executive.readingLabel,
        'leitura aproximada de 3 minutos',
      );
      expect(ProposalTemplate.essential.recommended, isFalse);
      expect(ProposalTemplate.essential.readingLabel, isNull);
      expect(ProposalTemplate.signature.pages, '8–12 páginas');
    });
  });
}
