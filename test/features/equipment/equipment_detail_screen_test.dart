import 'package:eventpro/features/equipment/models/equipment.dart';
import 'package:eventpro/features/equipment/models/equipment_status.dart';
import 'package:eventpro/features/equipment/providers/equipment_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'equipment_test_helpers.dart';

void main() {
  group('EquipmentDetailScreen (premium)', () {
    Equipment buildEquipment({
      String id = 'eq-1',
      String name = 'MESA M32',
      String description = 'Mesa de som digital 32 canais',
      String categoryId = 'cat-sound',
      String? serialNumber = 'SN-M32-001',
      String? barcode,
      int totalQuantity = 3,
      EquipmentStatus status = EquipmentStatus.available,
    }) {
      final now = DateTime(2026, 1, 1);
      return Equipment(
        id: id,
        name: name,
        description: description,
        categoryId: categoryId,
        serialNumber: serialNumber,
        barcode: barcode,
        totalQuantity: totalQuantity,
        status: status,
        createdAt: now,
        updatedAt: now,
      );
    }

    testWidgets('shows hero name, category, status badge and quantity chips', (
      tester,
    ) async {
      final equipment = buildEquipment();

      await pumpEquipmentApp(
        tester,
        equipment: [equipment],
        initialLocation: '/equipment/eq-1',
      );

      expect(find.text('MESA M32'), findsOneWidget);
      expect(find.text('Som'), findsNWidgets(2)); // hero + coluna Informações
      expect(find.text('Disponível'), findsNWidgets(2)); // badge + Informações
      expect(
        find.byKey(const Key('equipment_detail_total_qty')),
        findsOneWidget,
      );
      expect(find.text('3'), findsWidgets);
      expect(
        find.byKey(const Key('equipment_detail_edit_button')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('equipment_detail_back_button')),
        findsOneWidget,
      );
      expect(find.text('DETALHE DO EQUIPAMENTO'), findsOneWidget);
    });

    testWidgets(
      'shows premium placeholder and add photo action without photo',
      (tester) async {
        final equipment = buildEquipment();

        await pumpEquipmentApp(
          tester,
          equipment: [equipment],
          initialLocation: '/equipment/eq-1',
        );

        expect(
          find.byKey(const Key('equipment_image_placeholder')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('equipment_add_photo_button')),
          findsOneWidget,
        );
        expect(find.text('Adicionar foto'), findsOneWidget);
      },
    );

    testWidgets('shows availability column when service data is available', (
      tester,
    ) async {
      final equipment = buildEquipment();

      await pumpEquipmentApp(
        tester,
        equipment: [equipment],
        initialLocation: '/equipment/eq-1',
      );

      expect(find.text('INFORMAÇÕES'), findsOneWidget);
      expect(find.text('DISPONIBILIDADE'), findsOneWidget);
    });

    testWidgets('shows barcode row when the equipment has one', (tester) async {
      final equipment = buildEquipment(barcode: '7891234567890');

      await pumpEquipmentApp(
        tester,
        equipment: [equipment],
        initialLocation: '/equipment/eq-1',
      );

      expect(find.text('Código de barras'), findsOneWidget);
      expect(find.text('7891234567890'), findsOneWidget);
    });

    testWidgets('hides barcode row when the equipment has none', (
      tester,
    ) async {
      final equipment = buildEquipment(barcode: null);

      await pumpEquipmentApp(
        tester,
        equipment: [equipment],
        initialLocation: '/equipment/eq-1',
      );

      expect(find.text('Código de barras'), findsNothing);
    });

    testWidgets('opens delete dialog and exercises permanent delete path', (
      tester,
    ) async {
      final equipment = buildEquipment();
      final container = await pumpEquipmentApp(
        tester,
        equipment: [equipment],
        initialLocation: '/equipment/eq-1',
      );

      await tester.tap(find.byKey(const Key('equipment_delete_button')));
      await tester.pumpAndSettle();

      expect(find.text('Excluir equipamento'), findsOneWidget);
      expect(
        find.byKey(const Key('equipment_delete_confirm_button')),
        findsOneWidget,
      );

      // Exercita o caminho de deleção sem fechar o overlay GoRouter no mesmo
      // frame da notificação Riverpod (evita TickerMode/setState durante build
      // em widget tests) — mesmo padrão do Financial.
      final notifier = container.read(equipmentProvider.notifier);
      await notifier.deleteEquipment('eq-1');
      expect(container.read(equipmentProvider).value, isEmpty);
    });
  });
}
