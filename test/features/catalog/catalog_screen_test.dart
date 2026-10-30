import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:eventpro/features/catalog/catalog_category.dart';
import 'package:eventpro/features/catalog/catalog_item_type.dart';
import 'package:eventpro/features/catalog/catalog_screen.dart';
import 'package:eventpro/features/catalog/models/catalog_item.dart';
import 'package:eventpro/features/catalog/providers/catalog_list_controller.dart';
import 'package:eventpro/features/catalog/providers/catalog_provider.dart';

import 'fakes/catalog_repository_test_overrides.dart';

void main() {
  CatalogItem buildItem({
    required String id,
    CatalogItemType type = CatalogItemType.equipment,
    bool active = true,
    String name = 'Caixa de som profissional de alta potência',
    double price = 1500,
  }) {
    return CatalogItem.fromForm(
      type: type,
      name: name,
      category: CatalogCategory.sound,
      unit: 'Unidade',
      price: price,
      id: id,
      createdAt: DateTime(2024, 1, 1),
      active: active,
    );
  }

  Future<ProviderContainer> pumpCatalog(
    WidgetTester tester, {
    required Size viewport,
    required List<CatalogItem> items,
  }) async {
    tester.view.physicalSize = viewport;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final container = ProviderContainer(
      overrides: catalogRepositoryOverrides(),
    );
    addTearDown(container.dispose);

    for (final item in items) {
      await container.read(catalogProvider.notifier).addItem(item);
    }

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: CatalogScreen()),
      ),
    );
    await tester.pumpAndSettle();
    return container;
  }

  group('CatalogScreen listagem vertical', () {
    testWidgets('não estoura em 2048×1200', (tester) async {
      await pumpCatalog(
        tester,
        viewport: const Size(2048, 1200),
        items: [
          buildItem(id: 'item-1'),
          buildItem(id: 'item-2', active: false),
          buildItem(
            id: 'item-3',
            name: 'Equipamento com nome extremamente longo para validar quebra',
          ),
        ],
      );

      expect(find.byKey(const Key('catalog_scroll')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('não estoura em 960 px', (tester) async {
      await pumpCatalog(
        tester,
        viewport: const Size(960, 900),
        items: [
          buildItem(id: 'item-1'),
          buildItem(id: 'item-2'),
        ],
      );

      expect(tester.takeException(), isNull);
    });

    testWidgets('não estoura em tablet e celular', (tester) async {
      for (final viewport in [const Size(768, 1024), const Size(390, 844)]) {
        await pumpCatalog(
          tester,
          viewport: viewport,
          items: [
            buildItem(id: 'item-mobile'),
            buildItem(
              id: 'item-mobile-2',
              name: 'Serviço premium com nome longo e categoria extensa',
            ),
          ],
        );

        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('abre em PACOTES e exibe cabeçalho, busca, filtros e seção', (
      tester,
    ) async {
      final container = await pumpCatalog(
        tester,
        viewport: const Size(1280, 900),
        items: [
          buildItem(
            id: 'pkg-1',
            type: CatalogItemType.package,
            name: 'Pacote Premium',
          ),
          buildItem(
            id: 'pkg-2',
            type: CatalogItemType.package,
            name: 'Casamento Completo',
          ),
        ],
      );

      expect(
        container.read(catalogListControllerProvider).typeFilter,
        CatalogItemType.package,
      );
      // Título completo, sem contagem: a contagem vive no cabeçalho da seção e
      // no rodapé de paginação.
      expect(find.text('Catálogo'), findsOneWidget);
      expect(find.byKey(const Key('catalog_search_field')), findsOneWidget);
      expect(find.byKey(const Key('catalog_filter_all')), findsOneWidget);
      expect(find.byKey(const Key('catalog_filter_equipment')), findsOneWidget);
      expect(find.byKey(const Key('catalog_filter_service')), findsOneWidget);
      expect(find.byKey(const Key('catalog_filter_package')), findsOneWidget);
      expect(find.text('TODOS OS PACOTES'), findsOneWidget);
      expect(find.byKey(const Key('catalog_new_button')), findsOneWidget);
      expect(find.text('Novo pacote'), findsOneWidget);
      expect(find.byKey(const Key('catalog_back_button')), findsOneWidget);
      expect(
        find.byKey(const Key('catalog_list_item_row_pkg-1')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('catalog_list_item_row_pkg-2')),
        findsOneWidget,
      );
    });

    testWidgets('filtro PACOTES mostra somente pacotes e seção própria', (
      tester,
    ) async {
      await pumpCatalog(
        tester,
        viewport: const Size(1280, 900),
        items: [
          buildItem(id: 'eq-1'),
          buildItem(
            id: 'pkg-1',
            type: CatalogItemType.package,
            name: 'Pacote Premium',
          ),
        ],
      );

      await tester.tap(find.byKey(const Key('catalog_filter_package')));
      await tester.pumpAndSettle();

      expect(find.text('TODOS OS PACOTES'), findsOneWidget);
      expect(
        find.byKey(const Key('catalog_list_item_row_pkg-1')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('catalog_list_item_row_eq-1')), findsNothing);
    });

    testWidgets('busca filtra por nome', (tester) async {
      await pumpCatalog(
        tester,
        viewport: const Size(1280, 900),
        items: [
          buildItem(id: 'eq-1', name: 'Caixa de som'),
          buildItem(id: 'eq-2', name: 'Mesa de som'),
          buildItem(id: 'eq-3', name: 'Moving Head'),
        ],
      );

      await tester.tap(find.byKey(const Key('catalog_filter_all')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('catalog_search_field')),
        'Mesa',
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('catalog_list_item_row_eq-2')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('catalog_list_item_row_eq-1')), findsNothing);
    });

    testWidgets('paginação mostra contador e muda de página', (tester) async {
      final items = [
        for (var i = 1; i <= 13; i++)
          buildItem(
            id: 'item-$i',
            name: 'Item ${i.toString().padLeft(2, '0')}',
          ),
      ];
      final container = await pumpCatalog(
        tester,
        // Alta o bastante para a lista de 13 cartões (agora com duas faixas de
        // texto) e a barra de paginação caberem de uma vez.
        viewport: const Size(1280, 2200),
        items: items,
      );

      await tester.tap(find.byKey(const Key('catalog_filter_all')));
      await tester.pumpAndSettle();

      // Os cartões agora têm duas faixas de texto e a lista passa da primeira
      // dobra: a barra de paginação é alcançada rolando, como na tela real.
      final scrollable = find
          .descendant(
            of: find.byKey(const Key('catalog_scroll')),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(
        find.text('Mostrando 12 de 13 itens'),
        300,
        scrollable: scrollable,
      );
      expect(find.text('Mostrando 12 de 13 itens'), findsOneWidget);

      await tester.tap(find.text('2'));
      await tester.pumpAndSettle();

      expect(container.read(catalogListControllerProvider).page, 1);
      await tester.scrollUntilVisible(
        find.text('Item 13'),
        300,
        scrollable: scrollable,
      );
      expect(find.text('Item 13'), findsOneWidget);
    });

    testWidgets('exibe status ativo e inativo', (tester) async {
      await pumpCatalog(
        tester,
        viewport: const Size(1280, 900),
        items: [
          buildItem(id: 'active-item'),
          buildItem(id: 'inactive-item', active: false),
        ],
      );

      await tester.tap(find.byKey(const Key('catalog_filter_all')));
      await tester.pumpAndSettle();

      expect(find.text('Ativo'), findsOneWidget);
      expect(find.text('Inativo'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
