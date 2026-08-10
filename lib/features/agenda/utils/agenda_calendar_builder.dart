import '../models/agenda_occupancy.dart';
import '../models/agenda_month_day.dart';

/// Builds the pure grid of days for a monthly calendar. Handles the grid
/// alignment (weekday offset), month boundaries and conflict detection.
/// No Flutter, no Riverpod — fully unit-testable.
abstract class AgendaCalendarBuilder {
  /// Number of cells shown: up to 6 full weeks (42) always, so the grid size
  /// is stable across months.
  static const int gridSize = 42;

  /// Builds all [gridSize] cells for the month that contains [reference].
  ///
  /// [firstDayOfWeek] uses `DateTime.weekday` numbering (1 = Monday, ...
  /// 7 = Sunday). Defaults to Sunday (7), a common calendar start for
  /// Brazilian event planning.
  static List<AgendaMonthDay> buildForMonth({
    required DateTime reference,
    required List<AgendaOccupancy> occupancies,
    int firstDayOfWeek = DateTime.sunday,
  }) {
    final month = DateTime(reference.year, reference.month);

    final byCivilDate = _indexOccupanciesByCivilDate(occupancies);

    final leadingOffset = _leadingOffset(month.weekday, firstDayOfWeek);
    final firstCell = DateTime(month.year, month.month, 1).subtract(
      Duration(days: leadingOffset),
    );

    return List.generate(gridSize, (index) {
      final date = DateTime(firstCell.year, firstCell.month, firstCell.day)
          .add(Duration(days: index));
      final isInMonth = date.month == month.month;
      final key = _civilDateKeyOf(date);
      final dayOccurrences = byCivilDate[key] ?? const [];
      return AgendaMonthDay(
        date: date,
        isInMonth: isInMonth,
        occupancies: dayOccurrences,
        hasConflict: isInMonth && _hasOverlap(dayOccurrences),
      );
    });
  }

  /// Groups occupancies by their civil start date (year/month/day only, time
  /// ignored) using a fixed-width key, so days of adjacent months never
  /// collide in the grid.
  static Map<String, List<AgendaOccupancy>> _indexOccupanciesByCivilDate(
    List<AgendaOccupancy> occupancies,
  ) {
    final byDate = <String, List<AgendaOccupancy>>{};
    for (final occupancy in occupancies) {
      final s = occupancy.start;
      final key = _civilDateKeyOf(DateTime(s.year, s.month, s.day));
      byDate.putIfAbsent(key, () => <AgendaOccupancy>[]).add(occupancy);
    }
    return byDate;
  }

  static String _civilDateKeyOf(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  /// Number of leading cells so that the first day lands in the correct
  /// column for the chosen week start.
  static int _leadingOffset(int firstWeekday, int firstDayOfWeek) {
    final diff = firstWeekday - firstDayOfWeek;
    if (diff >= 0) {
      return diff;
    }
    // Wrap around the week (e.g. a month that starts on Monday when the
    // week begins on Sunday gives an offset of 1).
    return diff + 7;
  }

  /// True when at least two occupancies overlap using the half-open rule
  /// (the same rule already used by `AgendaOverlapChecker`).
  static bool _hasOverlap(List<AgendaOccupancy> occurrences) {
    for (var i = 0; i < occurrences.length; i++) {
      for (var j = i + 1; j < occurrences.length; j++) {
        final a = occurrences[i];
        final b = occurrences[j];
        final overlaps = a.start.isBefore(b.end) && b.start.isBefore(a.end);
        if (overlaps) {
          return true;
        }
      }
    }
    return false;
  }
}
