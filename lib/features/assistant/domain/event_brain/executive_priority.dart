import 'executive_impact.dart';

/// FEATURE-009 — consolidated executive priority (deduplicated).
class ExecutivePriority {
  const ExecutivePriority({
    required this.id,
    required this.title,
    required this.origin,
    required this.justification,
    required this.impact,
  });

  final String id;
  final String title;
  final String origin;
  final String justification;
  final ExecutiveImpact impact;

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'title': title,
    'origin': origin,
    'justification': justification,
    'impact': impact.labelPt,
  };
}
