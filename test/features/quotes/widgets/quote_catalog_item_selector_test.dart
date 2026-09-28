import 'package:eventpro/features/catalog/models/catalog_item.dart';
import 'package:eventpro/features/catalog/providers/catalog_provider.dart';
import 'package:eventpro/features/quotes/widgets/quote_catalog_item_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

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
      ProviderScope(
        child: MaterialApp(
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
      ProviderScope(
        child: MaterialApp(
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

  group('cadastro rápido de novo item no seletor do catálogo', () {
    CatalogItem _newItem() =>
        sampleCatalogItem(id: 'new-1', name: 'Subwoofer novo', price: 3200);

    testWidgets(
      'novo item é selecionado automaticamente, seleção anterior preservada e '
      'modal permanece aberta com busca mantida',
      (tester) async {
        tester.view.physicalSize = const Size(900, 1100);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final baseItems = [
          sampleCatalogItem(id: 'sound-1', name: 'Caixa de som'),
        ];

        // Provider fake que já contém o item recém-cadastrado no catálogo.
        final fakeItems = [...baseItems, _newItem()];
        final catalogOverride = catalogProvider.overrideWith(
          () => _StaticCatalogNotifier(fakeItems),
        );

        final router = GoRouter(
          initialLocation: '/',
          routes: [
            GoRoute(
              path: '/',
              builder: (context, state) => Scaffold(
                body: Builder(
                  builder: (context) {
                    return QuoteCatalogItemSelectorSheet(
                      items: baseItems,
                      existingCatalogItemIds: const {},
                      pageContext: context,
                    );
                  },
                ),
              ),
            ),
            // Rota simulada de cadastro: ao abrir, já "salva" e volta true.
            GoRoute(
              path: '/catalog/new',
              builder: (context, state) {
                return Scaffold(
                  body: Center(
                    child: ElevatedButton(
                      key: const Key('fake_save'),
                      onPressed: () => context.pop(true),
                      child: const Text('Salvar'),
                    ),
                  ),
                );
              },
            ),
          ],
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [catalogOverride],
            child: MaterialApp.router(routerConfig: router),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Adicionar itens do catálogo'), findsOneWidget);

        // Pré-seleciona um item existente e preenche uma busca.
        await tester.tap(find.byKey(const Key('quote_catalog_option_sound-1')));
        await tester.pump();
        await tester.enterText(
          find.byKey(const Key('quote_catalog_search_field')),
          'Subwoofer',
        );
        await tester.pump();

        // Toca em "Novo item" (não fecha a modal, empurra rota por cima).
        await tester.tap(
          find.byKey(const Key('quote_new_catalog_item_button')),
        );
        await tester.pumpAndSettle();

        // "Novo item" navegou para a rota de cadastro (por cima da tela).
        expect(find.byKey(const Key('fake_save')), findsOneWidget);

        // Simula o salvamento: a tela de cadastro retorna `true` (item criado)
        // e o fluxo volta para o seletor.
        await tester.tap(find.byKey(const Key('fake_save')));
        await tester.pumpAndSettle();

        // Tela do seletor ainda presente (não foi fechada pelo cadastro).
        expect(find.text('Adicionar itens do catálogo'), findsOneWidget);

        // Busca digitada ('Subwoofer') foi preservada ao voltar do cadastro.
        expect(find.widgetWithText(TextField, 'Subwoofer'), findsOneWidget);

        // O item recém-criado aparece na lista (mesmo com a busca ativa,
        // pois 'Subwoofer' casa com 'Subwoofer novo') e está marcado.
        expect(find.text('Subwoofer novo'), findsOneWidget);
        expect(
          find.byKey(const Key('quote_catalog_checkbox_new-1')),
          findsOneWidget,
        );
        final newCheckbox = tester.widget<Checkbox>(
          find.byKey(const Key('quote_catalog_checkbox_new-1')),
        );
        expect(newCheckbox.value, isTrue);

        // Limpa a busca para revelar o item pré-selecionado (que não casa com
        // a busca ativa) e confirmar que a seleção anterior foi preservada.
        await tester.enterText(
          find.byKey(const Key('quote_catalog_search_field')),
          '',
        );
        await tester.pump();

        expect(
          tester
              .widget<Checkbox>(
                find.byKey(const Key('quote_catalog_checkbox_sound-1')),
              )
              .value,
          isTrue,
        );

        // Contador reflete as duas seleções.
        expect(find.text('Adicionar selecionados (2)'), findsOneWidget);
      },
    );
  });
}

/// Notifier fixo com lista pré-determinada, para o teste não depender de um
/// repositório real de catálogo.
class _StaticCatalogNotifier extends CatalogNotifier {
  _StaticCatalogNotifier(List<CatalogItem> items) : _items = items;

  final List<CatalogItem> _items;

  @override
  List<CatalogItem> build() => _items;
}
