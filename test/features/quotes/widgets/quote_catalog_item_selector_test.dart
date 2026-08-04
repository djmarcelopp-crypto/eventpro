import 'package:eventpro/features/catalog/models/catalog_item.dart';
import 'package:eventpro/features/quotes/widgets/quote_catalog_item_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../quotes_test_helpers.dart';

void main() {
  testWidgets('seleciona vários itens e confirma todos de uma vez', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final items = [
      sampleCatalogItem(id: 'sound-1', name: 'Caixa de som'),
      sampleCatalogItem(id: 'light-1', name: 'Refletor LED'),
    ];
    List<CatalogItem>? result;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) {
              return ElevatedButton(
                key: const Key('open_selector'),
                onPressed: () async {
                  result = await showQuoteCatalogItemSelector(
                    context: context,
                    items: items,
                    existingCatalogItemIds: const {},
                  );
                },
                child: const Text('Abrir'),
              );
            },
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(const Key('open_selector')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('quote_catalog_option_sound-1')));
    await tester.pump();

    await tester.enterText(
      find.byKey(const Key('quote_catalog_search_field')),
      'Refletor',
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('quote_catalog_option_light-1')));
    await tester.pump();

    expect(find.text('Adicionar selecionados (2)'), findsOneWidget);
    await tester.tap(
      find.byKey(const Key('quote_catalog_add_selected_button')),
    );
    await tester.pumpAndSettle();

    expect(result?.map((item) => item.id).toList(), ['sound-1', 'light-1']);
  });

  testWidgets('item já presente permanece bloqueado', (tester) async {
    final item = sampleCatalogItem(id: 'sound-1', name: 'Caixa de som');

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) {
              return ElevatedButton(
                key: const Key('open_selector'),
                onPressed: () => showQuoteCatalogItemSelector(
                  context: context,
                  items: [item],
                  existingCatalogItemIds: const {'sound-1'},
                ),
                child: const Text('Abrir'),
              );
            },
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('open_selector')));
    await tester.pumpAndSettle();

    final option = tester.widget<InkWell>(
      find.byKey(const Key('quote_catalog_option_sound-1')),
    );
    final button = tester.widget<ElevatedButton>(
      find.descendant(
        of: find.byKey(const Key('quote_catalog_add_selected_button')),
        matching: find.byType(ElevatedButton),
      ),
    );

    expect(option.onTap, isNull);
    expect(find.text('Já adicionado ao orçamento'), findsOneWidget);
    expect(button.onPressed, isNull);
  });
}
