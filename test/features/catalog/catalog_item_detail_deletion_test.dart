import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:eventpro/features/catalog/widgets/catalog_permanent_delete_dialog.dart';

Future<bool?> _pumpDialog(WidgetTester tester, String itemName) async {
  bool? result;
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) {
          return Center(
            child: ElevatedButton(
              onPressed: () async {
                result = await showCatalogPermanentDeleteDialog(
                  context: context,
                  itemName: itemName,
                );
              },
              child: const Text('abrir'),
            ),
          );
        },
      ),
    ),
  );
  await tester.tap(find.text('abrir'));
  await tester.pumpAndSettle();
  return result;
}

void main() {
  group('CatalogPermanentDeleteDialog', () {
    testWidgets('exibe diálogo com instruções e nome do item', (tester) async {
      await _pumpDialog(tester, 'Caixa de som');

      expect(
        find.byKey(const Key('catalog_permanent_delete_dialog')),
        findsOneWidget,
      );
      expect(find.text('Excluir definitivamente'), findsNWidgets(2));
      expect(find.text('Caixa de som'), findsOneWidget);
      expect(
        find.byKey(const Key('catalog_delete_confirm_name_field')),
        findsOneWidget,
      );
    });

    testWidgets('nome incorreto mantém botão de confirmação desabilitado', (
      tester,
    ) async {
      await _pumpDialog(tester, 'Caixa de som');

      final confirmButton = find.byKey(
        const Key('catalog_delete_confirm_button'),
      );
      expect(tester.widget<TextButton>(confirmButton).onPressed, isNull);

      await tester.enterText(
        find.byKey(const Key('catalog_delete_confirm_name_field')),
        'Nome errado',
      );
      await tester.pumpAndSettle();

      expect(tester.widget<TextButton>(confirmButton).onPressed, isNull);
    });

    testWidgets('cancelamento retorna false', (tester) async {
      var result = true;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) {
              return Center(
                child: ElevatedButton(
                  onPressed: () async {
                    result = await showCatalogPermanentDeleteDialog(
                      context: context,
                      itemName: 'Caixa de som',
                    );
                  },
                  child: const Text('abrir'),
                ),
              );
            },
          ),
        ),
      );
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('catalog_delete_cancel_button')));
      await tester.pumpAndSettle();

      expect(result, isFalse);
    });

    testWidgets('nome exato habilita confirmação e retorna true', (
      tester,
    ) async {
      var result = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) {
              return Center(
                child: ElevatedButton(
                  onPressed: () async {
                    result = await showCatalogPermanentDeleteDialog(
                      context: context,
                      itemName: 'Caixa de som',
                    );
                  },
                  child: const Text('abrir'),
                ),
              );
            },
          ),
        ),
      );
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();

      final confirmButton = find.byKey(
        const Key('catalog_delete_confirm_button'),
      );
      await tester.enterText(
        find.byKey(const Key('catalog_delete_confirm_name_field')),
        'Caixa de som',
      );
      await tester.pumpAndSettle();

      expect(tester.widget<TextButton>(confirmButton).onPressed, isNotNull);

      await tester.tap(confirmButton);
      await tester.pumpAndSettle();

      expect(result, isTrue);
    });
  });
}
