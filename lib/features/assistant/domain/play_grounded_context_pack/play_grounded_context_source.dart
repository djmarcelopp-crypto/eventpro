import 'play_grounded_context_source_ref.dart';
import 'play_grounded_context_types.dart';

/// FEATURE-021 — pack-level or entry-linked structural source.
class PlayGroundedContextSource {
  const PlayGroundedContextSource({required this.ref});

  final PlayGroundedContextSourceRef ref;

  String get id => ref.id;
  PlayGroundedContextSourceKind get sourceKind => ref.sourceKind;
  bool get consulted => ref.consulted;

  Map<String, Object?> toDeterministicMap() => ref.toDeterministicMap();

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PlayGroundedContextSource && other.ref == ref;

  @override
  int get hashCode => ref.hashCode;
}
