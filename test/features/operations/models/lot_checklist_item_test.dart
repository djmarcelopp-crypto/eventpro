import 'package:eventpro/features/operations/models/lot_checklist_category.dart';
import 'package:flutter_test/flutter_test.dart';

import '../operations_test_helpers.dart';

void main() {
  group('LotChecklistItem', () {
    test('starts unchecked', () {
      final item = buildLotChecklistItem();

      expect(item.isDone, isFalse);
      expect(item.completedAt, isNull);
      expect(item.category, LotChecklistCategory.documentation);
      expect(item.sortOrder, 1);
    });

    test('markDone stamps the completion time', () {
      final at = DateTime.utc(2026, 3, 14, 8, 30);
      final done = buildLotChecklistItem().markDone(at);

      expect(done.isDone, isTrue);
      expect(done.completedAt, at);
      expect(done.title, 'Documentação do evento conferida');
    });

    test('markUndone clears the completion state', () {
      final at = DateTime.utc(2026, 3, 14, 8, 30);
      final undone = buildLotChecklistItem().markDone(at).markUndone();

      expect(undone.isDone, isFalse);
      expect(undone.completedAt, isNull);
    });

    test('copyWith updates fields', () {
      final item = buildLotChecklistItem(
        title: 'Título editado',
        category: LotChecklistCategory.finalCheck,
        sortOrder: 2,
      );

      expect(item.title, 'Título editado');
      expect(item.category, LotChecklistCategory.finalCheck);
      expect(item.sortOrder, 2);
    });
  });
}
