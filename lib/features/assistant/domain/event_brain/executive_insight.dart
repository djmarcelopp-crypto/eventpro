import 'executive_impact.dart';

/// FEATURE-009 — single executive insight with known origin.
class ExecutiveInsight {
  const ExecutiveInsight({
    required this.id,
    required this.title,
    required this.origin,
    required this.reason,
    this.impact = ExecutiveImpact.medium,
  });

  final String id;
  final String title;
  final String origin;
  final String reason;
  final ExecutiveImpact impact;

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'title': title,
    'origin': origin,
    'reason': reason,
    'impact': impact.labelPt,
  };
}
