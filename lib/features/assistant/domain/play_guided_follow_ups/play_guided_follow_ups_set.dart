import 'play_guided_follow_up.dart';

/// FEATURE-017 — follow-up set for one PLAY message (≤3).
class PlayGuidedFollowUpsSet {
  factory PlayGuidedFollowUpsSet({
    required String id,
    required String messageId,
    required String? correlationId,
    required List<PlayGuidedFollowUp> items,
    required int duplicatesCollapsed,
    bool limited = false,
  }) {
    if (duplicatesCollapsed < 0) {
      throw ArgumentError.value(
        duplicatesCollapsed,
        'duplicatesCollapsed',
        'must be >= 0',
      );
    }
    if (items.length > 3) {
      throw ArgumentError.value(
        items.length,
        'items',
        'PlayGuidedFollowUpsSet allows at most 3 items',
      );
    }
    final seenIds = <String>{};
    for (final item in items) {
      if (item.messageId != messageId) {
        throw ArgumentError.value(
          item.messageId,
          'items.messageId',
          'must match set messageId ($messageId)',
        );
      }
      if (!seenIds.add(item.id)) {
        throw ArgumentError.value(
          item.id,
          'items.id',
          'duplicate follow-up id in set',
        );
      }
    }
    return PlayGuidedFollowUpsSet._(
      id: id,
      messageId: messageId,
      correlationId: correlationId,
      items: List.unmodifiable(List<PlayGuidedFollowUp>.of(items)),
      duplicatesCollapsed: duplicatesCollapsed,
      limited: limited,
    );
  }

  const PlayGuidedFollowUpsSet._({
    required this.id,
    required this.messageId,
    required this.correlationId,
    required this.items,
    required this.duplicatesCollapsed,
    required this.limited,
  });

  final String id;
  final String messageId;
  final String? correlationId;
  final List<PlayGuidedFollowUp> items;
  final int duplicatesCollapsed;
  final bool limited;

  bool get empty => items.isEmpty;

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'messageId': messageId,
    'hasCorrelationId': correlationId != null,
    'itemCount': items.length,
    'duplicatesCollapsed': duplicatesCollapsed,
    'limited': limited,
    'empty': empty,
    'items': items.map((i) => i.toDeterministicMap()).toList(),
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PlayGuidedFollowUpsSet &&
          other.id == id &&
          other.messageId == messageId &&
          other.correlationId == correlationId &&
          other.duplicatesCollapsed == duplicatesCollapsed &&
          other.limited == limited &&
          _eq(other.items, items);

  @override
  int get hashCode => Object.hash(
    id,
    messageId,
    correlationId,
    duplicatesCollapsed,
    limited,
    Object.hashAll(items),
  );
}

bool _eq(List<PlayGuidedFollowUp> a, List<PlayGuidedFollowUp> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
