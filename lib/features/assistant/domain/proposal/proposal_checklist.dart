import 'proposal_checklist_status.dart';

/// FEATURE-004 — single checklist row.
class ProposalChecklistItem {
  const ProposalChecklistItem({
    required this.id,
    required this.label,
    required this.status,
  });

  final String id;
  final String label;
  final ProposalChecklistStatus status;

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'label': label,
    'status': status.labelPt,
  };
}

/// FEATURE-004 — automatic proposal checklist.
class ProposalChecklist {
  const ProposalChecklist({required this.items, required this.generatedAt});

  final List<ProposalChecklistItem> items;
  final DateTime generatedAt;

  int get confirmedCount =>
      items.where((i) => i.status == ProposalChecklistStatus.confirmed).length;

  int get unknownCount =>
      items.where((i) => i.status == ProposalChecklistStatus.unknown).length;

  Map<String, Object?> toDeterministicMap() => {
    'items': items.map((i) => i.toDeterministicMap()).toList(),
    'confirmedCount': confirmedCount,
    'unknownCount': unknownCount,
    'generatedAt': generatedAt.toUtc().toIso8601String(),
  };
}
