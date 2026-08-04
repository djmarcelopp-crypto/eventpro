import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:eventpro/app/router/app_router.dart';
import 'package:eventpro/features/quotes/providers/quotes_provider.dart';
import 'package:eventpro/features/quotes/utils/quote_date_formatter.dart';
import 'package:eventpro/main.dart';

import 'quote_e2e_helpers.dart';

void main() {
  group('Regressão — validade do orçamento usa relógio injetado', () {
    tearDown(() {
      AppRouter.router.go(AppRoutes.dashboard);
    });

    testWidgets(
      'orçamento é criado quando o relógio injetado está no passado distante '
      'da data real da máquina',
      (tester) async {
        // Relógio injetado fixo em 01/01/2000 — sempre muito anterior à data
        // real da máquina que executa os testes. Se a validação de validade
        // voltar a usar DateTime.now() (relógio real) em vez do
        // quoteClockProvider, a validade padrão (relógio injetado + 7 dias)
        // será sempre vista como "no passado" e o salvamento falhará
        // silenciosamente. Este teste não depende da data em que é executado
        // e nunca deve "expirar" com o tempo.
        final injectedNow = DateTime(2000, 1, 1, 10, 30);
        final mutableClock = QuoteE2eMutableClock(injectedNow);

        useTallViewport(tester);

        await tester.pumpWidget(
          ProviderScope(
            overrides: quoteE2eOverrides(mutableClock: mutableClock),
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

        await tester.tap(
          find.byKey(const Key('quote_add_catalog_item_button')),
        );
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

        await tapQuoteSave(tester);

        final quote = container.read(quotesProvider).single;
        expect(quote.validUntil, QuoteDateFormatter.addDays(injectedNow, 7));
      },
    );
  });
}
