import 'play_response_composition_result.dart';
import 'play_response_composition_status.dart';
import 'play_response_observation.dart';

/// FEATURE-014 — sanitized per-turn metrics (no blueprint/debug content).
class PlayResponseBuilderTurnMetrics {
  const PlayResponseBuilderTurnMetrics({
    required this.status,
    required this.sectionCount,
    required this.itemCount,
    required this.evidenceRefCount,
    required this.duplicateItemsCollapsed,
    required this.limitationCount,
    required this.empty,
    required this.responsesComposed,
    required this.sectionsComposed,
    required this.itemsComposed,
    required this.evidenceRefsLinked,
    required this.limitedResponses,
    required this.emptyBlueprints,
    required this.compositionFallbacks,
  });

  final PlayResponseCompositionStatus status;
  final int sectionCount;
  final int itemCount;
  final int evidenceRefCount;
  final int duplicateItemsCollapsed;
  final int limitationCount;
  final bool empty;
  final int responsesComposed;
  final int sectionsComposed;
  final int itemsComposed;
  final int evidenceRefsLinked;
  final int limitedResponses;
  final int emptyBlueprints;
  final int compositionFallbacks;

  bool get composed => status == PlayResponseCompositionStatus.composed;
  bool get capabilityDisabled =>
      status == PlayResponseCompositionStatus.capabilityDisabled;
  bool get insufficientContext =>
      status == PlayResponseCompositionStatus.insufficientContext;
  bool get internalFallback =>
      status == PlayResponseCompositionStatus.internalFallback;

  factory PlayResponseBuilderTurnMetrics.fromResult({
    required PlayResponseCompositionResult result,
    required PlayResponseObservation observation,
  }) {
    final bp = result.blueprint;
    return PlayResponseBuilderTurnMetrics(
      status: result.status,
      sectionCount: bp?.sections.length ?? 0,
      itemCount: bp?.itemCount ?? 0,
      evidenceRefCount: bp?.evidenceRefCount ?? 0,
      duplicateItemsCollapsed: result.duplicateItemsCollapsed,
      limitationCount: bp?.limitations.length ?? 0,
      empty: bp == null || bp.empty,
      responsesComposed: observation.responsesComposed,
      sectionsComposed: observation.sectionsComposed,
      itemsComposed: observation.itemsComposed,
      evidenceRefsLinked: observation.evidenceRefsLinked,
      limitedResponses: observation.limitedResponses,
      emptyBlueprints: observation.emptyBlueprints,
      compositionFallbacks: observation.compositionFallbacks,
    );
  }

  Map<String, Object?> toDeterministicMap() => {
    'status': status.labelPt,
    'sectionCount': sectionCount,
    'itemCount': itemCount,
    'evidenceRefCount': evidenceRefCount,
    'duplicateItemsCollapsed': duplicateItemsCollapsed,
    'limitationCount': limitationCount,
    'empty': empty,
    'exposesBlueprintContent': false,
  };
}
