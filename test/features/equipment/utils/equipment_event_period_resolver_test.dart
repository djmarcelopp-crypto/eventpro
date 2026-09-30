import 'package:eventpro/features/equipment/utils/equipment_event_period_resolver.dart';
import 'package:eventpro/features/quotes/models/quote_event_snapshot.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('EquipmentEventPeriodResolver', () {
    test('returns null without event date', () {
      expect(
        EquipmentEventPeriodResolver.resolve(const QuoteEventSnapshot()),
        isNull,
      );
    });

    test('uses full-day defaults when times are omitted', () {
      final period = EquipmentEventPeriodResolver.resolve(
        QuoteEventSnapshot(date: DateTime(2026, 8, 1)),
      );
      expect(period, isNotNull);
      expect(period!.start, DateTime(2026, 8, 1, 0, 0));
      expect(period.end, DateTime(2026, 8, 1, 23, 59));
    });

    test('wraps overnight when end is not after start', () {
      final period = EquipmentEventPeriodResolver.resolve(
        QuoteEventSnapshot(
          date: DateTime(2026, 8, 1),
          startTime: '22:00',
          endTime: '02:00',
        ),
      );
      expect(period!.start, DateTime(2026, 8, 1, 22, 0));
      expect(period.end, DateTime(2026, 8, 2, 2, 0));
    });

    // CP-2 — evento de múltiplos dias: `date` é o início, `endDate` o término.
    group('multi-day', () {
      test('holds stock from the first day start to the last day end', () {
        final period = EquipmentEventPeriodResolver.resolve(
          QuoteEventSnapshot(
            date: DateTime(2026, 11, 7),
            endDate: DateTime(2026, 11, 8),
            startTime: '18:00',
            endTime: '02:00',
          ),
        );

        expect(period, isNotNull);
        expect(period!.start, DateTime(2026, 11, 7, 18, 0));
        expect(period.end, DateTime(2026, 11, 8, 2, 0));
      });

      test('spans three days as one continuous period', () {
        final period = EquipmentEventPeriodResolver.resolve(
          QuoteEventSnapshot(
            date: DateTime(2026, 11, 7),
            endDate: DateTime(2026, 11, 9),
            startTime: '18:00',
            endTime: '02:00',
          ),
        );

        expect(period!.start, DateTime(2026, 11, 7, 18, 0));
        expect(period.end, DateTime(2026, 11, 9, 2, 0));
      });

      test('covers every day of the range, not only the first', () {
        final period = EquipmentEventPeriodResolver.resolve(
          QuoteEventSnapshot(
            date: DateTime(2026, 11, 7),
            endDate: DateTime(2026, 11, 9),
          ),
        )!;

        // Um evento no dia 08 (intermediário) cai dentro do período.
        expect(period.start.isBefore(DateTime(2026, 11, 9, 12)), isTrue);
        expect(period.end.isAfter(DateTime(2026, 11, 8, 12)), isTrue);
      });

      test('legacy record (endDate null) is byte-for-byte unchanged', () {
        final legacy = EquipmentEventPeriodResolver.resolve(
          QuoteEventSnapshot(
            date: DateTime(2026, 8, 1),
            startTime: '22:00',
            endTime: '02:00',
          ),
        )!;
        final explicitSameDay = EquipmentEventPeriodResolver.resolve(
          QuoteEventSnapshot(
            date: DateTime(2026, 8, 1),
            endDate: DateTime(2026, 8, 1),
            startTime: '22:00',
            endTime: '02:00',
          ),
        )!;

        expect(legacy.start, DateTime(2026, 8, 1, 22, 0));
        expect(legacy.end, DateTime(2026, 8, 2, 2, 0));
        expect(explicitSameDay.start, legacy.start);
        expect(explicitSameDay.end, legacy.end);
      });
    });
  });
}
