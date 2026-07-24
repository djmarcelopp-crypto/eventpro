/// Entity mentioned during an operational session (in-memory only).
class ContextEntity {
  const ContextEntity({
    required this.id,
    required this.kind,
    required this.label,
    this.attributes = const {},
  });

  final String id;
  final String kind;
  final String label;
  final Map<String, Object?> attributes;

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'kind': kind,
    'label': label,
    'attributes': attributes,
    'persists': false,
  };
}
