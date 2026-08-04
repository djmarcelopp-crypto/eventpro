import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:eventpro/app/router/app_router.dart';
import 'package:eventpro/core/formatting/brazilian_date_format.dart';
import 'package:eventpro/core/widgets/app_text_field.dart';
import 'package:eventpro/features/quotes/providers/quotes_provider.dart';
import 'package:eventpro/features/quotes/utils/quote_date_formatter.dart';
import 'package:eventpro/main.dart';

import 'quote_e2e_helpers.dart';

void main() {
  group('RC-FIX-001 — data inválida no orçamento bloqueia salvamento', () {
    tearDown(() {
      AppRouter.router.go(AppRoutes.dashboard);
    });

    Future<ProviderContainer> pumpFilledNewQuote(WidgetTester tester) async {
      useTallViewport(tester);

      await tester.pumpWidget(
        ProviderScope(
          overrides: quoteE2eOverrides(),
          child: const EventProApp(),
        ),
      );

      final container = quoteTestContainer(tester);
      await seedQuoteDependencies(container);

      AppRouter.router.go(AppRoutes.quotesNew);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('quote_select_client_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Maria Silva'));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('quote_add_catalog_item_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Caixa de som'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const Key('quote_catalog_add_selected_button')),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('quote_line_price_line_1')),
        '1.500,00',
      );
      await tester.pumpAndSettle();

      return container;
    }

    String readFieldText(WidgetTester tester, String key) {
      return tester.widget<AppTextField>(find.byKey(Key(key))).controller!.text;
    }

    Future<void> replaceFieldText(
      WidgetTester tester,
      String key,
      String text,
    ) async {
      final field = find.byKey(Key(key));
      await scrollQuoteFormUntilVisible(tester, field);
      await tester.enterText(field, text);
      await tester.pumpAndSettle();
    }

    testWidgets(
      'validade inicialmente válida → 31/02/2026 → salvar não cria orçamento',
      (tester) async {
        final container = await pumpFilledNewQuote(tester);

        final defaultValidity = BrazilianDateFormat.format(
          QuoteDateFormatter.addDays(
            QuoteDateFormatter.dateOnly(quoteE2eFixedNow),
            7,
          ),
        );
        expect(
          readFieldText(tester, 'quote_valid_until_field'),
          defaultValidity,
        );

        await replaceFieldText(tester, 'quote_valid_until_field', '31022026');
        expect(readFieldText(tester, 'quote_valid_until_field'), '31/02/2026');

        await tapQuoteSave(tester);

        expect(container.read(quotesProvider), isEmpty);
        expect(
          find.text('Data inválida. Use o formato DD/MM/AAAA.'),
          findsWidgets,
        );
        expect(readFieldText(tester, 'quote_valid_until_field'), '31/02/2026');
      },
    );

    testWidgets(
      'validade inicialmente válida → texto parcial → salvar bloqueado',
      (tester) async {
        final container = await pumpFilledNewQuote(tester);

        await replaceFieldText(tester, 'quote_valid_until_field', '3007');
        expect(readFieldText(tester, 'quote_valid_until_field'), '30/07');

        await tapQuoteSave(tester);

        expect(container.read(quotesProvider), isEmpty);
        expect(
          find.text('Data inválida. Use o formato DD/MM/AAAA.'),
          findsWidgets,
        );
        expect(readFieldText(tester, 'quote_valid_until_field'), '30/07');
      },
    );

    testWidgets('validade fora de firstDate/lastDate → salvar bloqueado', (
      tester,
    ) async {
      final container = await pumpFilledNewQuote(tester);

      // quoteE2eFixedNow is 2026-07-13 → bounds are DateTime(2025)..DateTime(2031).
      await replaceFieldText(tester, 'quote_valid_until_field', '31122024');
      expect(readFieldText(tester, 'quote_valid_until_field'), '31/12/2024');

      await tapQuoteSave(tester);

      expect(container.read(quotesProvider), isEmpty);
      expect(find.textContaining('Informe uma data entre'), findsWidgets);
      expect(readFieldText(tester, 'quote_valid_until_field'), '31/12/2024');
    });

    testWidgets('evento opcional válido → data inválida → salvar bloqueado sem '
        'persistir nem remover silenciosamente', (tester) async {
      final container = await pumpFilledNewQuote(tester);

      await replaceFieldText(tester, 'quote_event_date_field', '15082026');
      expect(readFieldText(tester, 'quote_event_date_field'), '15/08/2026');

      await replaceFieldText(tester, 'quote_event_date_field', '31022026');
      expect(readFieldText(tester, 'quote_event_date_field'), '31/02/2026');

      await tapQuoteSave(tester);

      expect(container.read(quotesProvider), isEmpty);
      expect(
        find.text('Data inválida. Use o formato DD/MM/AAAA.'),
        findsWidgets,
      );
      expect(readFieldText(tester, 'quote_event_date_field'), '31/02/2026');
    });

    testWidgets('após erro, corrigir para data válida salva a nova data', (
      tester,
    ) async {
      final container = await pumpFilledNewQuote(tester);

      await replaceFieldText(tester, 'quote_valid_until_field', '31022026');
      await tapQuoteSave(tester);
      expect(container.read(quotesProvider), isEmpty);

      await replaceFieldText(tester, 'quote_valid_until_field', '25082026');
      expect(readFieldText(tester, 'quote_valid_until_field'), '25/08/2026');

      await tapQuoteSave(tester);

      final quote = container.read(quotesProvider).single;
      expect(quote.validUntil, DateTime(2026, 8, 25));
    });

    testWidgets(
      'apagar verdadeiramente a data opcional do evento continua permitido',
      (tester) async {
        final container = await pumpFilledNewQuote(tester);

        await replaceFieldText(tester, 'quote_event_date_field', '15082026');
        expect(readFieldText(tester, 'quote_event_date_field'), '15/08/2026');

        await replaceFieldText(tester, 'quote_event_date_field', '');
        expect(readFieldText(tester, 'quote_event_date_field'), isEmpty);

        await tapQuoteSave(tester);

        final quote = container.read(quotesProvider).single;
        expect(quote.eventSnapshot.date, isNull);
      },
    );
  });
}
