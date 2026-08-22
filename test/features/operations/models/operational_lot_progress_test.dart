import 'package:eventpro/features/operations/models/operational_lot_progress.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('OperationalLotProgress', () {
    test('empty progress stays at zero', () {
      const progress = OperationalLotProgress();

      expect(progress.equipmentTotal, 0);
      expect(progress.separationPercent, 0);
      expect(progress.checkPercent, 0);
      expect(progress.returnPercent, 0);
      expect(progress.checklistPercent, 0);
      expect(progress.overallPercent, 0);
    });

    test('computes per-area percentages', () {
      const progress = OperationalLotProgress(
        equipmentTotal: 10,
        equipmentSeparated: 5,
        equipmentChecked: 2,
        equipmentReturned: 0,
        checklistTotal: 4,
        checklistDone: 1,
      );

      expect(progress.separationPercent, 50);
      expect(progress.checkPercent, 20);
      expect(progress.returnPercent, 0);
      expect(progress.checklistPercent, 25);
    });

    test('overallPercent is the average of the active areas', () {
      const halfHalf = OperationalLotProgress(
        equipmentTotal: 4,
        equipmentChecked: 4,
        checklistTotal: 4,
        checklistDone: 0,
      );
      expect(halfHalf.overallPercent, 50);

      const onlyChecklist = OperationalLotProgress(
        checklistTotal: 4,
        checklistDone: 4,
      );
      expect(onlyChecklist.overallPercent, 100);
    });

    test('clamps percentages to 100', () {
      const over = OperationalLotProgress(
        equipmentTotal: 4,
        equipmentSeparated: 10,
      );
      expect(over.separationPercent, 100);
    });
  });
}
