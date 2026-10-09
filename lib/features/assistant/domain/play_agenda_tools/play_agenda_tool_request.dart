import 'play_agenda_tool_id.dart';

/// PLAY Agenda tool request — one deterministic tool invocation.
///
/// [date] is the anchor civil day. [periodStart]/[periodEnd] narrow the queried
/// interval to a time-of-day window (e.g. "depois das 20h") and may cross
/// midnight. [term] is the free text used by [PlayAgendaToolId.findEvent].
class PlayAgendaToolRequest {
  const PlayAgendaToolRequest({
    required this.toolId,
    this.date,
    this.windowFrom,
    this.windowTo,
    this.periodStart,
    this.periodEnd,
    this.term,
    this.limit = defaultLimit,
    this.now,
  });

  static const int defaultLimit = 50;

  final PlayAgendaToolId toolId;
  final DateTime? date;
  final DateTime? windowFrom;
  final DateTime? windowTo;
  final DateTime? periodStart;
  final DateTime? periodEnd;
  final String? term;
  final int limit;

  /// Reference instant for tools that resolve "next" (never from the device
  /// clock inside the pure layer — the caller injects it).
  final DateTime? now;

  /// The interval actually queried: the explicit period when present, otherwise
  /// the civil day(s) derived from [date] / [windowFrom] .. [windowTo].
  ({DateTime start, DateTime end})? resolveInterval() {
    if (periodStart != null && periodEnd != null) {
      return (start: periodStart!, end: periodEnd!);
    }
    final anchor = date ?? windowFrom;
    if (anchor == null) return null;
    final start = DateTime(anchor.year, anchor.month, anchor.day);
    final last = windowTo;
    if (last == null) {
      return (start: start, end: start.add(const Duration(days: 1)));
    }
    // [windowFrom]..[windowTo] are inclusive civil days: the interval ends at
    // the start of the day AFTER [windowTo].
    final end = DateTime(
      last.year,
      last.month,
      last.day,
    ).add(const Duration(days: 1));
    return (
      start: start,
      end: end.isAfter(start) ? end : start.add(const Duration(days: 1)),
    );
  }

  Map<String, Object?> toDeterministicMap() => {
    'toolId': toolId.wireName,
    'date': date?.toIso8601String(),
    'windowFrom': windowFrom?.toIso8601String(),
    'windowTo': windowTo?.toIso8601String(),
    'periodStart': periodStart?.toIso8601String(),
    'periodEnd': periodEnd?.toIso8601String(),
    'hasTerm': (term ?? '').trim().isNotEmpty,
    'limit': limit,
  };
}
