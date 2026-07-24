/// FEATURE-006 — event referenced in the daily snapshot (known facts only).
class DailyEventRef {
  const DailyEventRef({
    required this.id,
    required this.title,
    this.whenLabel,
    this.statusLabel,
    this.needsAttention = false,
    this.hasCriticalRisk = false,
  });

  final String id;
  final String title;
  final String? whenLabel;
  final String? statusLabel;
  final bool needsAttention;
  final bool hasCriticalRisk;

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'title': title,
    'whenLabel': whenLabel,
    'statusLabel': statusLabel,
    'needsAttention': needsAttention,
    'hasCriticalRisk': hasCriticalRisk,
  };
}
