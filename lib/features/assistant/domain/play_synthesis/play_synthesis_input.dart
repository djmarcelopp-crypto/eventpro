import 'play_synthesis_kind.dart';
import 'play_synthesis_alert.dart';
import 'play_synthesis_recommendation.dart';

/// C4 — pure input for the synthesis engine (no UI, no BuildContext).
class PlaySynthesisInput {
  const PlaySynthesisInput({
    required this.kind,
    this.summary,
    this.sections = const [],
    this.items = const [],
    this.alerts = const [],
    this.recommendations = const [],
    this.followUpQuestion,
  });

  final PlaySynthesisKind kind;

  /// Optional direct natural answer (paragraph).
  final String? summary;

  /// Optional titled groups.
  final List<PlaySynthesisSectionView> sections;

  /// Flat ordered items.
  final List<PlaySynthesisItemView> items;

  final List<PlaySynthesisAlert> alerts;
  final List<PlaySynthesisRecommendation> recommendations;

  /// Natural clarification question.
  final String? followUpQuestion;
}

/// C4 — light view of a titled group (title + ordered items).
class PlaySynthesisSectionView {
  const PlaySynthesisSectionView({
    required this.id,
    required this.title,
    required this.items,
  });

  final String id;
  final String title;
  final List<PlaySynthesisItemView> items;
}

/// C4 — light view of a single item.
class PlaySynthesisItemView {
  const PlaySynthesisItemView({
    required this.id,
    required this.content,
    this.title,
    this.detail,
    this.sortRank = 0,
    this.conflict = false,
  });

  final String id;
  final String content;
  final String? title;
  final String? detail;
  final int sortRank;
  final bool conflict;
}
