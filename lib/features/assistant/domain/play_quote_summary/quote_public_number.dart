/// Deterministic public quote-number helpers (`ORC-AAAA-NNNN`).
///
/// Single production pattern shared by classifier, PLAY pipeline, structured
/// read resolution and the quotes PLAY adapter. Word boundaries prevent
/// partial matches (`ORC-2026-00012`, `XORC-…`, `…0001ABC`).
const String quotePublicNumberPatternSource = r'ORC-\d{4}-\d{4}';

final RegExp _quotePublicNumberExtractPattern = RegExp(
  '\\b$quotePublicNumberPatternSource\\b',
  caseSensitive: false,
);

/// One canonical match located in source text (uppercased value + span).
final class CanonicalQuotePublicNumberMatch {
  const CanonicalQuotePublicNumberMatch({
    required this.value,
    required this.start,
    required this.end,
  });

  final String value;
  final int start;
  final int end;
}

/// Extracts the first canonical public quote number from [raw], uppercased.
///
/// Returns null when absent or only a partial/malformed token is present.
String? extractQuotePublicNumber(String raw) {
  final match = _quotePublicNumberExtractPattern.firstMatch(raw);
  return match?.group(0)?.toUpperCase();
}

/// Collects every canonical match with span, using the shared extract pattern.
List<CanonicalQuotePublicNumberMatch> collectCanonicalQuotePublicNumberMatches(
  String raw,
) {
  return [
    for (final match in _quotePublicNumberExtractPattern.allMatches(raw))
      CanonicalQuotePublicNumberMatch(
        value: match.group(0)!.toUpperCase(),
        start: match.start,
        end: match.end,
      ),
  ];
}

/// Collects every canonical `ORC-AAAA-NNNN` match in [raw], uppercased.
///
/// Does not deduplicate — callers decide. Uses the same grammar as
/// [extractQuotePublicNumber].
List<String> collectCanonicalQuotePublicNumbers(String raw) {
  return [
    for (final match in collectCanonicalQuotePublicNumberMatches(raw))
      match.value,
  ];
}

/// True when [raw] (trimmed) is exactly one canonical `ORC-AAAA-NNNN`.
bool isCanonicalQuotePublicNumber(String raw) {
  final normalized = raw.trim().toUpperCase();
  if (normalized.isEmpty) return false;
  return extractQuotePublicNumber(normalized) == normalized;
}
