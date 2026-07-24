/// FEATURE-004 — missing information item (never assumes a value).
class ProposalPendingItem {
  const ProposalPendingItem({
    required this.id,
    required this.message,
    required this.fieldKey,
  });

  final String id;
  final String message;
  final String fieldKey;

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'message': message,
    'fieldKey': fieldKey,
  };
}
