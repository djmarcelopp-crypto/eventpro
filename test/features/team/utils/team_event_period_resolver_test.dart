import 'package:eventpro/features/quotes/models/quote_event_snapshot.dart';
import 'package:eventpro/features/team/utils/team_event_period_resolver.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('TeamEventPeriodResolver', () {
    test('returns null when snapshot has no date', () {
      const snapshot = QuoteEventSnapshot(name: 'Sem data');
      expect(TeamEventPeriodResolver.resolve(snapshot), isNull);
    });

    test('uses full-day defaults when times are missing', () {
      final period = TeamEventPeriodResolver.resolve(
        QuoteEventSnapshot(name: 'Evento', date: DateTime(2026, 8, 1)),
      );

      expect(period, isNotNull);
      expect(period!.start, DateTime(2026, 8, 1, 0, 0));
      expect(period.end, DateTime(2026, 8, 1, 23, 59));
    });

    test('wraps overnight when end is not after start', () {
      final period = TeamEventPeriodResolver.resolve(
        QuoteEventSnapshot(
          name: 'Festa',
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
      test('commits the team from the first day start to the last day end', () {
        final period = TeamEventPeriodResolver.resolve(
          QuoteEventSnapshot(
            name: 'Casamento',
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
        final period = TeamEventPeriodResolver.resolve(
          QuoteEventSnapshot(
            name: 'Festival',
            date: DateTime(2026, 11, 7),
            endDate: DateTime(2026, 11, 9),
            startTime: '18:00',
            endTime: '02:00',
          ),
        );

        expect(period!.start, DateTime(2026, 11, 7, 18, 0));
        expect(period.end, DateTime(2026, 11, 9, 2, 0));
      });

      test('legacy record (endDate null) keeps the previous period', () {
        final legacy = TeamEventPeriodResolver.resolve(
          QuoteEventSnapshot(
            name: 'Festa',
            date: DateTime(2026, 8, 1),
            startTime: '22:00',
            endTime: '02:00',
          ),
        )!;

        expect(legacy.start, DateTime(2026, 8, 1, 22, 0));
        expect(legacy.end, DateTime(2026, 8, 2, 2, 0));
      });
    });
  });
}
