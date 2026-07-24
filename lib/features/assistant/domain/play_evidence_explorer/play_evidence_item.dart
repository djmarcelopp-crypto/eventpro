import 'play_evidence_availability.dart';
import 'play_evidence_classification.dart';
import 'play_evidence_section_ref.dart';
import 'play_evidence_source_ref.dart';
import 'play_evidence_stable_digest.dart';

/// FEATURE-015 — one deduplicated evidence item (deeply immutable).
class PlayEvidenceItem {
  factory PlayEvidenceItem({
    required String id,
    required String originalEvidenceId,
    required PlayEvidenceSourceRef source,
    required List<PlayEvidenceSectionRef> sections,
    required PlayEvidenceClassification classification,
    required String description,
    required PlayEvidenceAvailability evidenceAvailability,
    required PlayEvidenceLink link,
  }) {
    final ordered = List<PlayEvidenceSectionRef>.of(sections)
      ..sort((a, b) {
        final byOrder = a.displayOrder.compareTo(b.displayOrder);
        if (byOrder != 0) return byOrder;
        return a.id.compareTo(b.id);
      });
    return PlayEvidenceItem._(
      id: id,
      originalEvidenceId: originalEvidenceId,
      source: source,
      sections: List.unmodifiable(ordered),
      classification: classification,
      description: description,
      evidenceAvailability: evidenceAvailability,
      link: link,
    );
  }

  const PlayEvidenceItem._({
    required this.id,
    required this.originalEvidenceId,
    required this.source,
    required this.sections,
    required this.classification,
    required this.description,
    required this.evidenceAvailability,
    required this.link,
  });

  final String id;
  final String originalEvidenceId;
  final PlayEvidenceSourceRef source;
  final List<PlayEvidenceSectionRef> sections;
  final PlayEvidenceClassification classification;
  final String description;
  final PlayEvidenceAvailability evidenceAvailability;
  final PlayEvidenceLink link;

  List<String> get sectionIds => [for (final s in sections) s.id];

  static String stableId({
    required String sourceType,
    required String sourceId,
    required String originalEvidenceId,
    required String description,
  }) {
    final oid = sourceId.trim();
    final eid = originalEvidenceId.trim();
    if (oid.isNotEmpty && eid.isNotEmpty) {
      return 'pev|${playEvidenceStableDigest('id|$sourceType|$oid|$eid')}';
    }
    return 'pev|${playEvidenceStableDigest('text|$sourceType|${normalizeEvidenceContent(description)}')}';
  }

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'originalEvidenceId': originalEvidenceId,
    'source': source.toDeterministicMap(),
    'sections': sections.map((s) => s.toDeterministicMap()).toList(),
    'classification': classification.name,
    'descriptionLength': description.length,
    'evidenceAvailability': evidenceAvailability.name,
    'link': link.toDeterministicMap(),
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PlayEvidenceItem &&
          other.id == id &&
          other.originalEvidenceId == originalEvidenceId &&
          other.source == source &&
          _eq(other.sections, sections) &&
          other.classification == classification &&
          other.description == description &&
          other.evidenceAvailability == evidenceAvailability &&
          other.link == link;

  @override
  int get hashCode => Object.hash(
    id,
    originalEvidenceId,
    source,
    Object.hashAll(sections),
    classification,
    description,
    evidenceAvailability,
    link,
  );
}

bool _eq(List<PlayEvidenceSectionRef> a, List<PlayEvidenceSectionRef> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
