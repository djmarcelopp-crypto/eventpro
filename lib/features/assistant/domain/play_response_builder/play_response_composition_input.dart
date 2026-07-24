import '../cross_module_insights/cross_module_insights.dart';
import '../executive_timeline/executive_timeline.dart';
import '../play_orchestrator/play_context.dart';

/// FEATURE-014 — immutable snapshot of known PLAY facts for composition.
class PlayResponseCompositionInput {
  factory PlayResponseCompositionInput({
    required String intentTypeName,
    required String sourceText,
    PlayContext? playContext,
    ExecutiveTimeline? timeline,
    CrossModuleInsights? crossModuleInsights,
    List<String> planModuleIds = const [],
    String? correlationId,
  }) {
    return PlayResponseCompositionInput._(
      intentTypeName: intentTypeName,
      sourceText: sourceText,
      playContext: playContext,
      timeline: timeline,
      crossModuleInsights: crossModuleInsights,
      planModuleIds: List.unmodifiable(List<String>.of(planModuleIds)),
      correlationId: correlationId,
    );
  }

  const PlayResponseCompositionInput._({
    required this.intentTypeName,
    required this.sourceText,
    this.playContext,
    this.timeline,
    this.crossModuleInsights,
    this.planModuleIds = const [],
    this.correlationId,
  });

  final String intentTypeName;
  final String sourceText;
  final PlayContext? playContext;
  final ExecutiveTimeline? timeline;
  final CrossModuleInsights? crossModuleInsights;
  final List<String> planModuleIds;
  final String? correlationId;

  bool get timelinePlanned => planModuleIds.contains('executiveTimeline');

  bool get crossModuleInsightsPlanned =>
      planModuleIds.contains('crossModuleInsights');

  Map<String, Object?> toDeterministicMap() => {
    'intentTypeName': intentTypeName,
    'sourceTextLength': sourceText.length,
    'hasPlayContext': playContext != null,
    'hasTimeline': timeline != null && !(timeline!.empty),
    'hasInsights': crossModuleInsights != null && !(crossModuleInsights!.empty),
    'timelinePlanned': timelinePlanned,
    'crossModuleInsightsPlanned': crossModuleInsightsPlanned,
    'planModuleIds': planModuleIds,
    'correlationId': correlationId,
  };
}
