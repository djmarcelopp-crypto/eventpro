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

/// Extracts the first canonical public quote number from [raw], uppercased.
///
/// Returns null when absent or only a partial/malformed token is present.
String? extractQuotePublicNumber(String raw) {
  final match = _quotePublicNumberExtractPattern.firstMatch(raw);
  return match?.group(0)?.toUpperCase();
}

/// True when [raw] (trimmed) is exactly one canonical `ORC-AAAA-NNNN`.
bool isCanonicalQuotePublicNumber(String raw) {
  final normalized = raw.trim().toUpperCase();
  if (normalized.isEmpty) return false;
  return extractQuotePublicNumber(normalized) == normalized;
}
