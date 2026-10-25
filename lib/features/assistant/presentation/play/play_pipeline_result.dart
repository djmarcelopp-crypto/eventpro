import '../../domain/play_ai_disclosure_consent/play_ai_disclosure_consent.dart';
import '../../domain/play_decision_brief/play_decision_brief.dart';
import '../../domain/play_evidence_explorer/play_evidence_explorer.dart';
import '../../domain/play_evidence_link_coverage/play_evidence_link_coverage.dart';
import '../../domain/play_follow_up_continuity/play_follow_up_continuity.dart';
import '../../domain/play_generated_image/play_generated_image.dart';
import '../../domain/play_grounded_context_pack/play_grounded_context_pack.dart';
import '../../domain/play_guided_follow_ups/play_guided_follow_ups.dart';
import '../../domain/play_model_context/play_model_context.dart';
import '../../domain/play_query_planner/play_query_planner.dart';
import '../../domain/play_response_builder/play_response_builder.dart';
import '../../domain/play_turn_integrity/play_turn_integrity.dart';
import '../../models/assistant_intent_type.dart';
import 'play_view_models.dart';

/// Result of one PLAY local turn.
///
/// Read turns never mutate the ERP. CAMADA 2 adds the Agenda mutation turns:
/// those set [altersErp] / [executes] **only** after the write port really
/// confirmed the record, and answer from the local pipeline without any model.
class PlayPipelineResult {
  const PlayPipelineResult({
    required this.replyText,
    required this.intentType,
    required this.toolId,
    required this.correlationId,
    this.confidenceLabel,
    this.limitation,
    this.operational,
    this.commercial,
    this.multimodal,
    this.proposal,
    this.lifecycle,
    this.daily,
    this.preparation,
    this.brain,
    this.orchestrator,
    this.contextMemory,
    this.operationalMemory,
    this.dateResolution,
    this.queryPlanner,
    this.queryPlannerExecution,
    this.synthesis,
    this.executiveTimeline,
    this.crossModuleInsights,
    this.playResponseBuilder,
    this.playResponseBuilderMetrics,
    this.evidenceExplorer,
    this.evidenceLinkCoverage,
    this.decisionBrief,
    this.guidedFollowUps,
    this.followUpContinuation,
    this.turnIntegrity,
    this.groundedContextPack,
    this.aiConsent,
    this.modelSelection,
    this.modelReplyUsed = false,
    this.recommendations = const [],
    this.insights = const [],
    this.altersErp = false,
    this.executes = false,
    this.agentCoreUsed = false,
    this.generatedImages = const [],
    this.diagnostics = const [],
  });

  final String replyText;
  final AssistantIntentType intentType;
  final String toolId;
  final String correlationId;
  final String? confidenceLabel;
  final String? limitation;
  final PlayOperationalStateViewModel? operational;
  final PlayCommercialSummaryViewModel? commercial;
  final PlayMultimodalSummaryViewModel? multimodal;
  final PlayProposalSummaryViewModel? proposal;
  final PlayLifecycleSummaryViewModel? lifecycle;
  final PlayDailyOperationsViewModel? daily;
  final PlayPreparationViewModel? preparation;
  final PlayEventBrainViewModel? brain;
  final PlayOrchestratorDebugViewModel? orchestrator;
  final PlayContextMemoryDebugViewModel? contextMemory;
  final PlayOperationalMemoryDebugViewModel? operationalMemory;
  final PlayDateResolutionDebugViewModel? dateResolution;
  final PlayQueryPlannerDebugViewModel? queryPlanner;
  final PlayQueryPlannerExecutionResult? queryPlannerExecution;
  final PlaySynthesisDebugViewModel? synthesis;
  final PlayExecutiveTimelineDebugViewModel? executiveTimeline;
  final PlayCrossModuleInsightsDebugViewModel? crossModuleInsights;
  final PlayResponseBuilderDebugViewModel? playResponseBuilder;
  final PlayResponseBuilderTurnMetrics? playResponseBuilderMetrics;
  final PlayEvidenceExplorerResult? evidenceExplorer;
  final PlayEvidenceLinkCoverageResult? evidenceLinkCoverage;
  final PlayDecisionBriefResult? decisionBrief;
  final PlayGuidedFollowUpsResult? guidedFollowUps;
  final PlayFollowUpContinuationResult? followUpContinuation;
  final PlayTurnIntegrityResult? turnIntegrity;
  final PlayGroundedContextPackResult? groundedContextPack;
  final PlayAiConsentResult? aiConsent;

  /// C5.4 — allowlisted context selection that fed the real LLM turn.
  final PlayModelContextSelection? modelSelection;

  /// C5.4 — the real LLM reply took over this turn (DeepSeek via secure
  /// backend). When false, C4 local synthesis or the legacy composer replied.
  final bool modelReplyUsed;
  final List<PlayRecommendationViewModel> recommendations;
  final List<PlayInsightViewModel> insights;
  final bool altersErp;
  final bool executes;

  /// FASE 2.1 — the turn was answered by the Agent Core (reasoning loop), not by
  /// the legacy pipeline. A read mission or a confirmed write sets this.
  final bool agentCoreUsed;

  /// IMG-1 — imagens realmente geradas neste turno, para exibição no chat.
  ///
  /// Chegam por um canal lateral (ver `PlayGeneratedImageInbox`): os bytes nunca
  /// entram no `AgentToolResult`, porque esse resultado é serializado para o
  /// contexto do reasoner. Vazio em turnos sem geração — inclusive quando a
  /// geração falhou, o que é reportado em [replyText] e não como imagem.
  final List<PlayGeneratedImage> generatedImages;

  /// FASE 4D — sanitized boundary facts from the Agent Core turn (`http:200`,
  /// `toolChannel:present`, `toolCalls:1`, …). Evidence against a silent
  /// chatbox: they say whether the model failed to call a tool or the backend
  /// failed to deliver the tool channel. Never a business value.
  final List<String> diagnostics;
}
