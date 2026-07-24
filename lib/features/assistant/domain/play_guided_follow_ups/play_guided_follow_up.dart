import 'play_guided_follow_up_catalog.dart';
import 'play_guided_follow_up_kind.dart';
import 'play_guided_follow_up_trigger.dart';
import 'play_guided_follow_ups_stable_digest.dart';

/// FEATURE-017 — one catalog follow-up (immutable).
///
/// Copy is always derived from [PlayGuidedFollowUpCatalog] — there is no public
/// `text` constructor parameter and no path to inject arbitrary copy.
class PlayGuidedFollowUp {
  factory PlayGuidedFollowUp({
    required String messageId,
    required PlayGuidedFollowUpKind kind,
    required List<PlayGuidedFollowUpTrigger> triggers,
    required int priorityRank,
  }) {
    if (triggers.isEmpty) {
      throw ArgumentError.value(
        triggers,
        'triggers',
        'PlayGuidedFollowUp requires at least one trigger',
      );
    }
    final ordered = List<PlayGuidedFollowUpTrigger>.of(triggers)
      ..sort((a, b) => a.sortKey.compareTo(b.sortKey));
    final triggersSerialized = ordered.map((t) => t.sortKey).join(';');
    final material = '$messageId|${kind.name}|$triggersSerialized';
    return PlayGuidedFollowUp._(
      id: 'pgf|${playGuidedFollowUpStableDigest(material)}',
      messageId: messageId,
      kind: kind,
      text: PlayGuidedFollowUpCatalog.textOf(kind),
      triggers: List.unmodifiable(ordered),
      priorityRank: priorityRank,
    );
  }

  const PlayGuidedFollowUp._({
    required this.id,
    required this.messageId,
    required this.kind,
    required this.text,
    required this.triggers,
    required this.priorityRank,
  });

  final String id;
  final String messageId;
  final PlayGuidedFollowUpKind kind;

  /// Catalog copy only — never free text.
  final String text;
  final List<PlayGuidedFollowUpTrigger> triggers;
  final int priorityRank;

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'messageId': messageId,
    'kind': kind.name,
    'textLength': text.length,
    'priorityRank': priorityRank,
    'triggerCount': triggers.length,
    'triggers': triggers.map((t) => t.toDeterministicMap()).toList(),
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PlayGuidedFollowUp &&
          other.id == id &&
          other.messageId == messageId &&
          other.kind == kind &&
          other.text == text &&
          other.priorityRank == priorityRank &&
          _eq(other.triggers, triggers);

  @override
  int get hashCode => Object.hash(
    id,
    messageId,
    kind,
    text,
    priorityRank,
    Object.hashAll(triggers),
  );
}

bool _eq(List<PlayGuidedFollowUpTrigger> a, List<PlayGuidedFollowUpTrigger> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
