import 'play_response_limitation.dart';
import 'play_response_section.dart';

/// FEATURE-014 — immutable executive response blueprint (no replyText).
class PlayResponseBlueprint {
  factory PlayResponseBlueprint({
    required String id,
    required List<PlayResponseSection> sections,
    List<PlayResponseLimitation> limitations = const [],
    bool empty = false,
  }) {
    return PlayResponseBlueprint._(
      id: id,
      sections: List.unmodifiable(List<PlayResponseSection>.of(sections)),
      limitations: List.unmodifiable(
        List<PlayResponseLimitation>.of(limitations),
      ),
      empty: empty,
    );
  }

  const PlayResponseBlueprint._({
    required this.id,
    required this.sections,
    this.limitations = const [],
    this.empty = false,
  });

  final String id;
  final List<PlayResponseSection> sections;
  final List<PlayResponseLimitation> limitations;
  final bool empty;

  int get itemCount => sections.fold(0, (n, s) => n + s.items.length);

  int get evidenceRefCount => sections.fold(
    0,
    (n, s) => n + s.items.fold(0, (m, i) => m + i.evidenceRefs.length),
  );

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'sectionKinds': sections.map((s) => s.kind.name).toList(),
    'sectionCount': sections.length,
    'itemCount': itemCount,
    'evidenceRefCount': evidenceRefCount,
    'limitationCodes': limitations.map((l) => l.code).toList(),
    'empty': empty,
    'createsFact': false,
    'createsAction': false,
    'createsSuggestion': false,
    'altersErp': false,
    'firesSafeAction': false,
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PlayResponseBlueprint &&
          other.id == id &&
          other.empty == empty &&
          _secEq(other.sections, sections) &&
          _limEq(other.limitations, limitations);

  @override
  int get hashCode => Object.hash(
    id,
    empty,
    Object.hashAll(sections),
    Object.hashAll(limitations),
  );
}

bool _secEq(List<PlayResponseSection> a, List<PlayResponseSection> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

bool _limEq(List<PlayResponseLimitation> a, List<PlayResponseLimitation> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
