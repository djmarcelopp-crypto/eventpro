import 'context_entity_kind.dart';

/// FEATURE-011 — known entity in the active PLAY session (never invented).
class ContextEntity {
  const ContextEntity({
    required this.id,
    required this.kind,
    required this.label,
    this.relatedEventLabel,
  });

  final String id;
  final ContextEntityKind kind;
  final String label;
  final String? relatedEventLabel;

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'kind': kind.name,
    'labelLength': label.length,
    'hasRelatedEvent': relatedEventLabel != null,
  };
}
