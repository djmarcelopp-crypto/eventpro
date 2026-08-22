import 'package:flutter_test/flutter_test.dart';

import '../operations_test_helpers.dart';

void main() {
  group('LotEquipmentItem', () {
    test('defaults all operational quantities to zero', () {
      final item = buildLotEquipmentItem();

      expect(item.plannedQuantity, 10);
      expect(item.separatedQuantity, 0);
      expect(item.checkedQuantity, 0);
      expect(item.departureQuantity, 0);
      expect(item.returnQuantity, 0);
      expect(item.equipmentName, 'Caixa de Som');
    });

    test('derived getters for separation', () {
      final pending = buildLotEquipmentItem(separatedQuantity: 3);
      expect(pending.hasSeparationShortage, isTrue);
      expect(pending.isFullySeparated, isFalse);

      final done = buildLotEquipmentItem(separatedQuantity: 10);
      expect(done.hasSeparationShortage, isFalse);
      expect(done.isFullySeparated, isTrue);
      expect(done.isFullyChecked, isFalse);
    });

    test('isFullyChecked requires at least the planned quantity', () {
      final checked = buildLotEquipmentItem(checkedQuantity: 10);
      expect(checked.isFullyChecked, isTrue);

      final partial = buildLotEquipmentItem(checkedQuantity: 7);
      expect(partial.isFullyChecked, isFalse);
    });

    test('return discrepancy detection', () {
      final lost = buildLotEquipmentItem(
        departureQuantity: 10,
        returnQuantity: 8,
      );
      expect(lost.hasReturnDiscrepancy, isTrue);
      expect(lost.hasFinalShortage, isTrue);

      final matched = buildLotEquipmentItem(
        departureQuantity: 10,
        returnQuantity: 10,
      );
      expect(matched.hasReturnDiscrepancy, isFalse);
      expect(matched.hasFinalShortage, isFalse);

      final shortDeparture = buildLotEquipmentItem(
        departureQuantity: 8,
        returnQuantity: 8,
      );
      expect(shortDeparture.hasReturnDiscrepancy, isFalse);
      expect(shortDeparture.hasFinalShortage, isTrue);
    });

    test('copyWith updates and clears observation', () {
      final item = buildLotEquipmentItem(observation: 'sem manete');
      final updated = item.copyWith(
        separatedQuantity: 5,
        observation: 'nova obs',
      );

      expect(updated.separatedQuantity, 5);
      expect(updated.observation, 'nova obs');

      final cleared = updated.copyWith(clearObservation: true);
      expect(cleared.observation, isNull);
      expect(cleared.separatedQuantity, 5);
    });
  });
}
