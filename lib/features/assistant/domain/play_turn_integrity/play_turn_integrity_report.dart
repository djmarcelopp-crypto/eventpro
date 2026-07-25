import 'play_turn_integrity_issue.dart';
import 'play_turn_integrity_severity.dart';
import 'play_turn_integrity_stable_digest.dart';

/// FEATURE-020 — immutable integrity report for one PLAY turn.
class PlayTurnIntegrityReport {
  factory PlayTurnIntegrityReport({
    required String playMessageId,
    required String correlationId,
    required List<PlayTurnIntegrityIssue> issues,
  }) {
    if (playMessageId.trim().isEmpty) {
      throw ArgumentError.value(playMessageId, 'playMessageId', 'non-empty');
    }
    if (correlationId.trim().isEmpty) {
      throw ArgumentError.value(correlationId, 'correlationId', 'non-empty');
    }
    // Canonical dedupe by issue.dedupeKey before sort / id material.
    final byDedupe = <String, PlayTurnIntegrityIssue>{};
    for (final issue in issues) {
      byDedupe.putIfAbsent(issue.dedupeKey, () => issue);
    }
    final ordered = byDedupe.values.toList()..sort(_compare);
    final material =
        '$playMessageId|$correlationId|${ordered.map((i) => i.id).join(',')}';
    return PlayTurnIntegrityReport._(
      id: 'ptir|${playTurnIntegrityStableDigest(material)}',
      playMessageId: playMessageId,
      correlationId: correlationId,
      issues: List.unmodifiable(ordered),
    );
  }

  const PlayTurnIntegrityReport._({
    required this.id,
    required this.playMessageId,
    required this.correlationId,
    required this.issues,
  });

  final String id;
  final String playMessageId;
  final String correlationId;
  final List<PlayTurnIntegrityIssue> issues;

  int get issueCount => issues.length;
  int get errorCount =>
      issues.where((i) => i.severity == PlayTurnIntegritySeverity.error).length;
  int get warningCount => issues
      .where((i) => i.severity == PlayTurnIntegritySeverity.warning)
      .length;

  bool get empty => issues.isEmpty;

  static int _compare(PlayTurnIntegrityIssue a, PlayTurnIntegrityIssue b) {
    final bySev = a.severity.sortRank.compareTo(b.severity.sortRank);
    if (bySev != 0) return bySev;
    final byArt = a.artifactKind.sortRank.compareTo(b.artifactKind.sortRank);
    if (byArt != 0) return byArt;
    final byCode = a.code.index.compareTo(b.code.index);
    if (byCode != 0) return byCode;
    return a.id.compareTo(b.id);
  }

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'playMessageId': playMessageId,
    'hasCorrelationId': true,
    'issueCount': issueCount,
    'errorCount': errorCount,
    'warningCount': warningCount,
    'issues': issues.map((i) => i.toDeterministicMap()).toList(),
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PlayTurnIntegrityReport &&
          other.id == id &&
          other.playMessageId == playMessageId &&
          other.correlationId == correlationId &&
          _eq(other.issues, issues);

  @override
  int get hashCode =>
      Object.hash(id, playMessageId, correlationId, Object.hashAll(issues));
}

bool _eq(List<PlayTurnIntegrityIssue> a, List<PlayTurnIntegrityIssue> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
