import 'package:eventpro/features/equipment/models/equipment.dart';
import 'package:eventpro/features/equipment/models/equipment_status.dart';
import 'package:eventpro/features/equipment/providers/equipment_list_controller.dart';
import 'package:eventpro/features/equipment/providers/equipment_provider.dart';
import 'package:eventpro/features/equipment/widgets/equipment_list_item.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'equipment_test_helpers.dart';

void main() {
  group('basic navigation', () {
    testWidgets('back returns to dashboard when opened without history', (
      tester,
    ) async {
      await pumpEquipmentApp(tester);

      await tester.tap(find.byTooltip('Voltar'));
      await tester.pumpAndSettle();

      expect(find.text('DASHBOARD_BODY'), findsOneWidget);
    });

    testWidgets('opens categories screen from equipment list', (tester) async {
      await pumpEquipmentApp(tester);

      await tester.tap(find.byKey(const Key('equipment_categories_button')));
      await tester.pumpAndSettle();

      expect(find.text('Categorias de equipamento'), findsOneWidget);
      expect(find.text('Som'), findsOneWidget);
    });
  });

  group('list rendering', () {
    testWidgets('shows empty state when there is no equipment', (tester) async {
      await pumpEquipmentApp(tester);

      expect(find.text('Nenhum equipamento cadastrado'), findsOneWidget);
      expect(
        find.byKey(const Key('equipment_empty_new_button')),
        findsOneWidget,
      );
    });

    testWidgets('shows summary cards and equipment list', (tester) async {
      await pumpEquipmentApp(
        tester,
        equipment: [
          buildTestEquipment(id: 'eq-1', name: 'Caixa de som'),
          buildTestEquipment(
            id: 'eq-2',
            name: 'Microfone',
            status: EquipmentStatus.maintenance,
          ),
        ],
      );

      expect(find.byKey(const Key('equipment_summary_total')), findsOneWidget);
      expect(find.byKey(const Key('equipment_list')), findsOneWidget);
      expect(find.text('Caixa de som'), findsOneWidget);
      expect(find.text('Microfone'), findsOneWidget);
    });

    testWidgets('list renders without any image', (tester) async {
      await pumpEquipmentApp(
        tester,
        equipment: [
          buildTestEquipment(id: 'eq-1', name: 'Caixa de som'),
          buildTestEquipment(id: 'eq-2', name: 'Microfone'),
        ],
      );

      expect(
        find.descendant(
          of: find.byType(EquipmentListItem),
          matching: find.byType(Image),
        ),
        findsNothing,
      );
    });

    testWidgets('creates equipment via notifier and refreshes list', (
      tester,
    ) async {
      final container = await pumpEquipmentApp(tester);

      final result = await container
          .read(equipmentProvider.notifier)
          .addEquipment(
            buildTestEquipment(id: '', name: 'Subwoofer', totalQuantity: 4),
          );
      expect(result.isSuccess, isTrue);

      await tester.pumpAndSettle();

      expect(container.read(equipmentProvider).value, hasLength(1));
      expect(find.text('Subwoofer'), findsOneWidget);
    });

    testWidgets('opens new equipment form from empty state', (tester) async {
      await pumpEquipmentApp(tester);

      await tester.tap(find.byKey(const Key('equipment_empty_new_button')));
      await tester.pumpAndSettle();

      expect(find.text('Novo equipamento'), findsOneWidget);
      expect(
        find.byKey(const Key('equipment_form_save_button')),
        findsOneWidget,
      );
    });
  });

  group('pagination', () {
    List<Equipment> buildMany(int count) => [
      for (var i = 1; i <= count; i++)
        buildTestEquipment(
          id: 'eq-$i',
          name: 'Equipamento ${i.toString().padLeft(4, '0')}',
        ),
    ];

    Finder scroll() => find
        .descendant(
          of: find.byKey(const Key('equipment_scroll')),
          matching: find.byType(Scrollable),
        )
        .first;

    testWidgets('page 1 shows the first 50 items and the counter', (
      tester,
    ) async {
      await pumpEquipmentApp(tester, equipment: buildMany(60));

      expect(find.text('Equipamento 0001'), findsOneWidget);
      expect(find.text('Equipamento 0051'), findsNothing);

      await tester.scrollUntilVisible(
        find.text('Equipamento 0050'),
        300,
        scrollable: scroll(),
      );
      expect(find.text('Equipamento 0050'), findsOneWidget);
      expect(find.text('Equipamento 0051'), findsNothing);

      await tester.scrollUntilVisible(
        find.text('Próxima ›'),
        300,
        scrollable: scroll(),
      );
      expect(find.text('1–50 de 60'), findsOneWidget);
    });

    testWidgets('next page shows the remaining items and updates counter', (
      tester,
    ) async {
      await pumpEquipmentApp(tester, equipment: buildMany(60));

      await tester.scrollUntilVisible(
        find.text('Próxima ›'),
        300,
        scrollable: scroll(),
      );
      await tester.tap(find.text('Próxima ›'));
      await tester.pumpAndSettle();

      await tester.drag(scroll(), const Offset(0, 4000));
      await tester.pumpAndSettle();

      expect(find.text('Equipamento 0051'), findsOneWidget);
      expect(find.text('Equipamento 0001'), findsNothing);

      await tester.scrollUntilVisible(
        find.text('Próxima ›'),
        300,
        scrollable: scroll(),
      );
      expect(find.text('51–60 de 60'), findsOneWidget);
    });

    testWidgets('previous returns to page 1', (tester) async {
      final container = await pumpEquipmentApp(
        tester,
        equipment: buildMany(60),
      );

      await tester.scrollUntilVisible(
        find.text('Próxima ›'),
        300,
        scrollable: scroll(),
      );
      await tester.tap(find.text('Próxima ›'));
      await tester.pumpAndSettle();
      await tester.drag(scroll(), const Offset(0, 4000));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('‹ Anterior'),
        300,
        scrollable: scroll(),
      );
      await tester.ensureVisible(find.text('‹ Anterior'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('‹ Anterior'));
      await tester.pumpAndSettle();

      expect(container.read(equipmentListControllerProvider).page, 0);
      await tester.drag(scroll(), const Offset(0, 4000));
      await tester.pumpAndSettle();
      expect(find.text('Equipamento 0001'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Próxima ›'),
        300,
        scrollable: scroll(),
      );
      expect(find.text('1–50 de 60'), findsOneWidget);
    });

    testWidgets('clicking a page number navigates directly', (tester) async {
      final container = await pumpEquipmentApp(
        tester,
        equipment: buildMany(60),
      );

      await tester.scrollUntilVisible(
        find.text('2'),
        300,
        scrollable: scroll(),
      );
      await tester.tap(find.text('2'));
      await tester.pumpAndSettle();

      expect(container.read(equipmentListControllerProvider).page, 1);
      await tester.drag(scroll(), const Offset(0, 4000));
      await tester.pumpAndSettle();
      expect(find.text('Equipamento 0051'), findsOneWidget);
    });

    testWidgets('search resets the list back to page 1', (tester) async {
      await pumpEquipmentApp(tester, equipment: buildMany(60));

      await tester.scrollUntilVisible(
        find.text('Próxima ›'),
        300,
        scrollable: scroll(),
      );
      await tester.tap(find.text('Próxima ›'));
      await tester.pumpAndSettle();
      await tester.drag(scroll(), const Offset(0, 4000));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('equipment_filter_name')),
        '0055',
      );
      await tester.pumpAndSettle();

      expect(find.text('1–1 de 1'), findsOneWidget);
      expect(find.text('Equipamento 0055'), findsOneWidget);
      expect(find.text('Equipamento 0060'), findsNothing);
    });

    testWidgets('large pools render ellipses in the pagination bar', (
      tester,
    ) async {
      await pumpEquipmentApp(tester, equipment: buildMany(1000));

      await tester.scrollUntilVisible(
        find.text('20'),
        300,
        scrollable: scroll(),
      );
      expect(find.text('1–50 de 1.000'), findsOneWidget);
      expect(find.text('…'), findsOneWidget);
      expect(find.text('20'), findsOneWidget);
    });
  });

  group('filters', () {
    testWidgets('filters equipment by name query', (tester) async {
      await pumpEquipmentApp(
        tester,
        equipment: [
          buildTestEquipment(id: 'eq-1', name: 'Caixa de som'),
          buildTestEquipment(id: 'eq-2', name: 'Microfone'),
        ],
      );

      await tester.enterText(
        find.byKey(const Key('equipment_filter_name')),
        'micro',
      );
      await tester.pumpAndSettle();

      expect(find.text('Microfone'), findsOneWidget);
      expect(find.text('Caixa de som'), findsNothing);
    });

    testWidgets('no results shows the filtered empty state', (tester) async {
      await pumpEquipmentApp(
        tester,
        equipment: [buildTestEquipment(id: 'eq-1', name: 'Caixa de som')],
      );

      await tester.enterText(
        find.byKey(const Key('equipment_filter_name')),
        'inexistente',
      );
      await tester.pumpAndSettle();

      expect(
        find.text('Nenhum equipamento corresponde aos filtros'),
        findsOneWidget,
      );
    });

    testWidgets('category and status filters combine', (tester) async {
      await pumpEquipmentApp(
        tester,
        equipment: [
          buildTestEquipment(
            id: '1',
            name: 'Caixa',
            categoryId: 'cat-sound',
            status: EquipmentStatus.available,
          ),
          buildTestEquipment(
            id: '2',
            name: 'Micro',
            categoryId: 'cat-light',
            status: EquipmentStatus.maintenance,
          ),
          buildTestEquipment(
            id: '3',
            name: 'Sub',
            categoryId: 'cat-sound',
            status: EquipmentStatus.maintenance,
          ),
        ],
        categories: [
          buildTestCategory(),
          buildTestCategory(id: 'cat-light', name: 'Iluminação'),
        ],
      );

      await tester.tap(find.byKey(const Key('equipment_filter_status')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Manutenção').last);
      await tester.pumpAndSettle();

      expect(find.text('Micro'), findsOneWidget);
      expect(find.text('Sub'), findsOneWidget);
      expect(find.text('Caixa'), findsNothing);

      await tester.tap(find.byKey(const Key('equipment_filter_category')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Som').last);
      await tester.pumpAndSettle();

      expect(find.text('Sub'), findsOneWidget);
      expect(find.text('Micro'), findsNothing);
    });
  });
}
