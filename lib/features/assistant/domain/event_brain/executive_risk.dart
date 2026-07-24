import 'executive_impact.dart';

/// FEATURE-009 — grouped executive risk (never invents).
class ExecutiveRisk {
  const ExecutiveRisk({
    required this.id,
    required this.category,
    required this.title,
    required this.reason,
    required this.origins,
    this.impact = ExecutiveImpact.high,
  });

  final String id;
  final String category;
  final String title;
  final String reason;
  final List<String> origins;
  final ExecutiveImpact impact;

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'category': category,
    'title': title,
    'reason': reason,
    'origins': origins,
    'impact': impact.labelPt,
  };
}
