import 'preparation_item.dart';

/// FEATURE-008 — readiness checklist (read-only view of known items).
class PreparationChecklist {
  const PreparationChecklist({required this.items});

  final List<PreparationItem> items;

  Map<String, Object?> toDeterministicMap() => {
    'itemCount': items.length,
    'items': items.map((i) => i.toDeterministicMap()).toList(),
  };
}
