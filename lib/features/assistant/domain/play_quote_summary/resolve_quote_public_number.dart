import 'quote_public_number.dart';

/// Resolves at most one public quote number for PLAY interpretation.
///
/// Collects **all** canonical and spoken candidates first (no early-return),
/// validates each integrally, canonicalizes, deduplicates identical values,
/// and returns `ORC-YYYY-NNNN` only when exactly one distinct value remains.
///
/// Canonical spans come from [collectCanonicalQuotePublicNumberMatches] — the
/// same grammar used by [extractQuotePublicNumber] / [collectCanonicalQuotePublicNumbers].
///
/// Returns null when:
/// - zero candidates;
/// - two or more distinct canonical values;
/// - any ORC-started structure is invalid or has trailing/extra digits;
/// - a bare `YYYY NNNN` orphan appears after an ORC context (second reference).
///
/// Does not rewrite user-visible text. Does not perform fuzzy matching.
String? resolveQuotePublicNumber(String input) {
  final outcome = _analyzeQuotePublicNumbers(input);
  if (outcome.rejected) return null;
  if (outcome.distinctCanonicals.length != 1) return null;
  return outcome.distinctCanonicals.first;
}

/// True when the message contains an ORC structure that was rejected
/// (invalid/exceeded) or multiple distinct public numbers.
///
/// Used by the classifier soft `readQuote` path (InvalidNumber UX) without
/// inventing a second grammar.
bool hasRejectedOrAmbiguousQuotePublicNumber(String input) {
  final outcome = _analyzeQuotePublicNumbers(input);
  return outcome.rejected || outcome.distinctCanonicals.length > 1;
}

final class _QuoteNumberAnalysis {
  const _QuoteNumberAnalysis({
    required this.distinctCanonicals,
    required this.rejected,
  });

  final List<String> distinctCanonicals;
  final bool rejected;
}

_QuoteNumberAnalysis _analyzeQuotePublicNumbers(String input) {
  final covered = <_Span>{};
  final canonicals = <String>[];

  // 1) Canonical spans — single grammar source (shared RegExp).
  for (final match in collectCanonicalQuotePublicNumberMatches(input)) {
    canonicals.add(match.value);
    covered.add(_Span(match.start, match.end));
  }

  // Incomplete hyphenated ORC- attempts (e.g. ORC-26-1, ORC-2026-00012).
  if (_hasInvalidHyphenatedOrcAttempt(input, covered)) {
    return const _QuoteNumberAnalysis(
      distinctCanonicals: [],
      rejected: true,
    );
  }

  // 2) Spoken / spaced candidates with unambiguous prefix.
  final spoken = _collectSpokenCandidates(input, covered);
  if (spoken.rejected) {
    return const _QuoteNumberAnalysis(
      distinctCanonicals: [],
      rejected: true,
    );
  }
  canonicals.addAll(spoken.values);
  covered.addAll(spoken.covered);

  // 3) Orphan YYYY NNNN after an ORC context → second reference → reject.
  if (canonicals.isNotEmpty && _hasOrphanYearSeq(input, covered)) {
    return const _QuoteNumberAnalysis(
      distinctCanonicals: [],
      rejected: true,
    );
  }

  final distinct = canonicals.toSet().toList()..sort();
  return _QuoteNumberAnalysis(
    distinctCanonicals: distinct,
    rejected: false,
  );
}

bool _hasInvalidHyphenatedOrcAttempt(String input, Set<_Span> covered) {
  final upper = input.toUpperCase();
  var start = 0;
  while (true) {
    final idx = upper.indexOf('ORC-', start);
    if (idx < 0) return false;
    final beforeOk = idx == 0 || !_isAsciiAlnum(upper.codeUnitAt(idx - 1));
    if (beforeOk) {
      final alreadyCovered = covered.any((s) => s.contains(idx));
      if (!alreadyCovered) {
        // Consume ORC- then digits-digits; valid 4-4 already covered by collect.
        final rest = upper.substring(idx + 4);
        final m = RegExp(r'^(\d+)-(\d+)').firstMatch(rest);
        if (m != null) {
          final year = m.group(1)!;
          final seq = m.group(2)!;
          if (year.length != 4 || seq.length != 4) return true;
          // 4-4 but failed word-boundary (adjacent alnum after) → reject.
          final end = idx + 4 + m.end;
          if (end < upper.length && _isAsciiAlnum(upper.codeUnitAt(end))) {
            return true;
          }
        } else {
          // ORC- without digit-digit shape still counts as started → reject.
          return true;
        }
      }
    }
    start = idx + 4;
  }
}

final class _SpokenCollectResult {
  const _SpokenCollectResult({
    required this.values,
    required this.covered,
    required this.rejected,
  });

  final List<String> values;
  final Set<_Span> covered;
  final bool rejected;
}

_SpokenCollectResult _collectSpokenCandidates(
  String input,
  Set<_Span> alreadyCovered,
) {
  final values = <String>[];
  final covered = <_Span>{};
  final lower = input.toLowerCase();
  var i = 0;
  while (i < lower.length) {
    final prefix = _matchSpokenPrefix(lower, i);
    if (prefix == null) {
      i++;
      continue;
    }
    final prefixStart = i;
    final prefixEnd = i + prefix.length;
    // Skip if this region already belongs to a canonical match.
    if (alreadyCovered.any((s) => s.overlaps(prefixStart, prefixEnd))) {
      i = prefixEnd;
      continue;
    }

    var j = prefixEnd;
    while (j < input.length && _isSpace(input.codeUnitAt(j))) {
      j++;
    }
    final year = _readExactDigits(input, j, 4);
    if (year == null) {
      // Prefix started but year missing/incomplete.
      if (j < input.length && _isDigit(input.codeUnitAt(j))) {
        return const _SpokenCollectResult(
          values: [],
          covered: {},
          rejected: true,
        );
      }
      // Bare "orçamento" without digits — not an ORC candidate.
      i = prefixEnd;
      continue;
    }
    var k = year.end;
    while (k < input.length && _isSpace(input.codeUnitAt(k))) {
      k++;
    }
    final seq = _readExactDigits(input, k, 4);
    if (seq == null) {
      return const _SpokenCollectResult(
        values: [],
        covered: {},
        rejected: true,
      );
    }
    // Integral validation of the spoken reference trail.
    if (_hasInvalidSpokenTrail(input, seq.end)) {
      return const _SpokenCollectResult(
        values: [],
        covered: {},
        rejected: true,
      );
    }
    final canonical = 'ORC-${year.text}-${seq.text}';
    if (!isCanonicalQuotePublicNumber(canonical)) {
      return const _SpokenCollectResult(
        values: [],
        covered: {},
        rejected: true,
      );
    }
    values.add(canonical);
    covered.add(_Span(prefixStart, seq.end));
    i = seq.end;
  }
  return _SpokenCollectResult(
    values: values,
    covered: covered,
    rejected: false,
  );
}

/// Rejects glued alphanumeric continuation and excess digits after
/// spaces/punctuation (`0001ABC`, `0001-9`, `0001 9`).
/// Allows sentence punctuation without a following digit (`0001?`, `0001.`,
/// `0001, confirme`).
bool _hasInvalidSpokenTrail(String input, int seqEnd) {
  if (seqEnd >= input.length) return false;
  final immediate = input.codeUnitAt(seqEnd);
  // Glued letter/digit continuation → reject whole message.
  if (_isAsciiAlnum(immediate)) return true;

  var trail = seqEnd;
  while (trail < input.length) {
    final c = input.codeUnitAt(trail);
    if (_isSpace(c) || _isAllowedSpokenSeparator(c)) {
      trail++;
      continue;
    }
    break;
  }
  if (trail < input.length && _isDigit(input.codeUnitAt(trail))) {
    return true;
  }
  return false;
}

/// Prefers longer prefixes (`orcamento` before `orc`).
String? _matchSpokenPrefix(String lower, int i) {
  const prefixes = ['orcamento', 'orçamento', 'orc'];
  for (final p in prefixes) {
    // Folded input may have lost accents — also try ascii form.
    final variants = p == 'orçamento' ? const ['orçamento', 'orcamento'] : [p];
    for (final v in variants) {
      if (i + v.length > lower.length) continue;
      if (lower.substring(i, i + v.length) != v) continue;
      final beforeOk = i == 0 || !_isAsciiAlnum(lower.codeUnitAt(i - 1));
      final afterIdx = i + v.length;
      final afterOk =
          afterIdx >= lower.length || !_isAsciiAlnum(lower.codeUnitAt(afterIdx));
      if (beforeOk && afterOk) return v;
    }
  }
  return null;
}

bool _hasOrphanYearSeq(String input, Set<_Span> covered) {
  final re = RegExp(r'(?<![\dA-Za-z])(\d{4})\s+(\d{4})(?![\dA-Za-z])');
  for (final m in re.allMatches(input)) {
    final span = _Span(m.start, m.end);
    if (covered.any((c) => c.overlaps(span.start, span.end))) continue;
    return true;
  }
  return false;
}

final class _DigitRun {
  const _DigitRun(this.text, this.end);
  final String text;
  final int end;
}

_DigitRun? _readExactDigits(String input, int start, int count) {
  if (start >= input.length) return null;
  if (start > 0 && _isDigit(input.codeUnitAt(start - 1))) return null;
  if (start + count > input.length) return null;
  for (var i = 0; i < count; i++) {
    if (!_isDigit(input.codeUnitAt(start + i))) return null;
  }
  final end = start + count;
  if (end < input.length && _isDigit(input.codeUnitAt(end))) return null;
  return _DigitRun(input.substring(start, end), end);
}

final class _Span {
  const _Span(this.start, this.end);
  final int start;
  final int end;

  bool contains(int index) => index >= start && index < end;

  bool overlaps(int otherStart, int otherEnd) =>
      start < otherEnd && otherStart < end;

  @override
  bool operator ==(Object other) =>
      other is _Span && other.start == start && other.end == end;

  @override
  int get hashCode => Object.hash(start, end);
}

bool _isDigit(int code) => code >= 48 && code <= 57;

bool _isSpace(int code) =>
    code == 0x20 || code == 0x09 || code == 0x0A || code == 0x0D;

bool _isAsciiAlnum(int code) {
  final isDigit = code >= 48 && code <= 57;
  final isUpper = code >= 65 && code <= 90;
  final isLower = code >= 97 && code <= 122;
  return isDigit || isUpper || isLower;
}

/// Sentence / token separators allowed after a spoken ORC (not digits).
bool _isAllowedSpokenSeparator(int code) {
  // . , ? ! : ; - ' "
  return code == 0x2E ||
      code == 0x2C ||
      code == 0x3F ||
      code == 0x21 ||
      code == 0x3A ||
      code == 0x3B ||
      code == 0x2D ||
      code == 0x27 ||
      code == 0x22;
}
