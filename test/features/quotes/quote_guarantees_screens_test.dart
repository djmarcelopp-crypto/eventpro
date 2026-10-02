// BUG #01 — GARANTIAS DO ORÇAMENTO (telas).
//
// A tela de edição promete: "Se ficar vazio, o PDF mostra as garantias padrão."
// A visualização do orçamento precisa honrar a mesma promessa — e nunca somar o
// padrão ao texto do usuário. O campo, por sua vez, precisa devolver o que foi
// salvo (e ficar vazio quando nunca houve garantias: o padrão não se persiste).
import 'package:eventpro/app/router/app_router.dart';
import 'package:eventpro/features/quotes/utils/quote_guarantees.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'quote_e2e_helpers.dart';
import 'quotes_test_helpers.dart';

void main() {
  tearDown(() {
    AppRouter.router.go(AppRoutes.dashboard);
  });

  group('Visualização do orçamento — seção Garantias', () {
    testWidgets('campo vazio mostra as garantias padrão do sistema', (
      tester,
    ) async {
      useTallViewport(tester);
      final quote = sampleQuoteDraft(
        id: 'quote-sem-garantias',
        companySnapshot: sampleCompanySnapshot(),
      );

      await pumpQuoteAppSeeded(
        tester,
        quote,
        location: AppRoutes.quotesDetail(quote.id),
      );

      final section = find.byKey(const Key('quote_guarantees_section'));
      await scrollQuoteDetailUntilVisible(tester, section);
      expect(section, findsOneWidget);

      for (final (title, body) in QuoteGuarantees.defaultItems) {
        expect(
          find.descendant(of: section, matching: find.text(title)),
          findsOneWidget,
          reason: 'a seção não pode ficar vazia: faltou "$title"',
        );
        expect(
          find.descendant(of: section, matching: find.text(body)),
          findsOneWidget,
          reason: 'faltou a descrição de "$title"',
        );
      }
    });

    testWidgets('texto próprio substitui o padrão e não duplica garantias', (
      tester,
    ) async {
      useTallViewport(tester);
      final quote = sampleQuoteDraft(
        id: 'quote-com-garantias',
        companySnapshot: sampleCompanySnapshot(),
      ).copyWith(guarantees: 'Gerador reserva no local.\nSeguro incluso.');

      await pumpQuoteAppSeeded(
        tester,
        quote,
        location: AppRoutes.quotesDetail(quote.id),
      );

      final section = find.byKey(const Key('quote_guarantees_section'));
      await scrollQuoteDetailUntilVisible(tester, section);
      expect(section, findsOneWidget);

      expect(
        find.descendant(
          of: section,
          matching: find.text('Gerador reserva no local.'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: section, matching: find.text('Seguro incluso.')),
        findsOneWidget,
      );

      for (final (title, body) in QuoteGuarantees.defaultItems) {
        expect(
          find.descendant(of: section, matching: find.text(title)),
          findsNothing,
          reason: 'o texto do usuário tem precedência: "$title" não aparece',
        );
        expect(
          find.descendant(of: section, matching: find.text(body)),
          findsNothing,
        );
      }
    });
  });

  group('Edição do orçamento — campo Garantias', () {
    Future<void> openGuaranteesField(WidgetTester tester, String quoteId) async {
      final field = find.byKey(const Key('quote_guarantees_field'));
      await tester.ensureVisible(field);
      await tester.pumpAndSettle();
    }

    testWidgets('abre devolvendo as garantias salvas', (tester) async {
      useTallViewport(tester);
      final quote = sampleQuoteDraft(
        id: 'quote-edit-garantias',
        companySnapshot: sampleCompanySnapshot(),
      ).copyWith(guarantees: 'Gerador reserva no local.\nSeguro incluso.');

      await pumpQuoteAppSeeded(
        tester,
        quote,
        location: AppRoutes.quotesEdit(quote.id),
      );
      await openGuaranteesField(tester, quote.id);

      expect(
        find.text('Gerador reserva no local.\nSeguro incluso.'),
        findsOneWidget,
        reason: 'salvar não pode apagar o campo Garantias',
      );
    });

    testWidgets('sem garantias, o campo fica vazio — o padrão não é persistido', (
      tester,
    ) async {
      useTallViewport(tester);
      final quote = sampleQuoteDraft(
        id: 'quote-edit-sem-garantias',
        companySnapshot: sampleCompanySnapshot(),
      );

      await pumpQuoteAppSeeded(
        tester,
        quote,
        location: AppRoutes.quotesEdit(quote.id),
      );
      await openGuaranteesField(tester, quote.id);

      final textField = find.descendant(
        of: find.byKey(const Key('quote_guarantees_field')),
        matching: find.byType(TextField),
      );
      expect(tester.widget<TextField>(textField).controller!.text, isEmpty);
      expect(
        find.byKey(const Key('quote_guarantees_hint')),
        findsOneWidget,
        reason: 'o hint continua prometendo o padrão no documento',
      );
    });
  });
}
