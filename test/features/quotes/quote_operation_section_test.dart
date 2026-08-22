import 'package:eventpro/features/quotes/models/quote.dart';
import 'package:eventpro/features/quotes/models/quote_status.dart';
import 'package:eventpro/features/quotes/widgets/quote_operation_section.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../operations/fakes/fake_operational_lot_repository.dart';
import '../operations/operations_test_helpers.dart';
import '../operations/providers/operations_provider_overrides.dart';
import 'quotes_test_helpers.dart';

void main() {
  final approved = sampleQuoteDraft(id: 'quote-1', status: QuoteStatus.approved);
  final notApproved = sampleQuoteDraft(
    id: 'quote-1',
    status: QuoteStatus.sent,
  );

  Future<void> pumpSection(
    WidgetTester tester, {
    required FakeOperationalLotRepository lotRepository,
    required Quote quote,
  }) async {
    final router = GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => Scaffold(
            body: SingleChildScrollView(
              child: QuoteOperationSection(quote: quote),
            ),
          ),
        ),
        GoRoute(
          path: '/operations/lots/new',
          builder: (context, state) => Scaffold(
            body: Text('NEW_LOT_${state.uri.queryParameters['quoteId']}'),
          ),
        ),
        GoRoute(
          path: '/operations/lots/:id',
          builder: (context, state) => Scaffold(
            body: Text('LOT_DETAIL_${state.pathParameters['id']}'),
          ),
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: operationsProviderOverrides(lotRepository: lotRepository),
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
  }

  group('QuoteOperationSection', () {
    testWidgets('C) orçamento não aprovado não mostra a ação operacional',
        (tester) async {
      await pumpSection(
        tester,
        lotRepository: FakeOperationalLotRepository(),
        quote: notApproved,
      );

      expect(
        find.byKey(const Key('quote_operation_section')),
        findsNothing,
      );
      expect(find.text('Iniciar operação'), findsNothing);
      expect(find.text('OPERAÇÃO DO EVENTO'), findsNothing);
    });

    testWidgets('B) aprovado sem lote abre novo lote com quoteId informado',
        (tester) async {
      await pumpSection(
        tester,
        lotRepository: FakeOperationalLotRepository(),
        quote: approved,
      );

      expect(
        find.byKey(const Key('quote_operation_section')),
        findsOneWidget,
      );
      expect(find.text('OPERAÇÃO DO EVENTO'), findsOneWidget);
      expect(
        find.text('Prepare, confira e acompanhe a execução deste evento.'),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key('quote_operation_open_button')));
      await tester.pumpAndSettle();

      expect(find.text('NEW_LOT_quote-1'), findsOneWidget);
    });

    testWidgets('A) aprovado com lote existente abre a ficha do lote',
        (tester) async {
      final lotRepository = FakeOperationalLotRepository()
        ..insert(buildOperationalLot(id: 'lot-1', quoteId: 'quote-1'));

      await pumpSection(
        tester,
        lotRepository: lotRepository,
        quote: approved,
      );

      await tester.tap(find.byKey(const Key('quote_operation_open_button')));
      await tester.pumpAndSettle();

      expect(find.text('LOT_DETAIL_lot-1'), findsOneWidget);
    });
  });
}
