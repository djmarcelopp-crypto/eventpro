import '../../domain/play_agenda_actions/play_agenda_actions.dart';
import '../../domain/play_generated_image/play_generated_image.dart';
import '../../domain/play_model_context/play_model_context.dart';
import '../../domain/play_query_planner/play_query_planner.dart';
import '../../domain/play_response_builder/play_response_builder.dart';
import '../../models/assistant_intent_type.dart';
import 'play_pipeline_result.dart';
import 'play_turn_post_processor.dart';
import 'play_view_models.dart';

/// CP-P8 — the single place where a [PlayPipelineResult] is shaped.
///
/// Before this, three different methods of the pipeline built the result by
/// hand, and the **policy** they encoded was only visible by reading all three
/// side by side:
///
/// * a read turn never alters the ERP and reports the classifier's own
///   confidence;
/// * an Agenda mutation turn answers as `createEvent`, reports a fixed 0.9 and
///   may only claim success when the write port verified the record;
/// * an early local reply (a denial, a short answer) reports 0.0 and never
///   alters anything.
///
/// Keeping the three recipes here makes those rules adjacent and comparable
/// instead of scattered across the pipeline. The assembler is deliberately
/// dumb: it maps values into fields and applies the per-kind constants. It
/// never decides, never touches state and never calls the ERP — the pipeline
/// keeps the turn lifecycle (`_rememberTurn`, the operational memory
/// bookkeeping) because that is not assembly.
class PlayPipelineResultAssembler {
  const PlayPipelineResultAssembler();

  /// The result of a full read turn. Never alters the ERP: [PlayPipelineResult
  /// .altersErp] and [PlayPipelineResult.executes] stay false, so a read can
  /// never be mistaken for a mutation.
  PlayPipelineResult forTurn({
    required String replyText,
    required AssistantIntentType intentType,
    required String toolId,
    required String correlationId,
    required double confidenceScore,
    required PlayTurnPostProcessingResult postProcessing,
    String? limitation,
    PlayOperationalStateViewModel? operational,
    PlayCommercialSummaryViewModel? commercial,
    PlayMultimodalSummaryViewModel? multimodal,
    PlayProposalSummaryViewModel? proposal,
    PlayLifecycleSummaryViewModel? lifecycle,
    PlayDailyOperationsViewModel? daily,
    PlayPreparationViewModel? preparation,
    PlayEventBrainViewModel? brain,
    PlayOrchestratorDebugViewModel? orchestrator,
    PlayContextMemoryDebugViewModel? contextMemory,
    PlayOperationalMemoryDebugViewModel? operationalMemory,
    PlayDateResolutionDebugViewModel? dateResolution,
    PlayQueryPlannerDebugViewModel? queryPlanner,
    PlayQueryPlannerExecutionResult? queryPlannerExecution,
    PlaySynthesisDebugViewModel? synthesis,
    PlayExecutiveTimelineDebugViewModel? executiveTimeline,
    PlayCrossModuleInsightsDebugViewModel? crossModuleInsights,
    PlayResponseBuilderDebugViewModel? playResponseBuilder,
    PlayResponseBuilderTurnMetrics? playResponseBuilderMetrics,
    PlayModelContextSelection? modelSelection,
    bool modelReplyUsed = false,
    List<PlayRecommendationViewModel> recommendations = const [],
    List<PlayInsightViewModel> insights = const [],
  }) {
    return PlayPipelineResult(
      replyText: replyText,
      intentType: intentType,
      toolId: toolId,
      correlationId: correlationId,
      confidenceLabel: translateConfidence(confidenceScore),
      limitation: limitation,
      operational: operational,
      commercial: commercial,
      multimodal: multimodal,
      proposal: proposal,
      lifecycle: lifecycle,
      daily: daily,
      preparation: preparation,
      brain: brain,
      orchestrator: orchestrator,
      contextMemory: contextMemory,
      operationalMemory: operationalMemory,
      dateResolution: dateResolution,
      queryPlanner: queryPlanner,
      queryPlannerExecution: queryPlannerExecution,
      synthesis: synthesis,
      executiveTimeline: executiveTimeline,
      crossModuleInsights: crossModuleInsights,
      playResponseBuilder: playResponseBuilder,
      playResponseBuilderMetrics: playResponseBuilderMetrics,
      evidenceExplorer: postProcessing.evidenceExplorer,
      evidenceLinkCoverage: postProcessing.evidenceLinkCoverage,
      decisionBrief: postProcessing.decisionBrief,
      guidedFollowUps: postProcessing.guidedFollowUps,
      followUpContinuation: postProcessing.followUpContinuation,
      turnIntegrity: postProcessing.turnIntegrity,
      groundedContextPack: postProcessing.groundedContextPack,
      aiConsent: postProcessing.aiConsent,
      modelSelection: modelSelection,
      modelReplyUsed: modelReplyUsed,
      recommendations: recommendations,
      insights: insights,
      altersErp: false,
      executes: false,
    );
  }

  /// The result of an answered Agenda mutation turn.
  ///
  /// Answers as `createEvent` with a fixed 0.9 — but the flags are what matter:
  /// [altersErp] and [executes] may only be true when the caller really
  /// verified the write, so this never asserts success on its own.
  PlayPipelineResult forAgendaAction({
    required String replyText,
    required String correlationId,
    PlayOperationalMemoryDebugViewModel? operationalMemory,
    bool altersErp = false,
    bool executes = false,
  }) {
    return PlayPipelineResult(
      replyText: replyText,
      intentType: AssistantIntentType.createEvent,
      toolId: PlayAgendaActionId.createEvent.wireName,
      correlationId: correlationId,
      confidenceLabel: translateConfidence(0.9),
      operationalMemory: operationalMemory,
      altersErp: altersErp,
      executes: executes,
    );
  }

  /// FASE 2.1 — the result of a turn the Agent Core owned.
  ///
  /// A read mission owns the reply through the reasoning loop, so this reports
  /// the intent/tool the agent decided and marks [agentCoreUsed]. The ERP flags
  /// still obey the rule above: they are only true when a write really happened
  /// and was verified.
  PlayPipelineResult forAgentCoreTurn({
    required String replyText,
    required String correlationId,
    required AssistantIntentType intentType,
    required String toolId,
    PlayOperationalMemoryDebugViewModel? operationalMemory,
    bool altersErp = false,
    bool executes = false,
    List<PlayGeneratedImage> generatedImages = const [],
    List<String> diagnostics = const [],
  }) {
    return PlayPipelineResult(
      replyText: replyText,
      intentType: intentType,
      toolId: toolId,
      correlationId: correlationId,
      confidenceLabel: translateConfidence(0.9),
      operationalMemory: operationalMemory,
      altersErp: altersErp,
      executes: executes,
      agentCoreUsed: true,
      generatedImages: generatedImages,
      diagnostics: diagnostics,
    );
  }

  /// The result of a short turn answered locally: no planner, no model, no ERP
  /// calls, and never a mutation.
  PlayPipelineResult forEarlyReply({
    required String replyText,
    required AssistantIntentType intentType,
    required String toolId,
    required String correlationId,
    PlayOperationalMemoryDebugViewModel? operationalMemory,
  }) {
    return PlayPipelineResult(
      replyText: replyText,
      intentType: intentType,
      toolId: toolId,
      correlationId: correlationId,
      confidenceLabel: translateConfidence(0.0),
      operationalMemory: operationalMemory,
      altersErp: false,
      executes: false,
    );
  }
}
