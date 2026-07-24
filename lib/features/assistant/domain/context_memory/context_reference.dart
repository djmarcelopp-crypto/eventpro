import 'context_entity_kind.dart';

/// FEATURE-011 — short/ambiguous reference in user text (e.g. "a equipe").
class ContextReference {
  const ContextReference({required this.rawPhrase, this.expectedKind});

  final String rawPhrase;
  final ContextEntityKind? expectedKind;

  Map<String, Object?> toDeterministicMap() => {
    'rawLength': rawPhrase.length,
    'expectedKind': expectedKind?.name,
  };
}
