import 'preparation_category.dart';
import 'preparation_status.dart';

/// FEATURE-008 — preparation issue (detected from known facts only).
class PreparationIssue {
  const PreparationIssue({
    required this.id,
    required this.title,
    required this.reason,
    this.category,
    this.severity = 'ATTENTION',
    this.status = PreparationStatus.attention,
  });

  final String id;
  final String title;
  final String reason;
  final PreparationCategory? category;
  final String severity;
  final PreparationStatus status;

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'title': title,
    'reason': reason,
    'category': category?.labelPt,
    'severity': severity,
    'status': status.labelPt,
  };
}
