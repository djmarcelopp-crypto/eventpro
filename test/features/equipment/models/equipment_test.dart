import 'package:eventpro/features/equipment/models/equipment.dart';
import 'package:eventpro/features/equipment/models/equipment_status.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Equipment', () {
    final createdAt = DateTime(2026, 7, 1, 10);
    final updatedAt = DateTime(2026, 7, 1, 10);

    Equipment buildEquipment({
      String id = 'eq-1',
      String name = 'Caixa de som',
      String description = 'JBL 15"',
      String categoryId = 'cat-sound',
      String? serialNumber = 'SN-001',
      String? barcode = '7891234567890',
      String? imageReference = 'equipment/images/eq-1_1.jpg',
      int totalQuantity = 4,
      EquipmentStatus status = EquipmentStatus.available,
    }) {
      return Equipment(
        id: id,
        name: name,
        description: description,
        categoryId: categoryId,
        serialNumber: serialNumber,
        barcode: barcode,
        imageReference: imageReference,
        totalQuantity: totalQuantity,
        status: status,
        createdAt: createdAt,
        updatedAt: updatedAt,
      );
    }

    test('description defaults to empty and optional fields to null', () {
      final equipment = Equipment(
        id: 'eq-1',
        name: 'Microfone',
        categoryId: 'cat-sound',
        totalQuantity: 2,
        status: EquipmentStatus.available,
        createdAt: createdAt,
        updatedAt: updatedAt,
      );

      expect(equipment.description, '');
      expect(equipment.serialNumber, isNull);
      expect(equipment.barcode, isNull);
      expect(equipment.imageReference, isNull);
    });

    test('status helpers reflect status', () {
      expect(buildEquipment().isAvailable, isTrue);
      expect(
        buildEquipment(status: EquipmentStatus.reserved).isReserved,
        isTrue,
      );
      expect(
        buildEquipment(status: EquipmentStatus.maintenance).isInMaintenance,
        isTrue,
      );
      expect(
        buildEquipment(status: EquipmentStatus.inactive).isInactive,
        isTrue,
      );
    });

    test('equality compares all fields', () {
      final a = buildEquipment();
      final b = buildEquipment();
      final different = buildEquipment(name: 'Outro');

      expect(a, equals(b));
      expect(a.hashCode, b.hashCode);
      expect(a, isNot(equals(different)));
    });

    test('copyWith preserves original values when no override is given', () {
      final original = buildEquipment();

      final copy = original.copyWith();

      expect(copy, equals(original));
      expect(identical(copy, original), isFalse);
    });

    test('copyWith overrides selected fields', () {
      final original = buildEquipment();

      final copy = original.copyWith(
        name: 'Microfone',
        totalQuantity: 8,
        status: EquipmentStatus.maintenance,
        serialNumber: 'SN-999',
        barcode: '1234567890128',
        imageReference: 'equipment/images/eq-1_2.png',
      );

      expect(copy.id, original.id);
      expect(copy.name, 'Microfone');
      expect(copy.totalQuantity, 8);
      expect(copy.status, EquipmentStatus.maintenance);
      expect(copy.serialNumber, 'SN-999');
      expect(copy.barcode, '1234567890128');
      expect(copy.imageReference, 'equipment/images/eq-1_2.png');
      expect(copy.categoryId, original.categoryId);
    });

    test('copyWith can clear serialNumber', () {
      final original = buildEquipment(serialNumber: 'SN-001');

      final cleared = original.copyWith(clearSerialNumber: true);

      expect(cleared.serialNumber, isNull);
    });

    test('copyWith can clear barcode', () {
      final original = buildEquipment(barcode: '7891234567890');

      final cleared = original.copyWith(clearBarcode: true);

      expect(cleared.barcode, isNull);
    });

    test('copyWith can clear imageReference', () {
      final original = buildEquipment(
        imageReference: 'equipment/images/eq-1_1.jpg',
      );

      final cleared = original.copyWith(clearImageReference: true);

      expect(cleared.imageReference, isNull);
    });

    test('equality distinguishes imageReference', () {
      final withPhoto = buildEquipment();
      final withoutPhoto = buildEquipment(
        imageReference: 'equipment/images/eq-1_1.jpg',
      );

      expect(withPhoto, equals(withoutPhoto));
      expect(withPhoto, isNot(equals(buildEquipment(imageReference: null))));
    });

    test('equality distinguishes barcode', () {
      final withBarcode = buildEquipment(barcode: '7891234567890');
      final withoutBarcode = buildEquipment(barcode: null);

      expect(withBarcode, isNot(equals(withoutBarcode)));
      expect(
        withBarcode,
        isNot(equals(buildEquipment(barcode: '0000000000000'))),
      );
    });
  });
}
