import 'play_response_blueprint.dart';
import 'play_response_composition_status.dart';

/// FEATURE-014 — typed facade result (never ambiguous null).
class PlayResponseCompositionResult {
  const PlayResponseCompositionResult({
    required this.status,
    this.blueprint,
    this.duplicateItemsCollapsed = 0,
    this.errorLabel,
  });

  final PlayResponseCompositionStatus status;
  final PlayResponseBlueprint? blueprint;
  final int duplicateItemsCollapsed;
  final String? errorLabel;

  /// Presentation consumes blueprint for `composed` and `insufficientContext`
  /// (limitations must reach the reply path, not debug-only).
  bool get shouldUseBlueprint =>
      status == PlayResponseCompositionStatus.composed ||
      status == PlayResponseCompositionStatus.insufficientContext;

  Map<String, Object?> toDeterministicMap() => {
    'status': status.labelPt,
    'hasBlueprint': blueprint != null,
    'blueprint': blueprint?.toDeterministicMap(),
    'duplicateItemsCollapsed': duplicateItemsCollapsed,
    'errorLabel': errorLabel,
    'createsAction': false,
    'createsSuggestion': false,
  };
}
