/// Derived, allowlisted facts about one module query.
///
/// Some questions are not answered by a list of rows: "estou livre sábado?" and
/// "tenho conflito no sábado?" need the *analysis* of the rows. This value
/// carries that analysis so it travels with the module result instead of being
/// recomputed (or guessed) later by the reasoning layer.
///
/// Never exposes ERP ids and never mutates the ERP.
class PlayModuleQueryAnalysis {
  const PlayModuleQueryAnalysis({
    required this.status,
    this.freeIntervals = const [],
    this.conflictPairs = const [],
    this.occupancyCount = 0,
  });

  /// `free` | `busy` | `partial` | `clear` | `conflicts`.
  final String status;

  /// Free windows inside the queried interval (agenda availability).
  final List<PlayModuleQueryInterval> freeIntervals;

  /// Overlapping pairs, as `first|second` titles.
  final List<String> conflictPairs;

  /// How many occupancies overlapped the queried interval.
  final int occupancyCount;

  bool get hasConflicts => conflictPairs.isNotEmpty;

  Map<String, Object?> toDeterministicMap() => {
    'status': status,
    'freeIntervals': freeIntervals.map((i) => i.toDeterministicMap()).toList(),
    'conflictPairs': conflictPairs,
    'occupancyCount': occupancyCount,
  };
}

/// One interval inside the queried period.
class PlayModuleQueryInterval {
  const PlayModuleQueryInterval({required this.start, required this.end});

  final DateTime start;
  final DateTime end;

  /// `HH:mm-HH:mm`.
  String get label => '${_hhmm(start)}-${_hhmm(end)}';

  static String _hhmm(DateTime value) {
    final h = value.hour.toString().padLeft(2, '0');
    final m = value.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  Map<String, Object?> toDeterministicMap() => {
    'label': label,
    'startMinutes': start.hour * 60 + start.minute,
    'endMinutes': end.hour * 60 + end.minute,
  };
}
