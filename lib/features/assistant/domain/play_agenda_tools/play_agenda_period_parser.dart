import '../../utils/assistant_text_normalizer.dart';

/// A time-of-day window inside one civil day, expressed in minutes from
/// midnight. [startMinutes] is inclusive, [endMinutes] exclusive.
class PlayAgendaPeriod {
  const PlayAgendaPeriod({
    required this.startMinutes,
    required this.endMinutes,
  });

  static const int minutesPerDay = 1440;

  final int startMinutes;
  final int endMinutes;

  bool get isFullDay =>
      startMinutes == 0 && endMinutes == minutesPerDay;

  /// Applies the window to [day], returning the concrete interval.
  ({DateTime start, DateTime end}) onDay(DateTime day) {
    final base = DateTime(day.year, day.month, day.day);
    return (
      start: base.add(Duration(minutes: startMinutes)),
      end: base.add(Duration(minutes: endMinutes)),
    );
  }

  Map<String, Object?> toDeterministicMap() => {
    'startMinutes': startMinutes,
    'endMinutes': endMinutes,
    'fullDay': isFullDay,
  };
}

/// FEATURE-025 — deterministic time-of-day parser for Agenda queries.
///
/// Turns wording like "depois das 20h", "até as 18h", "das 20h às 23h" or
/// "às 20h" into a [PlayAgendaPeriod]. Pure and deterministic: only explicit
/// clock times are recognized, and an unrecognized phrase yields null so the
/// query keeps its whole-day meaning instead of guessing.
///
/// Deliberately narrow:
/// - a lone time ("às 20h") means a one-hour window starting at that time;
/// - "depois das X" runs from X to the end of the day;
/// - "antes das X" runs from the start of the day to X.
class PlayAgendaPeriodParser {
  const PlayAgendaPeriodParser();

  static final RegExp _timePattern = RegExp(
    r'(\d{1,2})\s*(?:h(?:oras?)?|:)\s*(\d{2})?',
  );

  PlayAgendaPeriod? parse(String sourceText) {
    final folded = AssistantTextNormalizer.fold(sourceText);
    if (folded.trim().isEmpty) return null;

    final matches = <({int start, int end, int minutes})>[];
    for (final m in _timePattern.allMatches(folded)) {
      final hour = int.tryParse(m.group(1) ?? '');
      if (hour == null) continue;
      final minuteRaw = m.group(2);
      final minute = minuteRaw == null ? 0 : int.tryParse(minuteRaw) ?? 0;
      if (hour > 24 || minute > 59) continue;
      if (hour == 24 && minute != 0) continue;
      matches.add((
        start: m.start,
        end: m.end,
        minutes: hour * 60 + minute,
      ));
    }
    if (matches.isEmpty) return null;

    // "de 20h até 23h" / "das 20h às 23h" / "entre 20h e 23h" — two explicit
    // clock times with a connecting preposition become a closed window.
    if (matches.length >= 2) {
      final first = matches[0];
      final second = matches[1];
      final connector = folded.substring(first.end, second.start);
      if (_isRangeConnector(connector)) {
        final start = first.minutes;
        final end = second.minutes;
        if (end > start) {
          return PlayAgendaPeriod(startMinutes: start, endMinutes: end);
        }
      }
    }

    final first = matches.first;
    final prefix = folded.substring(0, first.start);
    final suffix = folded.substring(first.end);

    if (_isAfter(prefix)) {
      return PlayAgendaPeriod(
        startMinutes: first.minutes,
        endMinutes: PlayAgendaPeriod.minutesPerDay,
      );
    }
    if (_isBefore(prefix)) {
      return PlayAgendaPeriod(startMinutes: 0, endMinutes: first.minutes);
    }
    // "20h em diante"
    if (suffix.contains('em diante')) {
      return PlayAgendaPeriod(
        startMinutes: first.minutes,
        endMinutes: PlayAgendaPeriod.minutesPerDay,
      );
    }

    // A lone clock time is a one-hour slot, never a whole day: "tenho algo às
    // 20h?" must not report the whole day as occupied.
    final end = first.minutes + 60;
    return PlayAgendaPeriod(
      startMinutes: first.minutes,
      endMinutes: end > PlayAgendaPeriod.minutesPerDay
          ? PlayAgendaPeriod.minutesPerDay
          : end,
    );
  }

  static bool _isRangeConnector(String connector) {
    final trimmed = connector.trim();
    if (trimmed.isEmpty) return false;
    if (RegExp(r'^(de|das|da|a|as|às|ate|até|e|entre|-|–|—)+$').hasMatch(trimmed)) {
      return true;
    }
    return trimmed == 'ate' || trimmed == 'até';
  }

  static bool _isAfter(String prefix) {
    return prefix.contains('depois') ||
        prefix.contains('apos') ||
        prefix.contains('a partir') ||
        prefix.contains('em diante');
  }

  static bool _isBefore(String prefix) {
    return prefix.contains('antes') ||
        prefix.contains('ate ') ||
        prefix.endsWith('ate') ||
        prefix.contains('até ');
  }
}
