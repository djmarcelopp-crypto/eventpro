/// C4 — recommendation clearly separated from facts.
///
/// [basis] holds the factual evidence the recommendation is grounded on, so
/// the rendered reply can distinguish "FATO" from "RECOMENDAÇÃO".
class PlaySynthesisRecommendation {
  const PlaySynthesisRecommendation({
    required this.id,
    required this.action,
    this.basis,
  });

  final String id;
  final String action;
  final String? basis;

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'actionLength': action.length,
    'hasBasis': basis != null,
  };
}
