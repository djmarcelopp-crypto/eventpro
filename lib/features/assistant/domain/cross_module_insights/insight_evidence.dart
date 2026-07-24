import 'insight_source.dart';

/// FEATURE-013 — cited evidence from an existing snapshot (echo only).
class InsightEvidence {
  const InsightEvidence({
    required this.id,
    required this.source,
    required this.claim,
  });

  final String id;
  final InsightSource source;
  final String claim;

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'source': source.name,
    'claimLength': claim.length,
    'createsFact': false,
  };
}
