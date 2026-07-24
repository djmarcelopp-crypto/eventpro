import 'preparation_category.dart';
import 'preparation_status.dart';

/// FEATURE-008 — readiness score 0–100 from known information only.
class PreparationReadiness {
  const PreparationReadiness({
    required this.scorePercent,
    required this.knownItemCount,
    required this.readyCount,
    required this.attentionCount,
    required this.blockedCount,
    required this.unknownCount,
    this.byCategory = const {},
    this.label = 'UNKNOWN',
  });

  final int scorePercent;
  final int knownItemCount;
  final int readyCount;
  final int attentionCount;
  final int blockedCount;
  final int unknownCount;
  final Map<PreparationCategory, PreparationStatus> byCategory;
  final String label;

  Map<String, Object?> toDeterministicMap() => {
    'scorePercent': scorePercent,
    'knownItemCount': knownItemCount,
    'readyCount': readyCount,
    'attentionCount': attentionCount,
    'blockedCount': blockedCount,
    'unknownCount': unknownCount,
    'label': label,
    'byCategory': {
      for (final e in byCategory.entries) e.key.labelPt: e.value.labelPt,
    },
  };
}
