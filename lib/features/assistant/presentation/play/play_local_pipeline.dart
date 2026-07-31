import '../../domain/commercial/commercial.dart';
import '../../domain/context_memory/context_memory.dart';
import '../../domain/cross_module_insights/cross_module_insights.dart';
import '../../domain/play_response_builder/play_response_builder.dart';
import '../../domain/play_evidence_explorer/play_evidence_explorer.dart';
import '../../domain/play_evidence_link_coverage/play_evidence_link_coverage.dart';
import '../../domain/play_turn_integrity/play_turn_integrity.dart';
import '../../domain/play_grounded_context_pack/play_grounded_context_pack.dart';
import '../../domain/play_ai_disclosure_consent/play_ai_disclosure_consent.dart';
import '../../domain/play_decision_brief/play_decision_brief.dart';
import '../../domain/play_guided_follow_ups/play_guided_follow_ups.dart';
import '../../domain/play_follow_up_continuity/play_follow_up_continuity.dart';
import '../../domain/intelligence/intelligence.dart';
import '../../domain/multimodal/multimodal.dart';
import '../../domain/daily_operations/daily_operations.dart';
import '../../domain/event_brain/event_brain.dart';
import '../../domain/event_preparation/event_preparation.dart';
import '../../domain/executive_timeline/executive_timeline.dart';
import '../../domain/play_orchestrator/play_orchestrator.dart';
import '../../domain/lifecycle/lifecycle.dart';
import '../../domain/play_quote_summary/play_quote_summary.dart';
import '../../domain/proposal/proposal.dart';
import '../../domain/tools/assistant_tool.dart';
import '../../domain/tools/assistant_tool_request.dart';
import '../../models/assistant_confidence.dart';
import '../../models/assistant_input_origin.dart';
import '../../models/assistant_intent.dart';
import '../../models/assistant_intent_type.dart';
import '../../models/assistant_parse_result.dart';
import '../../models/assistant_request.dart';
import '../../services/assistant_capabilities.dart';
import '../../services/local_assistant_intent_classifier.dart';
import '../../services/local_assistant_response_builder.dart';
import '../../services/local_mock_tool_executor.dart';
import '../../../../core/formatting/brazilian_date_format.dart';
import 'play_view_models.dart';

/// Result of one PLAY local turn (read-only; never mutates ERP).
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
    this.recommendations = const [],
    this.insights = const [],
    this.altersErp = false,
    this.executes = false,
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
  final List<PlayRecommendationViewModel> recommendations;
  final List<PlayInsightViewModel> insights;
  final bool altersErp;
  final bool executes;
}

/// FEATURE-003 — local conversation pipeline:
/// Classifier → Tool mock → Engine/Facade → Response text.
///
/// Never bypasses classifier/tool framework. Never writes ERP.
class PlayLocalPipeline {
  PlayLocalPipeline({
    required AssistantCapabilities capabilities,
    this._quoteSummaryPort,
    LocalAssistantIntentClassifier? classifier,
    LocalMockToolExecutor? toolExecutor,
    LocalCommercialFacade? commercialFacade,
    LocalIntelligenceFacade? intelligenceFacade,
    LocalMultimodalFacade? multimodalFacade,
    LocalProposalFacade? proposalFacade,
    LocalLifecycleFacade? lifecycleFacade,
    LocalDailyOperationsFacade? dailyFacade,
    LocalPreparationFacade? preparationFacade,
    LocalEventBrainFacade? brainFacade,
    LocalPlaySessionOrchestrator? sessionOrchestrator,
    LocalContextMemoryFacade? contextMemoryFacade,
    LocalExecutiveTimelineFacade? executiveTimelineFacade,
    LocalCrossModuleInsightsFacade? crossModuleInsightsFacade,
    LocalPlayResponseBuilderFacade? playResponseBuilderFacade,
    LocalPlayEvidenceExplorerFacade? playEvidenceExplorerFacade,
    LocalPlayEvidenceLinkCoverageFacade? playEvidenceLinkCoverageFacade,
    LocalPlayDecisionBriefFacade? playDecisionBriefFacade,
    LocalPlayGuidedFollowUpsFacade? playGuidedFollowUpsFacade,
    LocalPlayFollowUpContinuityFacade? playFollowUpContinuityFacade,
    LocalPlayTurnIntegrityFacade? playTurnIntegrityFacade,
    LocalPlayGroundedContextPackFacade? playGroundedContextPackFacade,
    LocalPlayAiConsentFacade? playAiConsentFacade,
    this._aiConsentDestination,
    DateTime Function()? clock,
  }) : _capabilities = capabilities,
       _classifier = classifier ?? LocalAssistantIntentClassifier(),
       _tools = toolExecutor ?? LocalMockToolExecutor(clock: clock),
       _clock = clock ?? DateTime.now,
       _commercial =
           commercialFacade ??
           LocalCommercialFacade(
             clock: clock,
             canCommercialCopilot: capabilities.canCommercialCopilot,
           ),
       _intelligence =
           intelligenceFacade ??
           LocalIntelligenceFacade(
             clock: clock,
             canOperationalIntelligence:
                 capabilities.canOperationalIntelligence,
           ),
       _multimodal =
           multimodalFacade ??
           LocalMultimodalFacade(
             clock: clock,
             canMultimodalIntelligence: capabilities.canMultimodalIntelligence,
           ),
       _proposal =
           proposalFacade ??
           LocalProposalFacade(
             clock: clock,
             canProposalCopilot: capabilities.canProposalCopilot,
           ),
       _lifecycle =
           lifecycleFacade ??
           LocalLifecycleFacade(
             clock: clock,
             canEventLifecycle: capabilities.canEventLifecycle,
           ),
       _daily =
           dailyFacade ??
           LocalDailyOperationsFacade(
             clock: clock,
             canDailyOperations: capabilities.canDailyOperations,
           ),
       _preparation =
           preparationFacade ??
           LocalPreparationFacade(
             clock: clock,
             canEventPreparation: capabilities.canEventPreparation,
           ),
       _brain =
           brainFacade ??
           LocalEventBrainFacade(
             clock: clock,
             canEventBrain: capabilities.canEventBrain,
           ),
       _sessionOrchestratorOverride = sessionOrchestrator,
       _contextMemory =
           contextMemoryFacade ??
           LocalContextMemoryFacade(
             clock: clock,
             canContextMemory: capabilities.canContextMemory,
           ),
       _executiveTimeline =
           executiveTimelineFacade ??
           LocalExecutiveTimelineFacade(
             clock: clock,
             canExecutiveTimeline: capabilities.canExecutiveTimeline,
           ),
       _crossModuleInsights =
           crossModuleInsightsFacade ??
           LocalCrossModuleInsightsFacade(
             clock: clock,
             canCrossModuleInsights: capabilities.canCrossModuleInsights,
           ),
       _playResponseBuilder =
           playResponseBuilderFacade ??
           LocalPlayResponseBuilderFacade(
             clock: clock,
             canPlayResponseBuilder: capabilities.canPlayResponseBuilder,
           ),
       _playEvidenceExplorer =
           playEvidenceExplorerFacade ??
           LocalPlayEvidenceExplorerFacade(
             clock: clock,
             canPlayEvidenceExplorer: capabilities.canPlayEvidenceExplorer,
           ),
       _playEvidenceLinkCoverage =
           playEvidenceLinkCoverageFacade ??
           LocalPlayEvidenceLinkCoverageFacade(
             clock: clock,
             canPlayEvidenceLinkCoverage:
                 capabilities.canPlayEvidenceLinkCoverage,
           ),
       _playDecisionBrief =
           playDecisionBriefFacade ??
           LocalPlayDecisionBriefFacade(
             clock: clock,
             canPlayDecisionBrief: capabilities.canPlayDecisionBrief,
           ),
       _playGuidedFollowUps =
           playGuidedFollowUpsFacade ??
           LocalPlayGuidedFollowUpsFacade(
             clock: clock,
             canPlayGuidedFollowUps: capabilities.canPlayGuidedFollowUps,
           ),
       _playFollowUpContinuity =
           playFollowUpContinuityFacade ??
           LocalPlayFollowUpContinuityFacade(
             clock: clock,
             canPlayFollowUpContinuity: capabilities.canPlayFollowUpContinuity,
           ),
       _playTurnIntegrity =
           playTurnIntegrityFacade ??
           LocalPlayTurnIntegrityFacade(
             clock: clock,
             canPlayTurnIntegrity: capabilities.canPlayTurnIntegrity,
           ),
       _playGroundedContextPack =
           playGroundedContextPackFacade ??
           LocalPlayGroundedContextPackFacade(
             clock: clock,
             canPlayGroundedContextPack:
                 capabilities.canPlayGroundedContextPack,
           ),
       _playAiConsent =
           playAiConsentFacade ??
           LocalPlayAiConsentFacade(
             clock: clock,
             canPlayAiConsent: capabilities.canPlayAiConsent,
           );

  final AssistantCapabilities _capabilities;
  final PlayQuoteSummaryPort? _quoteSummaryPort;
  final LocalAssistantIntentClassifier _classifier;
  final LocalMockToolExecutor _tools;
  final LocalCommercialFacade _commercial;
  final LocalIntelligenceFacade _intelligence;
  final LocalMultimodalFacade _multimodal;
  final LocalProposalFacade _proposal;
  final LocalLifecycleFacade _lifecycle;
  final LocalDailyOperationsFacade _daily;
  final LocalPreparationFacade _preparation;
  final LocalEventBrainFacade _brain;
  final LocalPlaySessionOrchestrator? _sessionOrchestratorOverride;
  final LocalContextMemoryFacade _contextMemory;
  final LocalExecutiveTimelineFacade _executiveTimeline;
  final LocalCrossModuleInsightsFacade _crossModuleInsights;
  final LocalPlayResponseBuilderFacade _playResponseBuilder;
  final LocalPlayEvidenceExplorerFacade _playEvidenceExplorer;
  final LocalPlayEvidenceLinkCoverageFacade _playEvidenceLinkCoverage;
  final LocalPlayDecisionBriefFacade _playDecisionBrief;
  final LocalPlayGuidedFollowUpsFacade _playGuidedFollowUps;
  final LocalPlayFollowUpContinuityFacade _playFollowUpContinuity;
  final LocalPlayTurnIntegrityFacade _playTurnIntegrity;
  final LocalPlayGroundedContextPackFacade _playGroundedContextPack;
  final LocalPlayAiConsentFacade _playAiConsent;
  final PlayAiConsentDestination? _aiConsentDestination;
  final DateTime Function() _clock;
  int _seq = 0;

  LocalContextMemoryFacade get contextMemory => _contextMemory;
  LocalExecutiveTimelineFacade get executiveTimeline => _executiveTimeline;
  AssistantCapabilities get capabilities => _capabilities;

  void clearContextMemory() {
    _contextMemory.clearSession(tool: 'play.clear');
  }

  Future<PlayPipelineResult> process(
    String rawText, {
    String? playMessageId,
    String? userMessageId,
    PlayFollowUpAnchor? followUpAnchor,
    PlayFollowUpOriginState? originState,
  }) async {
    final now = _clock().toUtc();
    _seq++;
    final correlationId = 'play-$_seq-${now.millisecondsSinceEpoch}';
    final evidenceMessageId = playMessageId ?? 'p-auto-$_seq';
    final request = AssistantRequest(
      id: correlationId,
      rawText: rawText,
      locale: 'pt_BR',
      timezone: 'America/Campo_Grande',
      timestamp: now,
      origin: AssistantInputOrigin.typedText,
    );
    final parse = AssistantParseResult(
      entities: const [],
      normalizedText: rawText,
    );
    final intents = _classifier.classify(request: request, parseResult: parse);
    final primary = intents.isNotEmpty
        ? intents.first
        : const AssistantIntent(
            type: AssistantIntentType.unknown,
            confidence: AssistantConfidence.none,
          );

    final isReadQuote = primary.type == AssistantIntentType.readQuote;

    late final String toolId;
    late final List<AssistantToolReference> toolReferences;
    String? quoteSummaryBody;
    PlayContext? readQuotePlayContext;

    if (isReadQuote) {
      toolId = '';
      toolReferences = const [];
      final publicNumber = resolveQuotePublicNumber(rawText);
      final port = _quoteSummaryPort;
      late final PlayQuoteSummaryLookupResult lookup;
      try {
        if (publicNumber == null) {
          // Invalid/ambiguous ORC — never call ERP lookup.
          lookup = const PlayQuoteSummaryInvalidNumber();
        } else if (port == null) {
          lookup = const PlayQuoteSummaryInternalFallback();
        } else {
          lookup = await port.lookupByPublicNumber(
            publicNumber: publicNumber,
            capabilities: _capabilities,
          );
        }
      } catch (_) {
        lookup = const PlayQuoteSummaryInternalFallback();
      }
      quoteSummaryBody = _formatQuoteSummaryReply(lookup);
      if (lookup is PlayQuoteSummaryFound) {
        readQuotePlayContext = _playContextForFoundQuote(lookup.projection);
      }
    } else {
      toolId = _toolFor(primary.type, rawText);
      final toolRes = await _tools.execute(
        AssistantToolRequest(
          toolId: AssistantToolId(toolId),
          context: AssistantToolExecutionContext(
            correlationId: correlationId,
            intentLabel: primary.type.name,
          ),
        ),
      );
      toolReferences = toolRes.result.references;
    }

    final folded = rawText.toLowerCase();
    final wantsCommercial = !isReadQuote &&
        (toolId.contains('commercial') ||
            folded.contains('comercial') ||
            folded.contains('oportunidade') ||
            folded.contains('risco comercial'));
    final wantsOperational = !isReadQuote &&
        (toolId.contains('operational') ||
            toolId.contains('Intelligence') ||
            folded.contains('operacional') ||
            folded.contains('situação do evento') ||
            folded.contains('situacao do evento') ||
            folded.contains('pendência') ||
            folded.contains('pendencia'));
    final wantsMultimodal = !isReadQuote &&
        (toolId.contains('multimodal') ||
            folded.contains('foto') ||
            folded.contains('áudio') ||
            folded.contains('audio') ||
            folded.contains('transcri') ||
            folded.contains('descrição de foto') ||
            folded.contains('descricao de foto'));
    final wantsProposal = !isReadQuote &&
        (folded.contains('proposta') ||
            folded.contains('posso enviar') ||
            folded.contains('falta alguma informação') ||
            folded.contains('falta alguma informacao') ||
            folded.contains('quais riscos') ||
            folded.contains('pronto para proposta') ||
            folded.contains('checklist da proposta') ||
            folded.contains('readiness'));
    final wantsLifecycle = !isReadQuote &&
        (folded.contains('como está meu evento') ||
            folded.contains('como esta meu evento') ||
            folded.contains('estamos atrasados') ||
            folded.contains('próximo passo') ||
            folded.contains('proximo passo') ||
            folded.contains('existe algum bloqueio') ||
            folded.contains('ciclo de vida') ||
            folded.contains('lifecycle') ||
            folded.contains('fase do evento') ||
            folded.contains('saúde do evento') ||
            folded.contains('saude do evento'));
    final wantsDaily = !isReadQuote &&
        (folded.contains('como está meu dia') ||
            folded.contains('como esta meu dia') ||
            folded.contains('o que precisa da minha atenção') ||
            folded.contains('precisa da minha atencao') ||
            folded.contains('qual evento é prioridade') ||
            folded.contains('qual evento e prioridade') ||
            folded.contains('resumo do dia') ||
            folded.contains('operações do dia') ||
            folded.contains('operacoes do dia') ||
            folded.contains('meu dia'));
    final wantsPreparation = !isReadQuote &&
        (folded.contains('meu evento está pronto') ||
            folded.contains('meu evento esta pronto') ||
            folded.contains('falta alguma coisa') ||
            folded.contains('posso iniciar a montagem') ||
            folded.contains('iniciar a montagem') ||
            folded.contains('existe algum bloqueio') ||
            folded.contains('ready check') ||
            folded.contains('prontidão do evento') ||
            folded.contains('prontidao do evento') ||
            folded.contains('está preparado') ||
            folded.contains('esta preparado'));
    final wantsBrain = !isReadQuote &&
        (folded.contains('qual é a situação geral') ||
            folded.contains('qual e a situacao geral') ||
            folded.contains('situação geral') ||
            folded.contains('situacao geral') ||
            folded.contains('o que mais preocupa hoje') ||
            folded.contains('existe alguma inconsistência') ||
            folded.contains('existe alguma inconsistencia') ||
            folded.contains('qual decisão devo tomar agora') ||
            folded.contains('qual decisao devo tomar agora') ||
            folded.contains('event brain') ||
            folded.contains('decision center'));

    PlayOperationalStateViewModel? operational;
    PlayCommercialSummaryViewModel? commercial;
    PlayMultimodalSummaryViewModel? multimodal;
    PlayProposalSummaryViewModel? proposal;
    PlayLifecycleSummaryViewModel? lifecycle;
    PlayDailyOperationsViewModel? daily;
    PlayPreparationViewModel? preparation;
    PlayEventBrainViewModel? brain;
    PlayOrchestratorDebugViewModel? orchestrator;
    PlayContextMemoryDebugViewModel? contextMemoryVm;
    PlayExecutiveTimelineDebugViewModel? executiveTimelineVm;
    PlayCrossModuleInsightsDebugViewModel? crossModuleInsightsVm;
    PlayResponseBuilderDebugViewModel? playResponseBuilderVm;
    PlayContext? playContextForResponse = readQuotePlayContext;
    ExecutiveTimeline? timelineForResponse;
    CrossModuleInsights? insightsForResponse;
    var planModuleIdsForResponse = <String>[];
    var recommendations = <PlayRecommendationViewModel>[];
    var insights = <PlayInsightViewModel>[];
    String? limitation;

    Map<String, Object?> fields = _extractFields(rawText);
    var effectiveText = rawText;
    ContextMemoryHandoff? memoryHandoff;

    if (_capabilities.canContextMemory) {
      try {
        memoryHandoff = _contextMemory.processTurn(
          sourceText: rawText,
          proposedFields: fields,
          intentTypeName: primary.type.name,
          tool: toolId,
        );
        if (memoryHandoff != null) {
          effectiveText = memoryHandoff.enrichedSourceText;
          fields = memoryHandoff.enrichedFields;
          contextMemoryVm = PlayContextMemoryDebugViewModel.fromHandoff(
            memoryHandoff,
            enabled: true,
          );
        }
      } catch (_) {
        contextMemoryVm = PlayContextMemoryDebugViewModel(
          enabled: true,
          empty: true,
        );
      }
    }

    var orchestrated = false;
    if (!isReadQuote && _capabilities.canPlayOrchestrator) {
      try {
        final orch =
            _sessionOrchestratorOverride ??
            LocalPlaySessionOrchestrator(
              clock: _clock,
              canPlayOrchestrator: true,
              lifecycleFacade: _lifecycle,
              dailyFacade: _daily,
              preparationFacade: _preparation,
              brainFacade: _brain,
              proposalFacade: _proposal,
              commercialFacade: _commercial,
              intelligenceFacade: _intelligence,
              multimodalFacade: _multimodal,
              executiveTimelineFacade: _executiveTimeline,
              crossModuleInsightsFacade: _crossModuleInsights,
            );
        final handoff = orch.runSession(
          intent: PlayIntent(
            id: 'intent-$correlationId',
            sourceText: effectiveText,
            intentTypeName: primary.type.name,
            confidenceScore: primary.confidence.score,
          ),
          proposedFields: fields,
          tool: toolId,
          correlationId: correlationId,
        );
        if (handoff != null) {
          orchestrated = true;
          orchestrator = PlayOrchestratorDebugViewModel.fromHandoff(
            handoff,
            enabled: true,
          );
          _contextMemory.recordModules(handoff.plan.moduleIds);
          if (memoryHandoff != null) {
            contextMemoryVm = PlayContextMemoryDebugViewModel.fromHandoff(
              ContextMemoryHandoff(
                conversation: _contextMemory.conversation,
                resolution: memoryHandoff.resolution,
                enrichedSourceText: memoryHandoff.enrichedSourceText,
                enrichedFields: memoryHandoff.enrichedFields,
                contextCreated: memoryHandoff.contextCreated,
                contextResolved: memoryHandoff.contextResolved,
                contextExpired: memoryHandoff.contextExpired,
                contextCleared: memoryHandoff.contextCleared,
                observation: memoryHandoff.observation,
              ),
              enabled: true,
            );
          }
          if (handoff.lifecycleSnapshot != null) {
            lifecycle = PlayLifecycleSummaryViewModel.fromSnapshot(
              handoff.lifecycleSnapshot,
              enabled: _capabilities.canEventLifecycle,
            );
          }
          if (handoff.dailySnapshot != null) {
            daily = PlayDailyOperationsViewModel.fromSnapshot(
              handoff.dailySnapshot,
              enabled: _capabilities.canDailyOperations,
            );
          }
          if (handoff.preparationSnapshot != null) {
            preparation = PlayPreparationViewModel.fromSnapshot(
              handoff.preparationSnapshot,
              enabled: _capabilities.canEventPreparation,
            );
          }
          if (handoff.brainSnapshot != null) {
            brain = PlayEventBrainViewModel.fromSnapshot(
              handoff.brainSnapshot,
              enabled: _capabilities.canEventBrain,
            );
          }
          if (handoff.proposalSnapshot != null) {
            proposal = PlayProposalSummaryViewModel.fromSnapshot(
              handoff.proposalSnapshot,
              enabled: _capabilities.canProposalCopilot,
            );
          }
          if (handoff.commercialSnapshot != null) {
            commercial = PlayCommercialSummaryViewModel.fromSnapshot(
              handoff.commercialSnapshot,
              enabled: _capabilities.canCommercialCopilot,
            );
          }
          if (handoff.intelligenceHandoff != null) {
            operational = PlayOperationalStateViewModel.fromDomain(
              handoff.intelligenceHandoff!.intelligence,
              enabled: _capabilities.canOperationalIntelligence,
            );
          }
          if (handoff.multimodalSnapshot != null) {
            multimodal = PlayMultimodalSummaryViewModel.fromSnapshot(
              handoff.multimodalSnapshot,
              enabled: _capabilities.canMultimodalIntelligence,
            );
          }
          playContextForResponse = handoff.context;
          planModuleIdsForResponse = handoff.plan.moduleIds;
          if (handoff.executiveTimelineHandoff != null) {
            executiveTimelineVm =
                PlayExecutiveTimelineDebugViewModel.fromHandoff(
                  handoff.executiveTimelineHandoff,
                  enabled: true,
                );
            timelineForResponse = handoff.executiveTimelineHandoff!.timeline;
          }
          if (handoff.crossModuleInsightsHandoff != null) {
            crossModuleInsightsVm =
                PlayCrossModuleInsightsDebugViewModel.fromHandoff(
                  handoff.crossModuleInsightsHandoff,
                  enabled: true,
                );
            insightsForResponse = handoff.crossModuleInsightsHandoff!.insights;
          }
        }
      } catch (_) {
        orchestrated = false;
      }
    }

    final wantsTimeline =
        folded.contains('linha do tempo') ||
        folded.contains('timeline') ||
        folded.contains('cronologia') ||
        folded.contains('sequência do evento') ||
        folded.contains('sequencia do evento') ||
        folded.contains('sequência operacional') ||
        folded.contains('sequencia operacional') ||
        folded.contains('visão cronológica') ||
        folded.contains('visao cronologica');

    if (!orchestrated && wantsTimeline && _capabilities.canExecutiveTimeline) {
      try {
        final life = _lifecycle.analyze(
          sourceText: effectiveText,
          proposedFields: fields,
          sessionId: correlationId,
          tool: toolId,
          enrichFromUpstream: true,
        );
        final prep = _preparation.analyze(
          sourceText: effectiveText,
          proposedFields: fields,
          sessionId: correlationId,
          tool: toolId,
          enrichFromUpstream: false,
        );
        final day = _daily.analyze(
          sourceText: effectiveText,
          proposedFields: fields,
          sessionId: correlationId,
          tool: toolId,
          enrichFromUpstream: false,
        );
        final br = _brain.analyze(
          sourceText: effectiveText,
          proposedFields: fields,
          sessionId: correlationId,
          tool: toolId,
          enrichFromUpstream: false,
        );
        lifecycle ??= PlayLifecycleSummaryViewModel.fromSnapshot(
          life.snapshot,
          enabled: _capabilities.canEventLifecycle,
        );
        preparation ??= PlayPreparationViewModel.fromSnapshot(
          prep.snapshot,
          enabled: _capabilities.canEventPreparation,
        );
        daily ??= PlayDailyOperationsViewModel.fromSnapshot(
          day.snapshot,
          enabled: _capabilities.canDailyOperations,
        );
        brain ??= PlayEventBrainViewModel.fromSnapshot(
          br.snapshot,
          enabled: _capabilities.canEventBrain,
        );
        final tl = _executiveTimeline.build(
          lifecycle: life.snapshot,
          preparation: prep.snapshot,
          daily: day.snapshot,
          brain: br.snapshot,
          proposedFields: fields,
          tool: toolId,
        );
        executiveTimelineVm = PlayExecutiveTimelineDebugViewModel.fromHandoff(
          tl,
          enabled: true,
        );
        timelineForResponse = tl?.timeline;
      } catch (_) {
        executiveTimelineVm = const PlayExecutiveTimelineDebugViewModel(
          enabled: true,
          empty: true,
        );
      }
    }

    final wantsCrossInsights =
        folded.contains('insights entre módulos') ||
        folded.contains('insights entre modulos') ||
        folded.contains('correlação') ||
        folded.contains('correlacao') ||
        folded.contains('inconsistência entre módulos') ||
        folded.contains('inconsistencia entre modulos') ||
        folded.contains('relações do evento') ||
        folded.contains('relacoes do evento') ||
        folded.contains('cross module') ||
        folded.contains('cross-module');

    if (!orchestrated &&
        wantsCrossInsights &&
        _capabilities.canCrossModuleInsights) {
      try {
        final life = _lifecycle.analyze(
          sourceText: effectiveText,
          proposedFields: fields,
          sessionId: correlationId,
          tool: toolId,
          enrichFromUpstream: true,
        );
        final prep = _preparation.analyze(
          sourceText: effectiveText,
          proposedFields: fields,
          sessionId: correlationId,
          tool: toolId,
          enrichFromUpstream: false,
        );
        final day = _daily.analyze(
          sourceText: effectiveText,
          proposedFields: fields,
          sessionId: correlationId,
          tool: toolId,
          enrichFromUpstream: false,
        );
        final br = _brain.analyze(
          sourceText: effectiveText,
          proposedFields: fields,
          sessionId: correlationId,
          tool: toolId,
          enrichFromUpstream: false,
        );
        final prop = _proposal.analyze(
          sourceText: effectiveText,
          proposedFields: fields,
          sessionId: correlationId,
          tool: toolId,
          enrichFromUpstream: false,
        );
        final com = _commercial.runPipeline(
          sourceText: _safeSource(rawText),
          proposedFields: fields,
          sessionId: correlationId,
          tool: toolId,
        );
        final tl = _executiveTimeline.build(
          lifecycle: life.snapshot,
          preparation: prep.snapshot,
          daily: day.snapshot,
          brain: br.snapshot,
          proposedFields: fields,
          tool: toolId,
        );
        final cmi = _crossModuleInsights.build(
          lifecycle: life.snapshot,
          preparation: prep.snapshot,
          daily: day.snapshot,
          brain: br.snapshot,
          commercial: com.snapshot,
          proposal: prop.snapshot,
          executiveTimeline: tl?.timeline,
          proposedFields: fields,
          tool: toolId,
        );
        crossModuleInsightsVm =
            PlayCrossModuleInsightsDebugViewModel.fromHandoff(
              cmi,
              enabled: true,
            );
        insightsForResponse = cmi?.insights;
        timelineForResponse ??= tl?.timeline;
      } catch (_) {
        crossModuleInsightsVm = const PlayCrossModuleInsightsDebugViewModel(
          enabled: true,
          empty: true,
        );
      }
    }

    if (!orchestrated &&
        (wantsCommercial ||
            wantsOperational ||
            primary.type.name.contains('Commercial'))) {
      try {
        final handoff = _commercial.runPipeline(
          sourceText: _safeSource(rawText),
          proposedFields: fields,
          sessionId: correlationId,
          tool: toolId,
        );
        commercial = PlayCommercialSummaryViewModel.fromSnapshot(
          handoff.snapshot,
          enabled: _capabilities.canCommercialCopilot,
        );
        final intel = handoff.intelligenceHandoff.intelligence;
        operational = PlayOperationalStateViewModel.fromDomain(
          intel,
          enabled: _capabilities.canOperationalIntelligence,
        );
        final recs = handoff
            .intelligenceHandoff
            .insightHandoff
            .recommendationHandoff
            .recommendations;
        recommendations = recs
            .map(PlayRecommendationViewModel.fromDomain)
            .toList();
        insights = handoff.intelligenceHandoff.insightHandoff.insights
            .map(PlayInsightViewModel.fromDomain)
            .toList();
      } catch (_) {
        // Fallback: commercial engine only (no upstream planning mutation).
        final engine = LocalCommercialEngine(clock: _clock);
        final snap = engine.buildSnapshot(
          CommercialAnalyzeInput(
            sourceText: rawText,
            proposedFields: fields,
            capabilityEnabled: _capabilities.canCommercialCopilot,
          ),
          at: now,
        );
        commercial = PlayCommercialSummaryViewModel.fromSnapshot(
          snap,
          enabled: _capabilities.canCommercialCopilot,
        );
      }
    } else if (!orchestrated &&
        (wantsOperational ||
            primary.type.name.contains('Operational') ||
            primary.type.name.contains('Intelligence'))) {
      try {
        final handoff = _intelligence.runPipeline(
          sourceText: _safeSource(rawText),
          proposedFields: fields,
          sessionId: correlationId,
          tool: toolId,
        );
        operational = PlayOperationalStateViewModel.fromDomain(
          handoff.intelligence,
          enabled: _capabilities.canOperationalIntelligence,
        );
        recommendations = handoff
            .insightHandoff
            .recommendationHandoff
            .recommendations
            .map(PlayRecommendationViewModel.fromDomain)
            .toList();
        insights = handoff.insightHandoff.insights
            .map(PlayInsightViewModel.fromDomain)
            .toList();
      } catch (_) {
        operational = PlayOperationalStateViewModel(
          enabled: _capabilities.canOperationalIntelligence,
          empty: true,
        );
      }
    }

    if (!orchestrated &&
        (wantsMultimodal || primary.type.name.contains('Multimodal'))) {
      final mmType = _multimodalType(folded);
      final input = MultimodalInput(
        id: 'mm-$correlationId',
        type: mmType,
        source: MultimodalSource.conversation,
        providedText: rawText,
        createdAt: now,
        correlationId: correlationId,
        metadata: MultimodalMetadata(notes: rawText, tags: _tagsFrom(folded)),
      );
      final mm = _multimodal.analyze(inputs: [input], tool: toolId);
      multimodal = PlayMultimodalSummaryViewModel.fromSnapshot(
        mm.snapshot,
        enabled: _capabilities.canMultimodalIntelligence,
      );
      if (mm.snapshot?.limitations.isNotEmpty == true) {
        limitation = mm.snapshot!.limitations.first;
      }
    }

    if (!orchestrated && wantsProposal) {
      try {
        final handoff = _proposal.analyze(
          sourceText: rawText,
          proposedFields: fields,
          sessionId: correlationId,
          tool: toolId,
          enrichFromUpstream: false,
        );
        proposal = PlayProposalSummaryViewModel.fromSnapshot(
          handoff.snapshot,
          enabled: _capabilities.canProposalCopilot,
        );
      } catch (_) {
        proposal = PlayProposalSummaryViewModel(
          enabled: _capabilities.canProposalCopilot,
          empty: true,
        );
      }
    }

    if (!orchestrated && wantsLifecycle) {
      try {
        final handoff = _lifecycle.analyze(
          sourceText: rawText,
          proposedFields: fields,
          sessionId: correlationId,
          tool: toolId,
          enrichFromUpstream: true,
        );
        lifecycle = PlayLifecycleSummaryViewModel.fromSnapshot(
          handoff.snapshot,
          enabled: _capabilities.canEventLifecycle,
        );
      } catch (_) {
        lifecycle = PlayLifecycleSummaryViewModel(
          enabled: _capabilities.canEventLifecycle,
          empty: true,
        );
      }
    }

    if (!orchestrated && wantsDaily) {
      try {
        final handoff = _daily.analyze(
          sourceText: rawText,
          proposedFields: fields,
          sessionId: correlationId,
          tool: toolId,
          enrichFromUpstream: true,
        );
        daily = PlayDailyOperationsViewModel.fromSnapshot(
          handoff.snapshot,
          enabled: _capabilities.canDailyOperations,
        );
      } catch (_) {
        daily = PlayDailyOperationsViewModel(
          enabled: _capabilities.canDailyOperations,
          empty: true,
        );
      }
    }

    if (!orchestrated && wantsPreparation) {
      try {
        final handoff = _preparation.analyze(
          sourceText: rawText,
          proposedFields: fields,
          sessionId: correlationId,
          tool: toolId,
          enrichFromUpstream: true,
        );
        preparation = PlayPreparationViewModel.fromSnapshot(
          handoff.snapshot,
          enabled: _capabilities.canEventPreparation,
        );
      } catch (_) {
        preparation = PlayPreparationViewModel(
          enabled: _capabilities.canEventPreparation,
          empty: true,
        );
      }
    }

    if (!orchestrated && wantsBrain) {
      try {
        final handoff = _brain.analyze(
          sourceText: rawText,
          proposedFields: fields,
          sessionId: correlationId,
          tool: toolId,
          enrichFromUpstream: true,
        );
        brain = PlayEventBrainViewModel.fromSnapshot(
          handoff.snapshot,
          enabled: _capabilities.canEventBrain,
        );
      } catch (_) {
        brain = PlayEventBrainViewModel(
          enabled: _capabilities.canEventBrain,
          empty: true,
        );
      }
    }

    // FEATURE-014 — terminal post-process (once per turn; not a planned module).
    PlayResponseBlueprint? responseBlueprint;
    final responseHandoff = _playResponseBuilder.compose(
      PlayResponseCompositionInput(
        intentTypeName: primary.type.name,
        sourceText: effectiveText,
        playContext: playContextForResponse,
        timeline: timelineForResponse,
        crossModuleInsights: insightsForResponse,
        planModuleIds: planModuleIdsForResponse,
        correlationId: correlationId,
      ),
    );
    playResponseBuilderVm = PlayResponseBuilderDebugViewModel.fromHandoff(
      responseHandoff,
      enabled: _capabilities.canPlayResponseBuilderDebug,
    );
    final playResponseBuilderMetrics =
        PlayResponseBuilderTurnMetrics.fromResult(
          result: responseHandoff.result,
          observation: responseHandoff.observation,
        );
    // Pass blueprint for composed + insufficientContext (CTO R1).
    // _composeReply merges legacy essential content with non-duplicate sections
    // and always surfaces PlayResponseLimitation in the presentation path.
    if (responseHandoff.result.shouldUseBlueprint) {
      responseBlueprint = responseHandoff.result.blueprint;
    }

    final intentLabel = LocalAssistantResponseBuilder.labelForIntent(
      primary.type,
    );
    final reply = _composeReply(
      intentLabel: intentLabel,
      quoteSummaryBody: quoteSummaryBody,
      commercial: commercial,
      operational: operational,
      multimodal: multimodal,
      proposal: proposal,
      lifecycle: lifecycle,
      daily: daily,
      preparation: preparation,
      brain: brain,
      orchestrator: orchestrator,
      limitation: limitation,
      capabilities: _capabilities,
      blueprint: responseBlueprint,
    );

    // FEATURE-015 — always exactly once per turn (facade decides engine).
    final evidenceExplorer = _playEvidenceExplorer.explore(
      PlayEvidenceExplorerInput(
        messageId: evidenceMessageId,
        blueprint: responseBlueprint,
        correlationId: correlationId,
      ),
    );

    // FEATURE-019 — always exactly once after 015 and before 016.
    // readQuote: empty references (public ORC number is never a navigable entityId).
    final evidenceLinkCoverage = _playEvidenceLinkCoverage.compose(
      PlayEvidenceLinkCoverageInput(
        messageId: evidenceMessageId,
        correlationId: correlationId,
        references: isReadQuote ? const [] : toolReferences,
        evidenceResult: evidenceExplorer,
      ),
    );

    // FEATURE-016 — always exactly once per turn (facade decides engine).
    // Input remains evidenceExplorer only — never receives FEATURE-019 coverage.
    final decisionBrief = _playDecisionBrief.compose(
      PlayDecisionBriefInput(
        messageId: evidenceMessageId,
        blueprint: responseBlueprint,
        evidenceResult: evidenceExplorer,
        correlationId: correlationId,
      ),
    );

    // FEATURE-017 — always exactly once per turn (facade decides engine).
    final guidedFollowUps = _playGuidedFollowUps.compose(
      PlayGuidedFollowUpsInput(
        messageId: evidenceMessageId,
        blueprint: responseBlueprint,
        evidenceResult: evidenceExplorer,
        decisionBriefResult: decisionBrief,
        correlationId: correlationId,
      ),
    );

    // FEATURE-018 — always exactly once per normal turn that reaches this stage.
    final followUpContinuation = _playFollowUpContinuity.compose(
      PlayFollowUpContinuationInput(
        followUpAnchor: followUpAnchor,
        originState: originState,
        userMessageId: userMessageId,
        playMessageId: evidenceMessageId,
        correlationId: correlationId,
      ),
    );

    // FEATURE-020 — always exactly once after 018 (structural integrity only).
    final turnIntegrity = _playTurnIntegrity.compose(
      PlayTurnIntegrityInput(
        playMessageId: evidenceMessageId,
        userMessageId: userMessageId,
        correlationId: correlationId,
        evidenceResult: evidenceExplorer,
        linkCoverageResult: evidenceLinkCoverage,
        decisionBriefResult: decisionBrief,
        guidedFollowUpsResult: guidedFollowUps,
        continuationResult: followUpContinuation,
      ),
    );

    // FEATURE-021 — always exactly once after 020 (grounded pack; no transmission).
    final groundedContextPack = _playGroundedContextPack.compose(
      PlayGroundedContextPackInput(
        playMessageId: evidenceMessageId,
        userMessageId: userMessageId,
        correlationId: correlationId,
        compositionResult: responseHandoff.result,
        evidenceResult: evidenceExplorer,
        linkCoverageResult: evidenceLinkCoverage,
        decisionBriefResult: decisionBrief,
        continuationResult: followUpContinuation,
        turnIntegrityResult: turnIntegrity,
      ),
    );

    // FEATURE-022 — prepareDisclosure exactly once after 021 (no transmission).
    final projection = const PlayAiConsentPackProjectionAdapter().project(
      groundedContextPack,
      playMessageId: evidenceMessageId,
      correlationId: correlationId,
    );
    // Disclosure does not authorize; generation stays on controller decisions.
    final aiConsent = _playAiConsent.prepareDisclosure(
      PlayAiConsentPrepareInput(
        playMessageId: evidenceMessageId,
        correlationId: correlationId,
        projection: projection,
        destination: _aiConsentDestination,
      ),
    );

    return PlayPipelineResult(
      replyText: reply,
      intentType: primary.type,
      toolId: toolId,
      correlationId: correlationId,
      confidenceLabel: translateConfidence(primary.confidence.score),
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
      contextMemory: contextMemoryVm,
      executiveTimeline: executiveTimelineVm,
      crossModuleInsights: crossModuleInsightsVm,
      playResponseBuilder: playResponseBuilderVm,
      playResponseBuilderMetrics: playResponseBuilderMetrics,
      evidenceExplorer: evidenceExplorer,
      evidenceLinkCoverage: evidenceLinkCoverage,
      decisionBrief: decisionBrief,
      guidedFollowUps: guidedFollowUps,
      followUpContinuation: followUpContinuation,
      turnIntegrity: turnIntegrity,
      groundedContextPack: groundedContextPack,
      aiConsent: aiConsent,
      recommendations: recommendations,
      insights: insights,
      altersErp: false,
      executes: false,
    );
  }

  String _toolFor(AssistantIntentType type, String raw) {
    if (type == AssistantIntentType.readQuote) {
      return '';
    }
    final folded = raw.toLowerCase();
    if (folded.contains('posso começar a montagem') ||
        folded.contains('posso comecar a montagem') ||
        folded.contains('consulta paralela') ||
        folded.contains('consulta múltipla') ||
        folded.contains('consulta multipla') ||
        folded.contains('linha do tempo') ||
        folded.contains('timeline') ||
        folded.contains('cronologia') ||
        folded.contains('sequência do evento') ||
        folded.contains('sequencia do evento') ||
        folded.contains('insights entre módulos') ||
        folded.contains('insights entre modulos') ||
        folded.contains('correlação') ||
        folded.contains('correlacao') ||
        folded.contains('cross module')) {
      return 'assistant.operationalIntelligence';
    }
    if (folded.contains('qual é a situação geral') ||
        folded.contains('qual e a situacao geral') ||
        folded.contains('situação geral') ||
        folded.contains('situacao geral') ||
        folded.contains('o que mais preocupa hoje') ||
        folded.contains('existe alguma inconsistência') ||
        folded.contains('existe alguma inconsistencia') ||
        folded.contains('qual decisão devo tomar agora') ||
        folded.contains('qual decisao devo tomar agora') ||
        folded.contains('event brain') ||
        folded.contains('decision center')) {
      return 'assistant.operationalIntelligence';
    }
    if (folded.contains('meu evento está pronto') ||
        folded.contains('meu evento esta pronto') ||
        folded.contains('falta alguma coisa') ||
        folded.contains('posso iniciar a montagem') ||
        folded.contains('iniciar a montagem') ||
        folded.contains('ready check') ||
        folded.contains('prontidão do evento') ||
        folded.contains('prontidao do evento') ||
        folded.contains('está preparado') ||
        folded.contains('esta preparado')) {
      return 'assistant.operationalIntelligence';
    }
    if (folded.contains('como está meu dia') ||
        folded.contains('como esta meu dia') ||
        folded.contains('o que precisa da minha atenção') ||
        folded.contains('qual evento é prioridade') ||
        folded.contains('qual evento e prioridade') ||
        folded.contains('resumo do dia') ||
        folded.contains('meu dia')) {
      return 'assistant.operationalIntelligence';
    }
    if (folded.contains('como está meu evento') ||
        folded.contains('como esta meu evento') ||
        folded.contains('estamos atrasados') ||
        folded.contains('próximo passo') ||
        folded.contains('proximo passo') ||
        folded.contains('existe algum bloqueio') ||
        folded.contains('ciclo de vida') ||
        folded.contains('lifecycle') ||
        folded.contains('fase do evento')) {
      return 'assistant.operationalIntelligence';
    }
    if (folded.contains('proposta') ||
        folded.contains('posso enviar') ||
        folded.contains('falta alguma informação') ||
        folded.contains('falta alguma informacao') ||
        folded.contains('pronto para proposta') ||
        folded.contains('checklist da proposta')) {
      // Reuse commercial summary tool — catalog stays at 225.
      if (folded.contains('risco')) return 'assistant.commercialRisks';
      return 'assistant.commercialSummary';
    }
    if (type.name.contains('Commercial') ||
        folded.contains('comercial') ||
        folded.contains('oportunidade')) {
      if (folded.contains('risco')) return 'assistant.commercialRisks';
      if (folded.contains('oportunidade')) {
        return 'assistant.commercialOpportunities';
      }
      if (folded.contains('sinal')) return 'assistant.commercialSignals';
      if (folded.contains('resumo')) return 'assistant.commercialSummary';
      return 'assistant.commercialContext';
    }
    if (type.name.contains('Multimodal') ||
        folded.contains('foto') ||
        folded.contains('áudio') ||
        folded.contains('audio') ||
        folded.contains('transcri')) {
      if (folded.contains('risco')) return 'assistant.multimodalRisks';
      if (folded.contains('requisito')) {
        return 'assistant.multimodalRequirements';
      }
      if (folded.contains('observ')) return 'assistant.multimodalObservations';
      if (folded.contains('resumo')) return 'assistant.multimodalSummary';
      return 'assistant.multimodalAnalysis';
    }
    if (type.name.contains('Intelligence') ||
        type.name.contains('Operational') ||
        folded.contains('operacional') ||
        folded.contains('pendência') ||
        folded.contains('pendencia')) {
      if (folded.contains('status')) return 'assistant.operationalStatus';
      if (folded.contains('resumo')) return 'assistant.intelligenceSummary';
      return 'assistant.operationalIntelligence';
    }
    if (type.name.contains('Insight')) return 'assistant.operationalInsights';
    if (type.name.contains('Recommendation')) {
      return 'assistant.operationalRecommendations';
    }
    // Default consultative tool — still goes through tool framework.
    return 'assistant.commercialSummary';
  }

  MultimodalInputType _multimodalType(String folded) {
    if (folded.contains('tipo:audio') ||
        folded.contains('áudio') ||
        folded.contains('audio')) {
      return MultimodalInputType.audio;
    }
    if (folded.contains('tipo:transcript') || folded.contains('transcri')) {
      return MultimodalInputType.transcript;
    }
    if (folded.contains('tipo:textattachment') ||
        folded.contains('tipo:text_attachment') ||
        folded.contains('anexo') ||
        folded.contains('documento')) {
      return MultimodalInputType.textAttachment;
    }
    if (folded.contains('tipo:image') || folded.contains('imagem')) {
      return MultimodalInputType.image;
    }
    return MultimodalInputType.photo;
  }

  List<String> _tagsFrom(String folded) {
    final tags = <String>[];
    if (folded.contains('led')) tags.add('led');
    if (folded.contains('gerador')) tags.add('gerador');
    if (folded.contains('palco')) tags.add('palco');
    if (folded.contains('acesso')) tags.add('acesso');
    return tags;
  }

  Map<String, Object?> _extractFields(String text) {
    // Lightweight heuristics — never ERP writes; never invent missing values.
    final fields = <String, Object?>{};
    final lower = text.toLowerCase();

    String? labeled(String key) {
      final re = RegExp('$key\\s*[:=]\\s*([^;\\n]+)', caseSensitive: false);
      final m = re.firstMatch(text);
      if (m == null) return null;
      final v = m.group(1)?.trim();
      if (v == null || v.isEmpty) return null;
      return v;
    }

    void put(String field, List<String> labels) {
      for (final l in labels) {
        final v = labeled(l);
        if (v != null) {
          fields[field] = v;
          return;
        }
      }
    }

    put('client', const ['cliente', 'client']);
    put('event', const ['evento', 'event']);
    put('venue', const ['local', 'venue']);
    put('date', const ['data', 'date']);
    put('time', const ['horario', 'horário', 'time']);
    put('power', const ['energia', 'potencia', 'potência', 'power']);
    put('setup', const ['montagem', 'setup']);
    put('equipment', const ['equipamentos', 'equipment']);
    put('team', const ['equipe', 'team']);
    put('audience', const ['convidados', 'publico', 'público', 'audience']);
    put('owner', const ['responsavel', 'responsável', 'owner']);
    put('structure', const ['estrutura', 'structure', 'palco']);
    put('phase', const ['fase', 'phase', 'stage']);

    if (lower.contains('eventos hoje:') || lower.contains('eventoshoje:')) {
      final part = text.split(
        RegExp(r'eventos\s*hoje:\s*', caseSensitive: false),
      );
      if (part.length > 1) {
        final names = part[1]
            .split(RegExp(r'[;\n]'))
            .map((s) => s.trim())
            .where((s) => s.isNotEmpty && !s.contains(':'))
            .take(8)
            .toList();
        if (names.isNotEmpty) fields['eventsToday'] = names;
      }
    }
    if (lower.contains('energia pendente') ||
        lower.contains('energiapendente')) {
      fields['energiaPendente'] = true;
    }
    if (lower.contains('sem equipe') || lower.contains('equipe pendente')) {
      fields['equipePendente'] = true;
    }
    if (lower.contains('risco crítico') || lower.contains('risco critico')) {
      fields['critical'] = true;
      fields['riscoCritico'] = true;
    }
    if (lower.contains('cronograma apertado')) {
      fields['cronogramaApertado'] = true;
    }
    if (lower.contains('cliente aguardando')) {
      fields['clienteAguardando'] = true;
    }

    if (lower.contains('cliente') && fields['client'] == null) {
      final parts = text.split(RegExp(r'cliente\s+', caseSensitive: false));
      if (parts.length > 1) {
        fields['client'] = parts[1].split(RegExp(r'[\s,.]')).first;
      }
    }
    if (lower.contains('evento') && fields['event'] == null) {
      fields['eventType'] = 'evento';
    }
    if (lower.contains('vip')) fields['eventType'] = 'vip';
    if (lower.contains('corporativo')) fields['eventType'] = 'corporativo';
    if (lower.contains('led')) fields['notes'] = 'led';
    if (lower.contains('gerador')) {
      fields['notes'] = '${fields['notes'] ?? ''} gerador'.trim();
    }

    if (lower.contains('local pendente') || lower.contains('sem local')) {
      fields['localPendente'] = true;
    }
    if (lower.contains('equipe incompleta')) {
      fields['equipeIncompleta'] = true;
    }
    if (lower.contains('documentação ausente') ||
        lower.contains('documentacao ausente')) {
      fields['documentacaoAusente'] = true;
    }
    if (lower.contains('local confirmado')) {
      fields['localConfirmado'] = true;
    }
    if (lower.contains('energia confirmada')) {
      fields['energiaConfirmada'] = true;
    }
    if (lower.contains('equipe confirmada') ||
        lower.contains('equipe completa')) {
      fields['equipeConfirmada'] = true;
    }
    if (lower.contains('equipamento confirmado') ||
        lower.contains('equipamentos ok') ||
        lower.contains('equipamentos prontos')) {
      fields['equipamentoConfirmado'] = true;
    }
    if (lower.contains('cronograma ok') ||
        lower.contains('cronograma confirmado')) {
      fields['cronogramaOk'] = true;
    }
    if (lower.contains('cliente ok') || lower.contains('cliente alinhado')) {
      fields['clienteOk'] = true;
    }
    if (lower.contains('documentação ok') ||
        lower.contains('documentacao ok') ||
        lower.contains('contrato assinado')) {
      fields['documentacaoOk'] = true;
    }
    if (lower.contains('logística ok') || lower.contains('logistica ok')) {
      fields['logisticaOk'] = true;
    }
    if (lower.contains('comunicação ok') ||
        lower.contains('comunicacao ok') ||
        lower.contains('briefing ok')) {
      fields['comunicacaoOk'] = true;
    }

    if (lower.contains('lifecycle ready') ||
        lower.contains('lifecycle diz ready')) {
      fields['lifecycleReady'] = true;
    }
    if (lower.contains('preparation blocked') ||
        lower.contains('preparation diz blocked')) {
      fields['preparationBlocked'] = true;
    }
    if (lower.contains('proposta pronta') ||
        lower.contains('pronto para proposta')) {
      fields['proposalReady'] = true;
    }
    if (lower.contains('contrato inexistente') ||
        lower.contains('sem contrato')) {
      fields['contratoInexistente'] = true;
    }
    if (lower.contains('agenda marca reunião') ||
        lower.contains('agenda marca reuniao') ||
        lower.contains('reunião na agenda')) {
      fields['agendaReuniao'] = true;
    }
    if (lower.contains('pronto para montagem')) {
      fields['prontoMontagem'] = true;
    }
    if (lower.contains('eventos ativos:')) {
      final part = text.split(
        RegExp(r'eventos ativos:\s*', caseSensitive: false),
      );
      if (part.length > 1) {
        final n = int.tryParse(part[1].trim().split(RegExp(r'\s|;')).first);
        if (n != null) fields['activeEvents'] = n;
      }
    }

    return fields;
  }

  /// Prefer phrases the planning pipeline already understands.
  String _safeSource(String raw) {
    final lower = raw.toLowerCase();
    if (lower.contains('criar evento') ||
        lower.contains('cadastrar cliente') ||
        lower.contains('criar contrato') ||
        lower.contains('criar produto')) {
      return raw;
    }
    if (lower.contains('cliente')) return 'Cadastrar cliente Acme';
    if (lower.contains('contrato')) return 'Criar contrato';
    return 'Criar evento';
  }

  PlayContext _playContextForFoundQuote(PlayQuoteSummaryProjection projection) {
    final summaries = <String>[
      'Resumo do orçamento ${projection.publicNumber}',
      if ((projection.clientName ?? '').trim().isNotEmpty)
        'Cliente: ${projection.clientName!.trim()}',
      'Status: ${projection.statusLabelPt}',
    ];
    return PlayContext(summaries: List.unmodifiable(summaries));
  }

  String _composeReply({
    required String intentLabel,
    String? quoteSummaryBody,
    required PlayCommercialSummaryViewModel? commercial,
    required PlayOperationalStateViewModel? operational,
    required PlayMultimodalSummaryViewModel? multimodal,
    required PlayProposalSummaryViewModel? proposal,
    required PlayLifecycleSummaryViewModel? lifecycle,
    required PlayDailyOperationsViewModel? daily,
    required PlayPreparationViewModel? preparation,
    required PlayEventBrainViewModel? brain,
    required PlayOrchestratorDebugViewModel? orchestrator,
    required String? limitation,
    required AssistantCapabilities capabilities,
    PlayResponseBlueprint? blueprint,
  }) {
    final buf = StringBuffer();
    buf.writeln('Interpretei como $intentLabel.');
    buf.writeln();

    if (quoteSummaryBody != null && quoteSummaryBody.trim().isNotEmpty) {
      buf.writeln(quoteSummaryBody.trim());
      buf.writeln();
    }

    final legacy = _composeLegacyModuleBody(
      commercial: commercial,
      operational: operational,
      multimodal: multimodal,
      proposal: proposal,
      lifecycle: lifecycle,
      daily: daily,
      preparation: preparation,
      brain: brain,
      orchestrator: orchestrator,
      limitation: limitation,
      capabilities: capabilities,
    );
    final hasLegacy = legacy.trim().isNotEmpty;

    if (hasLegacy) {
      buf.writeln(legacy.trim());
      buf.writeln();
    }

    final presentedNorm = <String>{
      for (final line in buf.toString().split('\n'))
        if (line.trim().isNotEmpty)
          normalizeResponseContent(line.replaceFirst(RegExp(r'^·\s*'), '')),
    };

    if (blueprint != null && !blueprint.empty) {
      for (final section in blueprint.sections) {
        if (section.items.isEmpty) continue;
        final fresh = <PlayResponseItem>[
          for (final item in section.items)
            if (!presentedNorm.contains(normalizeResponseContent(item.content)))
              item,
        ];
        if (fresh.isEmpty) continue;
        buf.writeln(section.kind.labelPt);
        for (final item in fresh.take(8)) {
          buf.writeln('· ${item.content}');
          presentedNorm.add(normalizeResponseContent(item.content));
        }
        buf.writeln();
      }
    }

    buf.writeln(
      'Nenhuma ação automática foi executada. '
      'Nenhum orçamento, contrato ou alteração de ERP foi gerado.',
    );
    return buf.toString().trim();
  }

  String _formatQuoteSummaryReply(PlayQuoteSummaryLookupResult result) {
    return switch (result) {
      PlayQuoteSummaryCapabilityDisabled() =>
        'A consulta estruturada de orçamento não está disponível neste momento.',
      PlayQuoteSummaryInvalidNumber() =>
        'Informe o número do orçamento no formato ORC-AAAA-NNNN.',
      PlayQuoteSummaryNotFound(:final publicNumber) =>
        'Não encontrei o orçamento $publicNumber.',
      PlayQuoteSummaryDataIntegrityConflict(:final publicNumber) =>
        'Há um conflito de integridade para o orçamento $publicNumber. '
            'A consulta foi interrompida por segurança.',
      PlayQuoteSummaryInternalFallback() =>
        'Não foi possível concluir a consulta de orçamento no momento.',
      PlayQuoteSummaryFound(:final projection) =>
        _formatFoundQuoteSummary(projection),
    };
  }

  String _formatFoundQuoteSummary(PlayQuoteSummaryProjection projection) {
    final buf = StringBuffer()
      ..writeln('Resumo do orçamento ${projection.publicNumber}');
    final client = projection.clientName?.trim();
    if (client != null && client.isNotEmpty) {
      buf.writeln('Cliente: $client');
    }
    final eventParts = <String>[
      if ((projection.eventName ?? '').trim().isNotEmpty)
        projection.eventName!.trim(),
      if ((projection.eventType ?? '').trim().isNotEmpty)
        projection.eventType!.trim(),
    ];
    final eventDate = projection.eventDate;
    if (eventDate != null) {
      eventParts.add('Data: ${BrazilianDateFormat.format(eventDate)}');
    }
    if (eventParts.isNotEmpty) {
      buf.writeln('Evento: ${eventParts.join(' · ')}');
    }
    buf.writeln('Status: ${projection.statusLabelPt}');
    final validUntil = projection.validUntil;
    if (validUntil != null) {
      buf.writeln('Validade: ${BrazilianDateFormat.format(validUntil)}');
    }
    final total = projection.totalCents;
    if (total != null) {
      buf.writeln('Total: ${_formatCentsBr(total)}');
    }
    if (projection.items.isNotEmpty) {
      buf.writeln('Itens principais:');
      for (final item in projection.items) {
        buf.writeln('· ${item.name} (${item.quantity})');
      }
    }
    return buf.toString().trim();
  }

  static String _formatCentsBr(int cents) {
    final negative = cents < 0;
    final abs = cents.abs();
    final reais = abs ~/ 100;
    final centavos = (abs % 100).toString().padLeft(2, '0');
    final digits = reais.toString();
    final buffered = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      final fromEnd = digits.length - i;
      if (i > 0 && fromEnd % 3 == 0) buffered.write('.');
      buffered.write(digits[i]);
    }
    final formatted = 'R\$ $buffered,$centavos';
    return negative ? '-$formatted' : formatted;
  }

  String _composeLegacyModuleBody({
    required PlayCommercialSummaryViewModel? commercial,
    required PlayOperationalStateViewModel? operational,
    required PlayMultimodalSummaryViewModel? multimodal,
    required PlayProposalSummaryViewModel? proposal,
    required PlayLifecycleSummaryViewModel? lifecycle,
    required PlayDailyOperationsViewModel? daily,
    required PlayPreparationViewModel? preparation,
    required PlayEventBrainViewModel? brain,
    required PlayOrchestratorDebugViewModel? orchestrator,
    required String? limitation,
    required AssistantCapabilities capabilities,
  }) {
    final buf = StringBuffer();

    if (orchestrator != null &&
        orchestrator.enabled &&
        !orchestrator.empty &&
        capabilities.canPlayOrchestratorDebug) {
      buf.writeln(
        'Orchestrator — ${orchestrator.planKind} '
        '(${orchestrator.totalDurationMs ?? 0}ms)',
      );
      buf.writeln('Plano: ${orchestrator.modules.join(' → ')}');
      buf.writeln();
    }

    if (brain != null && brain.enabled && !brain.empty) {
      buf.writeln('Event Brain — Decision Center');
      buf.writeln(brain.summary ?? '');
      if (brain.priorities.isNotEmpty) {
        buf.writeln('Prioridade: ${brain.priorities.first}');
      }
      if (brain.conflicts.isNotEmpty) {
        buf.writeln('Conflito: ${brain.conflicts.first}');
      }
      if (brain.recommendations.isNotEmpty) {
        buf.writeln('Decisão sugerida: ${brain.recommendations.first}');
      }
      buf.writeln();
    } else if (brain != null && !brain.enabled) {
      buf.writeln('Event Brain não está habilitado (canEventBrain=false).');
      buf.writeln();
    }

    if (preparation != null && preparation.enabled && !preparation.empty) {
      buf.writeln(
        'Preparation — readiness: ${preparation.readinessPercent}% '
        '(${preparation.readinessLabel})',
      );
      buf.writeln(preparation.summary ?? '');
      if (preparation.issues.isNotEmpty) {
        buf.writeln('Problemas: ${preparation.issues.take(2).join(' · ')}');
      }
      if (preparation.recommendations.isNotEmpty) {
        buf.writeln(
          'Recomendações: ${preparation.recommendations.take(3).join(' · ')}',
        );
      }
      buf.writeln();
    } else if (preparation != null && !preparation.enabled) {
      buf.writeln(
        'Event Preparation não está habilitado (canEventPreparation=false).',
      );
      buf.writeln();
    }

    if (daily != null && daily.enabled && !daily.empty) {
      buf.writeln('Daily Operations — ${daily.dateLabel}');
      buf.writeln(daily.executiveSummary ?? '');
      if (daily.priorities.isNotEmpty) {
        buf.writeln('Prioridade: ${daily.priorities.first}');
      }
      if (daily.nextSteps.isNotEmpty) {
        buf.writeln('Próxima ação: ${daily.nextSteps.first}');
      }
      buf.writeln();
    } else if (daily != null && !daily.enabled) {
      buf.writeln(
        'Daily Operations não está habilitado (canDailyOperations=false).',
      );
      buf.writeln();
    }

    if (lifecycle != null && lifecycle.enabled && !lifecycle.empty) {
      buf.writeln('Lifecycle — fase: ${lifecycle.currentPhase}');
      buf.writeln('Saúde: ${lifecycle.healthLabel}');
      buf.writeln('Progresso: ${lifecycle.overallProgress}%');
      buf.writeln(lifecycle.headline ?? '');
      if (lifecycle.nextAction != null) {
        buf.writeln('Próxima ação: ${lifecycle.nextAction}');
      }
      if (lifecycle.blockers.isNotEmpty) {
        buf.writeln('Bloqueios: ${lifecycle.blockers.take(2).join(' · ')}');
      }
      buf.writeln();
    } else if (lifecycle != null && !lifecycle.enabled) {
      buf.writeln(
        'Event Lifecycle não está habilitado (canEventLifecycle=false).',
      );
      buf.writeln();
    }

    if (proposal != null && proposal.enabled && !proposal.empty) {
      buf.writeln(
        'Proposal Copilot — readiness: ${proposal.readinessScore}/100',
      );
      buf.writeln('Estágio: ${proposal.stageLabel}');
      buf.writeln(proposal.headline ?? '');
      if (proposal.pending.isNotEmpty) {
        buf.writeln('Pendências: ${proposal.pending.take(3).join(' · ')}');
      }
      if (proposal.suggestions.isNotEmpty) {
        buf.writeln(
          'Perguntas sugeridas: ${proposal.suggestions.take(3).join(' · ')}',
        );
      }
      if (proposal.readyForProposal) {
        buf.writeln(
          'Pronto para montar a proposta manualmente '
          '(sem envio automático).',
        );
      }
      buf.writeln();
    } else if (proposal != null && !proposal.enabled) {
      buf.writeln(
        'Proposal Copilot não está habilitado (canProposalCopilot=false).',
      );
      buf.writeln();
    }

    if (commercial != null && commercial.enabled && !commercial.empty) {
      buf.writeln('Situação comercial: ${commercial.overallSituation}');
      buf.writeln('Cliente: ${commercial.client}');
      buf.writeln('Evento: ${commercial.event}');
      buf.writeln('Próxima ação: ${commercial.nextAction}');
    } else if (commercial != null && !commercial.enabled) {
      buf.writeln(
        'Commercial Copilot não está habilitado (canCommercialCopilot=false).',
      );
    }

    if (operational != null && operational.enabled && !operational.empty) {
      buf.writeln();
      buf.writeln(
        'Estado operacional: ${operational.overallStatus}'
        '${operational.headline != null ? ' — ${operational.headline}' : ''}',
      );
      buf.writeln('Próximo passo sugerido: ${operational.nextSuggestedStep}');
    } else if (operational != null && !operational.enabled) {
      buf.writeln(
        'Operational Intelligence não está habilitado '
        '(canOperationalIntelligence=false).',
      );
    }

    if (multimodal != null && multimodal.enabled && !multimodal.empty) {
      buf.writeln();
      buf.writeln('Análise multimodal (textual): ${multimodal.overallStatus}');
      if (multimodal.mainFindings.isNotEmpty) {
        buf.writeln('Achados: ${multimodal.mainFindings.join('; ')}');
      }
      if (multimodal.limitations.isNotEmpty) {
        buf.writeln('Limitações: ${multimodal.limitations.first}');
      }
      buf.writeln(
        'O provider local ainda não interpreta mídia real. '
        'Use descrição ou transcrição textual.',
      );
    } else if (multimodal != null && !multimodal.enabled) {
      buf.writeln(
        'Multimodal Intelligence não está habilitado '
        '(canMultimodalIntelligence=false).',
      );
    }

    if (limitation != null) {
      buf.writeln();
      buf.writeln('Limitação: $limitation');
    }

    return buf.toString();
  }
}
