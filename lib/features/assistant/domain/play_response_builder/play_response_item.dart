import 'play_response_evidence_ref.dart';
import 'play_response_stable_digest.dart';

/// FEATURE-014 — single composed item (derived from known facts only).
class PlayResponseItem {
  factory PlayResponseItem({
    required String id,
    required String originType,
    required String originId,
    required String content,
    required int sortRank,
    String? severityLabel,
    List<PlayResponseEvidenceRef> evidenceRefs = const [],
    bool limited = false,
    int relevanceRank = 1000,
    DateTime? recencyAt,
  }) {
    return PlayResponseItem._(
      id: id,
      originType: originType,
      originId: originId,
      content: content,
      sortRank: sortRank,
      severityLabel: severityLabel,
      evidenceRefs: List.unmodifiable(
        List<PlayResponseEvidenceRef>.of(evidenceRefs),
      ),
      limited: limited,
      relevanceRank: relevanceRank,
      recencyAt: recencyAt?.toUtc(),
    );
  }

  const PlayResponseItem._({
    required this.id,
    required this.originType,
    required this.originId,
    required this.content,
    required this.sortRank,
    this.severityLabel,
    this.evidenceRefs = const [],
    this.limited = false,
    this.relevanceRank = 1000,
    this.recencyAt,
  });

  final String id;
  final String originType;
  final String originId;
  final String content;
  final int sortRank;
  final String? severityLabel;
  final List<PlayResponseEvidenceRef> evidenceRefs;
  final bool limited;

  /// Lower = more relevant to intent/plan (deterministic token overlap).
  final int relevanceRank;

  /// Upstream event moment when known (UTC). Never wall-clock of composition.
  final DateTime? recencyAt;

  /// Canonical identity when [originId] is present; normalized text fallback
  /// only when there is no stable origin id (never collapses distinct IDs).
  ///
  /// PlayContext strings use empty [originId] + `originType` that includes the
  /// category (`playContext.summary`, `playContext.risk`, …) so the same text
  /// in different categories remains distinct by design.
  String get dedupeKey {
    final oid = originId.trim();
    if (oid.isNotEmpty) {
      return '$originType|id:$oid';
    }
    return '$originType|text:${normalizeResponseContent(content)}';
  }

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'originType': originType,
    'originId': originId,
    'contentLength': content.length,
    'sortRank': sortRank,
    'severityLabel': severityLabel,
    'evidenceCount': evidenceRefs.length,
    'limited': limited,
    'relevanceRank': relevanceRank,
    'recencyAt': recencyAt?.toUtc().toIso8601String(),
    'createsFact': false,
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PlayResponseItem &&
          other.id == id &&
          other.originType == originType &&
          other.originId == originId &&
          other.content == content &&
          other.sortRank == sortRank &&
          other.severityLabel == severityLabel &&
          other.limited == limited &&
          other.relevanceRank == relevanceRank &&
          other.recencyAt == recencyAt &&
          _listEq(other.evidenceRefs, evidenceRefs);

  @override
  int get hashCode => Object.hash(
    id,
    originType,
    originId,
    content,
    sortRank,
    severityLabel,
    limited,
    relevanceRank,
    recencyAt,
    Object.hashAll(evidenceRefs),
  );
}

/// Deterministic content key for text-only fallback dedupe / presentation merge.
String normalizeResponseContent(String raw) {
  return raw.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
}

/// Stable content-derived fragment for IDs (digest only — no raw text / PII).
String playResponseContentIdFragment(String content) =>
    playResponseStableDigest('content|${normalizeResponseContent(content)}');

bool _listEq(List<PlayResponseEvidenceRef> a, List<PlayResponseEvidenceRef> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
