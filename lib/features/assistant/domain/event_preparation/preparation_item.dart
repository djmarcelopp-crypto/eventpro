import 'preparation_category.dart';
import 'preparation_status.dart';

/// FEATURE-008 — single checklist item (immutable; never mutates ERP).
class PreparationItem {
  const PreparationItem({
    required this.id,
    required this.category,
    required this.title,
    required this.status,
    required this.reason,
  });

  final String id;
  final PreparationCategory category;
  final String title;
  final PreparationStatus status;
  final String reason;

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'category': category.labelPt,
    'title': title,
    'status': status.labelPt,
    'reason': reason,
  };
}
