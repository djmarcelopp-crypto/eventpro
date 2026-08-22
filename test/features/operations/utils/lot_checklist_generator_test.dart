import 'package:eventpro/features/operations/models/lot_checklist_category.dart';
import 'package:eventpro/features/operations/utils/lot_checklist_generator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('LotChecklistGenerator.generate', () {
    test('always adds documentation and final check', () {
      final items = LotChecklistGenerator.generate(
        lotId: 'lot-1',
        profile: const LotChecklistProfile(),
        at: DateTime.utc(2026, 1, 1, 12, 0, 0),
      );

      expect(items, hasLength(2));
      expect(items.first.category, LotChecklistCategory.documentation);
      expect(items.last.category, LotChecklistCategory.finalCheck);
      expect(items.last.title, 'Conferência final antes da saída');
    });

    test('includes equipment, team and vehicle when present in the quote', () {
      final items = LotChecklistGenerator.generate(
        lotId: 'lot-1',
        profile: const LotChecklistProfile(
          hasEquipment: true,
          hasTeam: true,
          hasVehicles: true,
        ),
        at: DateTime.utc(2026, 1, 1, 12, 0, 0),
      );

      expect(items, hasLength(5));
      expect(items[0].category, LotChecklistCategory.equipment);
      expect(items[1].category, LotChecklistCategory.team);
      expect(items[2].category, LotChecklistCategory.vehicle);
      expect(items[3].category, LotChecklistCategory.documentation);
      expect(items[4].category, LotChecklistCategory.finalCheck);
    });

    test('is deterministic and ordered', () {
      const profile = LotChecklistProfile(hasEquipment: true);

      final a = LotChecklistGenerator.generate(
        lotId: 'lot-1',
        profile: profile,
        at: DateTime.utc(2026, 1, 1, 12, 0, 0),
      );
      final b = LotChecklistGenerator.generate(
        lotId: 'lot-1',
        profile: profile,
        at: DateTime.utc(2026, 1, 1, 12, 0, 0),
      );

      expect(a, b);
      for (var i = 0; i < a.length; i++) {
        expect(a[i].sortOrder, i + 1);
      }
    });

    test('starts every generated item unchecked', () {
      final items = LotChecklistGenerator.generate(
        lotId: 'lot-1',
        profile: const LotChecklistProfile(hasEquipment: true),
        at: DateTime.utc(2026, 1, 1, 12, 0, 0),
      );

      expect(items.every((item) => !item.isDone), isTrue);
      expect(items.every((item) => item.lotId == 'lot-1'), isTrue);
    });
  });
}
