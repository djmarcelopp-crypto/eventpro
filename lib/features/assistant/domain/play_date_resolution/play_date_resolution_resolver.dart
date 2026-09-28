import '../../parsers/date_extractor.dart';
import 'play_date_resolution_model.dart';

/// Deterministic PLAY date resolution with injectable clock.
///
/// Extends [DateExtractor] with high-level window phrases (próxima semana,
/// fim de semana, este mês, mês que vem) and today/ontem. Never invents —
/// resolves only what the user text says, with a concrete date window.
class LocalPlayDateResolver {
  LocalPlayDateResolver({DateTime Function()? clock})
    : _clock = clock ?? DateTime.now,
      _extractor = DateExtractor(clock: clock);

  final DateTime Function() _clock;
  final DateExtractor _extractor;

  PlayDateResolution resolve(String sourceText) {
    final folded = sourceText.trim().toLowerCase();
    final now = _clock();
    final today = DateTime(now.year, now.month, now.day);

    if (_hasAny(folded, const ['proxima semana', 'próxima semana'])) {
      final from = _nextWeekday(today, DateTime.monday, forceNext: true);
      return PlayDateResolution.window(
        from: from,
        to: from.add(const Duration(days: 6)),
        label: 'próxima semana',
        originalPhrase: _matched(folded, const [
          'proxima semana',
          'próxima semana',
        ]),
      );
    }
    if (_hasAny(folded, const ['esta semana', 'essa semana'])) {
      final from = _currentWeekMonday(today);
      return PlayDateResolution.window(
        from: from,
        to: from.add(const Duration(days: 6)),
        label: 'esta semana',
        originalPhrase: _matched(folded, const ['esta semana', 'essa semana']),
      );
    }
    if (_hasAny(folded, const ['fim de semana', 'final de semana'])) {
      final from = _nextWeekday(today, DateTime.saturday);
      return PlayDateResolution.window(
        from: from,
        to: from.add(const Duration(days: 1)),
        label: 'fim de semana',
        originalPhrase: _matched(folded, const [
          'fim de semana',
          'final de semana',
        ]),
      );
    }
    if (_hasAny(folded, const ['proximo mes', 'próximo mês']) ||
        _hasAny(folded, const ['mes que vem', 'mês que vem'])) {
      final first = DateTime(today.year, today.month + 1, 1);
      final last = DateTime(today.year, today.month + 2, 0);
      return PlayDateResolution.window(
        from: first,
        to: last,
        label: 'próximo mês',
        originalPhrase: _matched(folded, const [
          'proximo mes',
          'próximo mês',
          'mes que vem',
          'mês que vem',
        ]),
      );
    }
    if (_hasAny(folded, const [
      'este mes',
      'este mês',
      'esse mes',
      'esse mês',
    ])) {
      final first = DateTime(today.year, today.month, 1);
      final last = DateTime(today.year, today.month + 1, 0);
      return PlayDateResolution.window(
        from: first,
        to: last,
        label: 'este mês',
        originalPhrase: _matched(folded, const [
          'este mes',
          'este mês',
          'esse mes',
          'esse mês',
        ]),
      );
    }
    if (RegExp(r'\bhoje\b').hasMatch(folded)) {
      return PlayDateResolution.single(today, originalPhrase: 'hoje');
    }
    if (RegExp(r'\bontem\b').hasMatch(folded)) {
      return PlayDateResolution.single(
        today.subtract(const Duration(days: 1)),
        originalPhrase: 'ontem',
      );
    }
    if (RegExp(r'\bproximo evento\b|\bpróximo evento\b').hasMatch(folded)) {
      return PlayDateResolution.openWindow(
        today,
        label: 'próximo evento',
        originalPhrase: 'próximo evento',
      );
    }

    // Fallback to deterministic DateExtractor entities.
    final extraction = _extractor.extract(sourceText);
    final dates = <DateTime>{};
    final issues = <String>[];
    for (final issue in extraction.issues) {
      issues.add(issue.type.name);
    }
    for (final entity in extraction.entities) {
      final raw = entity.normalizedValue;
      if (raw == null || raw.isEmpty) continue;
      final parsed = DateTime.tryParse(raw);
      if (parsed == null) continue;
      dates.add(DateTime(parsed.year, parsed.month, parsed.day));
    }
    if (dates.isEmpty) {
      return PlayDateResolution.none(originalPhrase: sourceText.trim());
    }
    final sorted = dates.toList()..sort();
    if (sorted.length == 1) {
      return PlayDateResolution.single(
        sorted.first,
        originalPhrase: sourceText.trim(),
        issues: issues,
      );
    }
    return PlayDateResolution.window(
      from: sorted.first,
      to: sorted.last,
      originalPhrase: sourceText.trim(),
      issues: issues,
    );
  }

  static bool _hasAny(String folded, List<String> needles) {
    for (final needle in needles) {
      if (folded.contains(needle)) return true;
    }
    return false;
  }

  static String? _matched(String folded, List<String> needles) {
    for (final needle in needles) {
      if (folded.contains(needle)) return needle;
    }
    return null;
  }

  static DateTime _nextWeekday(
    DateTime today,
    int weekday, {
    bool forceNext = false,
  }) {
    var delta = (weekday - today.weekday) % 7;
    if (delta == 0 && forceNext) delta = 7;
    return today.add(Duration(days: delta));
  }

  /// Monday of the current calendar week (may be in the past).
  static DateTime _currentWeekMonday(DateTime today) {
    return today.subtract(Duration(days: today.weekday - DateTime.monday));
  }
}
