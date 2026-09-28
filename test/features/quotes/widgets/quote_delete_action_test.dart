import 'package:eventpro/features/quotes/widgets/quote_delete_action.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('QuoteDeleteAction (D0)', () {
    testWidgets('renderiza o botão destrutivo e dispara onDelete', (
      tester,
    ) async {
      var tapped = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: QuoteDeleteAction(onDelete: () => tapped = true),
          ),
        ),
      );

      expect(
        find.byKey(const Key('quote_detail_delete_button')),
        findsOneWidget,
      );
      expect(find.text('Excluir orçamento'), findsOneWidget);

      await tester.tap(find.byKey(const Key('quote_detail_delete_button')));
      expect(tapped, isTrue);
    });

    testWidgets('disabled não dispara onDelete', (tester) async {
      var tapped = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: QuoteDeleteAction(
              onDelete: () => tapped = true,
              disabled: true,
            ),
          ),
        ),
      );

      final button = tester.widget<OutlinedButton>(
        find.byKey(const Key('quote_detail_delete_button')),
      );
      expect(button.onPressed, isNull);

      await tester.tap(
        find.byKey(const Key('quote_detail_delete_button')),
        warnIfMissed: false,
      );
      expect(tapped, isFalse);
    });
  });
}
