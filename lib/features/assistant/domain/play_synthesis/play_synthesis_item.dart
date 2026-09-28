/// C4 — single synthesized item (always derived from real query records).
class PlaySynthesisItem {
  const PlaySynthesisItem({
    required this.id,
    required this.module,
    required this.content,
    this.title,
    this.detail,
    this.sortRank = 0,
    this.conflict = false,
  });

  final String id;
  final String module;
  final String content;
  final String? title;
  final String? detail;

  /// Lower = higher priority in the rendered response.
  final int sortRank;

  /// Marks an item as part of a detected evidence conflict.
  final bool conflict;

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'module': module,
    'contentLength': content.length,
    'hasTitle': title != null,
    'hasDetail': detail != null,
    'sortRank': sortRank,
    'conflict': conflict,
  };
}
