import '../play_guided_follow_ups/play_guided_follow_up_catalog.dart';
import '../play_guided_follow_ups/play_guided_follow_up_kind.dart';
import '../play_guided_follow_ups/play_guided_follow_up_trigger.dart';
import 'play_follow_up_continuity_stable_digest.dart';

/// FEATURE-018 — ephemeral continuity anchor (immutable; catalog copy only).
class PlayFollowUpAnchor {
  factory PlayFollowUpAnchor({
    required String sourceMessageId,
    required String followUpId,
    required PlayGuidedFollowUpKind kind,
    required List<PlayGuidedFollowUpTrigger> triggers,
    String? sourceCorrelationId,
  }) {
    if (triggers.isEmpty) {
      throw ArgumentError.value(
        triggers,
        'triggers',
        'PlayFollowUpAnchor requires at least one trigger',
      );
    }
    if (sourceMessageId.isEmpty || followUpId.isEmpty) {
      throw ArgumentError('sourceMessageId and followUpId must be non-empty');
    }
    final ordered = List<PlayGuidedFollowUpTrigger>.of(triggers)
      ..sort((a, b) => a.sortKey.compareTo(b.sortKey));
    final triggersSerialized = ordered.map((t) => t.sortKey).join(';');
    final material =
        '$sourceMessageId|$followUpId|${kind.name}|$triggersSerialized';
    return PlayFollowUpAnchor._(
      id: 'pfa|${playFollowUpContinuityStableDigest(material)}',
      sourceMessageId: sourceMessageId,
      followUpId: followUpId,
      kind: kind,
      text: PlayGuidedFollowUpCatalog.textOf(kind),
      triggers: List.unmodifiable(ordered),
      sourceCorrelationId: sourceCorrelationId,
    );
  }

  /// Build from a validated FEATURE-017 follow-up item (preferred path).
  factory PlayFollowUpAnchor.fromGuidedFollowUp({
    required String followUpId,
    required String sourceMessageId,
    required PlayGuidedFollowUpKind kind,
    required List<PlayGuidedFollowUpTrigger> triggers,
    String? sourceCorrelationId,
  }) => PlayFollowUpAnchor(
    sourceMessageId: sourceMessageId,
    followUpId: followUpId,
    kind: kind,
    triggers: triggers,
    sourceCorrelationId: sourceCorrelationId,
  );

  const PlayFollowUpAnchor._({
    required this.id,
    required this.sourceMessageId,
    required this.followUpId,
    required this.kind,
    required this.text,
    required this.triggers,
    this.sourceCorrelationId,
  });

  final String id;
  final String sourceMessageId;
  final String followUpId;
  final PlayGuidedFollowUpKind kind;
  final String text;
  final List<PlayGuidedFollowUpTrigger> triggers;
  final String? sourceCorrelationId;

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'sourceMessageId': sourceMessageId,
    'followUpId': followUpId,
    'kind': kind.name,
    'textLength': text.length,
    'triggerCount': triggers.length,
    'triggers': triggers.map((t) => t.toDeterministicMap()).toList(),
    'hasSourceCorrelationId': sourceCorrelationId != null,
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PlayFollowUpAnchor &&
          other.id == id &&
          other.sourceMessageId == sourceMessageId &&
          other.followUpId == followUpId &&
          other.kind == kind &&
          other.text == text &&
          other.sourceCorrelationId == sourceCorrelationId &&
          _eq(other.triggers, triggers);

  @override
  int get hashCode => Object.hash(
    id,
    sourceMessageId,
    followUpId,
    kind,
    text,
    sourceCorrelationId,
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
