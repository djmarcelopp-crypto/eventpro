/// Conversation reference kept in session context (not ERP persistence).
class ContextReference {
  const ContextReference({
    required this.id,
    required this.kind,
    required this.value,
    this.source = 'conversation',
  });

  final String id;
  final String kind;
  final String value;
  final String source;

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'kind': kind,
    'value': value,
    'source': source,
    'persists': false,
  };
}
