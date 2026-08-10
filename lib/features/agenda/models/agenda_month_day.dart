import 'agenda_occupancy.dart';

/// A single day cell of the monthly calendar grid. Immutable and pure —
/// built by [AgendaCalendarBuilder], never persisted.
class AgendaMonthDay {
  const AgendaMonthDay({
    required this.date,
    required this.isInMonth,
    required this.occupancies,
    required this.hasConflict,
  });

  /// The civil date this cell represents.
  final DateTime date;

  /// Whether this day belongs to the currently displayed month. Days used
  /// only to align the grid (leading/trailing) are `false`.
  final bool isInMonth;

  /// Occupancies starting on this day.
  final List<AgendaOccupancy> occupancies;

  /// True when at least two occupancies overlap on this day.
  final bool hasConflict;

  bool get isEmpty => occupancies.isEmpty;
}
