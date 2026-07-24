import 'play_evidence_group.dart';
import 'play_evidence_item.dart';
import 'play_evidence_limitation.dart';

/// FEATURE-015 — immutable evidence bundle for one PLAY turn.
class PlayEvidenceBundle {
  factory PlayEvidenceBundle({
    required String id,
    required String messageId,
    required String? correlationId,
    required List<PlayEvidenceGroup> groups,
    required List<PlayEvidenceLimitation> limitations,
    required int duplicateEvidenceCollapsed,
    required int unavailableSourceCount,
    required int linkIntentCount,
  }) {
    return PlayEvidenceBundle._(
      id: id,
      messageId: messageId,
      correlationId: correlationId,
      groups: List.unmodifiable(List<PlayEvidenceGroup>.of(groups)),
      limitations: List.unmodifiable(
        List<PlayEvidenceLimitation>.of(limitations),
      ),
      duplicateEvidenceCollapsed: duplicateEvidenceCollapsed,
      unavailableSourceCount: unavailableSourceCount,
      linkIntentCount: linkIntentCount,
    );
  }

  const PlayEvidenceBundle._({
    required this.id,
    required this.messageId,
    required this.correlationId,
    required this.groups,
    required this.limitations,
    required this.duplicateEvidenceCollapsed,
    required this.unavailableSourceCount,
    required this.linkIntentCount,
  });

  final String id;
  final String messageId;
  final String? correlationId;
  final List<PlayEvidenceGroup> groups;
  final List<PlayEvidenceLimitation> limitations;
  final int duplicateEvidenceCollapsed;
  final int unavailableSourceCount;
  final int linkIntentCount;

  int get itemCount {
    final seen = <String>{};
    for (final g in groups) {
      for (final i in g.items) {
        seen.add(i.id);
      }
    }
    return seen.length;
  }

  bool get empty => itemCount == 0 && limitations.isEmpty;

  /// Unique items (an item may appear in multiple section groups).
  List<PlayEvidenceItem> get allItems {
    final seen = <String>{};
    final out = <PlayEvidenceItem>[];
    for (final g in groups) {
      for (final i in g.items) {
        if (seen.add(i.id)) out.add(i);
      }
    }
    return out;
  }

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'messageId': messageId,
    'hasCorrelationId': correlationId != null,
    'groupCount': groups.length,
    'itemCount': itemCount,
    'limitationCount': limitations.length,
    'duplicateEvidenceCollapsed': duplicateEvidenceCollapsed,
    'unavailableSourceCount': unavailableSourceCount,
    'linkIntentCount': linkIntentCount,
    'empty': empty,
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PlayEvidenceBundle &&
          other.id == id &&
          other.messageId == messageId &&
          other.correlationId == correlationId &&
          other.duplicateEvidenceCollapsed == duplicateEvidenceCollapsed &&
          other.unavailableSourceCount == unavailableSourceCount &&
          other.linkIntentCount == linkIntentCount &&
          _eqG(other.groups, groups) &&
          _eqL(other.limitations, limitations);

  @override
  int get hashCode => Object.hash(
    id,
    messageId,
    correlationId,
    duplicateEvidenceCollapsed,
    unavailableSourceCount,
    linkIntentCount,
    Object.hashAll(groups),
    Object.hashAll(limitations),
  );
}

bool _eqG(List<PlayEvidenceGroup> a, List<PlayEvidenceGroup> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

bool _eqL(List<PlayEvidenceLimitation> a, List<PlayEvidenceLimitation> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
