import 'play_synthesis_alert.dart';
import 'play_synthesis_follow_up.dart';
import 'play_synthesis_item.dart';
import 'play_synthesis_kind.dart';
import 'play_synthesis_recommendation.dart';
import 'play_synthesis_section.dart';

/// C4 — intermediate domain structure for a natural reply.
///
/// Supports paragraphs (summary), titled sections, items/bullets, alerts,
/// recommendations and follow-up questions. The UI only renders this —
/// no synthesis logic lives in widgets.
class PlaySynthesisResponse {
  const PlaySynthesisResponse({
    required this.kind,
    this.summary = '',
    this.sections = const [],
    this.items = const [],
    this.alerts = const [],
    this.recommendations = const [],
    this.followUp,
  });

  final PlaySynthesisKind kind;

  /// Direct natural answer — a paragraph, not a dump.
  final String summary;

  /// Optional titled groups (e.g. "Agenda", "Orçamentos").
  final List<PlaySynthesisSection> sections;

  /// Flat ordered items when sections are not needed.
  final List<PlaySynthesisItem> items;

  /// Pending/risk/conflict alerts derived from facts.
  final List<PlaySynthesisAlert> alerts;

  /// Evidence-grounded recommendations (clearly separated from facts).
  final List<PlaySynthesisRecommendation> recommendations;

  /// Natural clarification question (clarification/conflict replies).
  final PlaySynthesisFollowUp? followUp;

  bool get hasSubstance =>
      summary.trim().isNotEmpty ||
      sections.any((s) => s.items.isNotEmpty) ||
      items.isNotEmpty ||
      alerts.isNotEmpty ||
      recommendations.isNotEmpty;

  Map<String, Object?> toDeterministicMap() => {
    'kind': kind.name,
    'summaryLength': summary.length,
    'sectionCount': sections.length,
    'itemCount': sections.fold<int>(items.length, (n, s) => n + s.items.length),
    'alertCount': alerts.length,
    'recommendationCount': recommendations.length,
    'hasFollowUp': followUp != null,
    'followUp': followUp?.toDeterministicMap(),
    'hasSubstance': hasSubstance,
    'createsFact': false,
    'createsAction': false,
    'altersErp': false,
  };
}
