/// Deterministic public contract-number helpers (`CTR-AAAA-NNNN`).
///
/// Mirrors `quote_public_number.dart`. `CTR-` is the production prefix issued by
/// `ContractService._nextContractNumber` (`CTR-$year-` + 4-digit sequence), so
/// the grammar here is the same one the ERP actually writes.
///
/// Word boundaries prevent partial matches (`CTR-2026-00012`, `XCTR-…`,
/// `…0001ABC`).
const String contractPublicNumberPatternSource = r'CTR-\d{4}-\d{4}';

final RegExp _contractPublicNumberExtractPattern = RegExp(
  '\\b$contractPublicNumberPatternSource\\b',
  caseSensitive: false,
);

/// One canonical match located in source text (uppercased value + span).
final class CanonicalContractPublicNumberMatch {
  const CanonicalContractPublicNumberMatch({
    required this.value,
    required this.start,
    required this.end,
  });

  final String value;
  final int start;
  final int end;
}

/// Extracts the first canonical public contract number from [raw], uppercased.
///
/// Returns null when absent or only a partial/malformed token is present.
String? extractContractPublicNumber(String raw) {
  final match = _contractPublicNumberExtractPattern.firstMatch(raw);
  return match?.group(0)?.toUpperCase();
}

/// Collects every canonical match with span, using the shared extract pattern.
List<CanonicalContractPublicNumberMatch>
collectCanonicalContractPublicNumberMatches(String raw) {
  return [
    for (final match in _contractPublicNumberExtractPattern.allMatches(raw))
      CanonicalContractPublicNumberMatch(
        value: match.group(0)!.toUpperCase(),
        start: match.start,
        end: match.end,
      ),
  ];
}

/// Collects every canonical `CTR-AAAA-NNNN` match in [raw], uppercased.
///
/// Does not deduplicate — callers decide. Uses the same grammar as
/// [extractContractPublicNumber].
List<String> collectCanonicalContractPublicNumbers(String raw) {
  return [
    for (final match in collectCanonicalContractPublicNumberMatches(raw))
      match.value,
  ];
}

/// True when [raw] (trimmed) is exactly one canonical `CTR-AAAA-NNNN`.
bool isCanonicalContractPublicNumber(String raw) {
  final normalized = raw.trim().toUpperCase();
  if (normalized.isEmpty) return false;
  return extractContractPublicNumber(normalized) == normalized;
}
