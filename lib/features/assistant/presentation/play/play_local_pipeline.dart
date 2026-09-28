import '../../domain/commercial/commercial.dart';
import '../../domain/context_memory/context_memory.dart';
import '../../domain/operational_memory/operational_memory.dart';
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
import '../../domain/play_date_resolution/play_date_resolution.dart';
import '../../domain/play_model_context/play_model_context.dart';
import '../../domain/play_model_context/play_model_conversation_turn.dart';
import '../../domain/play_agenda_actions/play_agenda_actions.dart';
import '../../domain/play_agenda_tools/play_agenda_tools.dart';
import '../../domain/play_conversation/play_conversation.dart';
import '../../domain/play_module_query/play_module_query.dart';
import '../../domain/play_query_planner/play_query_planner.dart';
import '../../domain/play_synthesis/play_synthesis.dart';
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
import '../../services/local_play_query_planner_executor.dart';
import '../../services/local_play_synthesis_orchestrator.dart';
import '../../services/play_model_orchestrator.dart';
import '../../services/play_synthesis_orchestrator.dart';
import '../../domain/tool_registry/tool_registry.dart';
import '../../utils/assistant_text_normalizer.dart';
import '../../../../core/formatting/brazilian_date_format.dart';
import 'play_natural_reply_composer.dart';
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
    LocalOperationalConversationMemory? operationalMemory,
    LocalPlayDateResolver? dateResolver,
    PlayQueryPlanner? queryPlanner,
    this._moduleQueryPort,
    this._agendaTools,
    this._agendaActions,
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
    LocalPlaySynthesisFacade? playSynthesisFacade,
    PlaySynthesisOrchestrator? synthesisOrchestrator,
    this._modelOrchestrator,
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
       _operationalMemory =
           operationalMemory ?? LocalOperationalConversationMemory(),
       _dateResolver = dateResolver ?? LocalPlayDateResolver(clock: clock),
       _queryPlanner = queryPlanner ?? const PlayQueryPlanner(),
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
           ),
       _playSynthesis =
           playSynthesisFacade ??
           LocalPlaySynthesisFacade(
             canPlaySynthesis: capabilities.canPlaySynthesis,
             engine: const LocalPlaySynthesisEngine(),
             renderer: const LocalPlaySynthesisTextRenderer(),
           ),
       _synthesisOrchestrator =
           synthesisOrchestrator ?? const LocalPlaySynthesisOrchestrator();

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
  final LocalOperationalConversationMemory _operationalMemory;
  final LocalPlayDateResolver _dateResolver;
  final PlayQueryPlanner _queryPlanner;
  final PlayModuleQueryPort? _moduleQueryPort;

  /// FEATURE-025 — the agenda tool surface, used for questions the presented
  /// page cannot answer on its own ("o que vem depois desse evento?").
  final PlayAgendaToolPort? _agendaTools;

  /// CAMADA 2 — the agenda **mutation** surface. Null (or a disabled
  /// capability) keeps the DJ strictly read-only, exactly as before.
  final PlayAgendaActionPort? _agendaActions;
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
  final LocalPlaySynthesisFacade _playSynthesis;
  final PlaySynthesisOrchestrator _synthesisOrchestrator;
  final PlayModelOrchestrator? _modelOrchestrator;
  final PlayAiConsentDestination? _aiConsentDestination;
  final DateTime Function() _clock;
  int _seq = 0;
  PlaySynthesisResponse? _lastSynthesisResponse;

  /// FEATURE-023 — previous turns of this conversation, sent to the model as
  /// real chat messages so it never treats a follow-up as a new conversation.
  final List<PlayModelConversationTurn> _conversationTurns = [];
  static const int _maxConversationTurns = 8;

  /// FEATURE-024 — records the previous turn really presented, used to resolve
  /// anaphoric follow-ups ("qual é o primeiro?", "onde é o aniversário?").
  PlayFollowUpContext? _followUpContext;

  /// CP-2 — window the previous turn really presented and whether that read
  /// came back empty. Lets a positioning turn ("então vou tirar o dia de
  /// folga") cite the context **without asserting availability that was never
  /// shown**: [PlayPositioningContext] is only built when the previous turn
  /// queried the Agenda and found nothing.
  String? _lastWindowLabel;
  DateTime? _lastWindowFrom;
  bool _lastWindowClear = false;

  /// CAMADA 2 — the in-progress Agenda creation of this conversation. Cleared
  /// when executed, cancelled or when the user changes the subject.
  PlayAgendaActionSession? _pendingAgendaAction;

  /// How many times the assistant already spoke in this conversation.
  int _assistantTurns = 0;

  /// CAMADA 2 — deterministic Agenda mutation grammar. Pure and injectable;
  /// never uses the model to decide that something must be written.
  static const PlayAgendaActionIntentResolver _agendaActionIntent =
      PlayAgendaActionIntentResolver();
  late final PlayAgendaActionFieldExtractor _agendaActionFields =
      PlayAgendaActionFieldExtractor(clock: _clock);

  LocalContextMemoryFacade get contextMemory => _contextMemory;
  LocalExecutiveTimelineFacade get executiveTimeline => _executiveTimeline;
  AssistantCapabilities get capabilities => _capabilities;

  void clearContextMemory() {
    _contextMemory.clearSession(tool: 'play.clear');
    _operationalMemory.clear();
    _lastSynthesisResponse = null;
    _conversationTurns.clear();
    _followUpContext = null;
    _lastWindowLabel = null;
    _lastWindowFrom = null;
    _lastWindowClear = false;
    _pendingAgendaAction = null;
    _assistantTurns = 0;
  }

  /// FEATURE-023 — appends one completed turn to the conversation transcript,
  /// bounded so the prompt never grows without limit.
  void _rememberTurn({
    required String userBlock,
    required String assistantText,
  }) {
    _assistantTurns++;
    final reply = assistantText.trim();
    if (reply.isEmpty) return;
    _conversationTurns.add(
      PlayModelConversationTurn(userBlock: userBlock, assistantText: reply),
    );
    if (_conversationTurns.length > _maxConversationTurns) {
      _conversationTurns.removeRange(
        0,
        _conversationTurns.length - _maxConversationTurns,
      );
    }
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

    // CAMADA 2 — DJ PRO AI AÇÃO. An explicit Agenda mutation is resolved here,
    // before any read/casual routing: it must never be answered by the
    // conversational fallback ("Quer que eu consulte algo no OPPERAI?").
    final agendaActionTurn = await _handleAgendaActionTurn(
      rawText: rawText,
      correlationId: correlationId,
    );
    if (agendaActionTurn != null) return agendaActionTurn;

    // C5.10 — deterministic operational continuation resolution. Short user
    // turns ("autorizado", "sim", "não", "e amanhã?", "qual o status dele?")
    // are resolved against the previous turn state. When a continuation
    // rewrites the text, the pipeline processes the rewritten turn instead of
    // the raw one. Never uses the LLM to decide this.
    var turnText = rawText;
    String? deniedReply;
    var resetOperationalMemory = false;
    if (_capabilities.canPlayOperationalConversationMemory) {
      final continuation = _operationalMemory.detectContinuation(rawText);
      switch (continuation.kind) {
        case OperationalContinuationKind.authorizationGranted:
          turnText = continuation.rewrittenText ?? rawText;
          _operationalMemory.clearPending();
        case OperationalContinuationKind.authorizationDenied:
        case OperationalContinuationKind.confirmationDenied:
          _operationalMemory.clearPending();
          deniedReply = 'Entendido. Não vou executar essa consulta.';
        case OperationalContinuationKind.temporalShift:
        case OperationalContinuationKind.entityContinuation:
          turnText = continuation.rewrittenText ?? rawText;
        case OperationalContinuationKind.explicitCorrection:
          resetOperationalMemory = true;
          _contextMemory.clearSession(tool: 'play.correction');
          _operationalMemory.clear();
        case OperationalContinuationKind.confirmationAffirmed:
        case OperationalContinuationKind.ambiguousReference:
        case OperationalContinuationKind.none:
          break;
      }
    }

    final request = AssistantRequest(
      id: correlationId,
      rawText: turnText,
      locale: 'pt_BR',
      timezone: 'America/Campo_Grande',
      timestamp: now,
      origin: AssistantInputOrigin.typedText,
    );
    final parse = AssistantParseResult(
      entities: const [],
      normalizedText: turnText,
    );
    final intents = _classifier.classify(request: request, parseResult: parse);
    final primary = intents.isNotEmpty
        ? intents.first
        : const AssistantIntent(
            type: AssistantIntentType.unknown,
            confidence: AssistantConfidence.none,
          );

    if (deniedReply != null) {
      return _earlyReply(
        replyText: deniedReply,
        intentType: primary.type,
        toolId: '',
        correlationId: correlationId,
      );
    }

    // C5.11 — equipment/stock WRITE requests never execute and never pretend
    // to. This checkpoint has only the structured read path: a deterministic
    // natural reply explains the action is not available. No ERP write, no
    // authorization pendency, no LLM round-trip (the model could invent an
    // execution).
    if (LocalAssistantIntentClassifier.isExplicitEquipmentWrite(
      AssistantTextNormalizer.fold(turnText),
    )) {
      return _earlyReply(
        replyText:
            'Ainda não consigo alterar o estoque de equipamentos. '
            'Posso consultar status, manutenção, disponibilidade e quantidade, '
            'mas registrar manutenção, dar baixa ou reservar equipamentos ainda '
            'não está disponível nesta versão.',
        intentType: primary.type,
        toolId: '',
        correlationId: correlationId,
      );
    }

    final isReadQuote = primary.type == AssistantIntentType.readQuote;

    // FEATURE-024 — an anaphoric follow-up ("qual é o primeiro?", "que horas
    // termina?", "onde é o aniversário?") is answered deterministically from the
    // records the previous turn really presented. The turn keeps flowing through
    // the normal pipeline (model + C4 + context memory); only the item the
    // conversation settled on is recorded here so the next follow-up keeps the
    // thread. A new question is never intercepted.
    final followUp = const PlayFollowUpResolver().resolve(
      rawText,
      _followUpContext,
    );
    final followUpReferenced = followUp?.referencedIndex;
    if (followUpReferenced != null && _followUpContext != null) {
      _followUpContext = _followUpContext!.withLastReferenced(
        followUpReferenced,
      );
    }

    // FEATURE-025 — "o que vem depois desse evento?" needs a real query past the
    // referenced event; the presented page has no such information.
    if (followUp != null &&
        followUp.kind == PlayFollowUpKind.nextAfter &&
        _followUpContext != null) {
      final answer = await _nextAfterAnswer(followUp);
      _followUpContext = _followUpContext!.withResolvedAnswer(answer);
    }

    late final String toolId;
    late final List<AssistantToolReference> toolReferences;
    String? quoteSummaryBody;
    PlayContext? readQuotePlayContext;

    if (isReadQuote) {
      toolId = '';
      toolReferences = const [];
      final publicNumber = resolveQuotePublicNumber(turnText);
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
      toolId = _toolFor(primary.type, turnText);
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

    final folded = turnText.toLowerCase();
    final wantsCommercial =
        !isReadQuote &&
        (toolId.contains('commercial') ||
            folded.contains('comercial') ||
            folded.contains('oportunidade') ||
            folded.contains('risco comercial'));
    final wantsOperational =
        !isReadQuote &&
        (toolId.contains('operational') ||
            toolId.contains('Intelligence') ||
            folded.contains('operacional') ||
            folded.contains('situação do evento') ||
            folded.contains('situacao do evento') ||
            folded.contains('pendência') ||
            folded.contains('pendencia'));
    final wantsMultimodal =
        !isReadQuote &&
        (toolId.contains('multimodal') ||
            folded.contains('foto') ||
            folded.contains('áudio') ||
            folded.contains('audio') ||
            folded.contains('transcri') ||
            folded.contains('descrição de foto') ||
            folded.contains('descricao de foto'));
    final wantsProposal =
        !isReadQuote &&
        (folded.contains('proposta') ||
            folded.contains('posso enviar') ||
            folded.contains('falta alguma informação') ||
            folded.contains('falta alguma informacao') ||
            folded.contains('quais riscos') ||
            folded.contains('pronto para proposta') ||
            folded.contains('checklist da proposta') ||
            folded.contains('readiness'));
    final wantsLifecycle =
        !isReadQuote &&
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
    final wantsDaily =
        !isReadQuote &&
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
    final wantsPreparation =
        !isReadQuote &&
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
    final wantsBrain =
        !isReadQuote &&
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
    PlayOperationalMemoryDebugViewModel? operationalMemoryVm;
    PlayDateResolutionDebugViewModel? dateResolutionVm;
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

    Map<String, Object?> fields = _extractFields(turnText);
    var effectiveText = rawText;
    ContextMemoryHandoff? memoryHandoff;

    if (_capabilities.canContextMemory) {
      try {
        memoryHandoff = _contextMemory.processTurn(
          sourceText: turnText,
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

    // AI Orchestrator C1 — resolve date windows from natural language input.
    // Enriches `fields` for downstream orchestration (dateFrom/dateTo/dateLabel)
    // and exposes a read-only debug VM. Never mutates the ERP.
    PlayDateResolution? dateResolutionObj;
    if (_capabilities.canPlayDateResolution) {
      try {
        final resolution = _dateResolver.resolve(effectiveText);
        dateResolutionObj = resolution;
        if (resolution.resolved) {
          fields.addAll(resolution.toFields());
        }
        dateResolutionVm = PlayDateResolutionDebugViewModel.fromResolution(
          resolution,
          enabled: true,
        );
      } catch (_) {
        dateResolutionVm = const PlayDateResolutionDebugViewModel(
          enabled: true,
          empty: true,
        );
      }
    }

    // FEATURE-025 — a time-of-day window ("depois das 20h", "até as 18h") is
    // composed with the resolved day so the agenda tools can answer about a
    // real slot instead of the whole day. Only applied to a single resolved
    // day: for multi-day windows the period would be ambiguous, so the query
    // keeps its whole-day meaning.
    final period = const PlayAgendaPeriodParser().parse(effectiveText);
    final anchorFrom = dateResolutionObj?.dateFrom;
    final anchorTo = dateResolutionObj?.dateTo;
    if (period != null &&
        !period.isFullDay &&
        anchorFrom != null &&
        anchorTo != null &&
        _isSameDay(anchorFrom, anchorTo)) {
      final interval = period.onDay(anchorFrom);
      fields['periodFrom'] = interval.start.toIso8601String();
      fields['periodTo'] = interval.end.toIso8601String();
    }

    // AI Orchestrator C3 — deterministic query planner.
    // After Context Memory + C1, plans the read-only module queries and
    // forwards them to the C2 port. Results are kept structured for the next
    // synthesis checkpoint (C4) — no conversational reply is generated here.
    PlayQueryPlannerExecutionResult? queryPlannerExecution;
    PlayQueryPlannerDebugViewModel? queryPlannerVm;
    if (!isReadQuote &&
        _capabilities.canPlayQueryPlanner &&
        _moduleQueryPort != null) {
      try {
        final executor = LocalPlayQueryPlannerExecutor(
          port: _moduleQueryPort,
          planner: _queryPlanner,
        );
        final execution = await executor.execute(
          input: PlayQueryPlannerInput(
            sourceText: effectiveText,
            intentTypeName: primary.type.name,
            fields: fields,
            dateResolution: dateResolutionObj,
            capabilities: _capabilities,
          ),
          capabilities: _capabilities,
        );
        queryPlannerExecution = execution;
        queryPlannerVm = PlayQueryPlannerDebugViewModel.fromExecution(
          execution,
          enabled: _capabilities.canPlayQueryPlannerDebug,
        );
      } catch (_) {
        queryPlannerVm = const PlayQueryPlannerDebugViewModel(
          enabled: true,
          empty: true,
        );
      }
    }

    // AI Orchestrator C5.4 — real LLM reply for the PLAY chatbox.
    // Reuses the C1/C3/C2 execution already computed above: C5.3 selects the
    // allowlisted context, builds the request and asks the model provider
    // (DeepSeek via the secure backend). Any failure — structured error,
    // throw, empty content — silently falls back to C4 below. No technical
    // detail, provider name, token, HTTP or latency ever reaches the reply.
    // C5.5 — casual turns ("Olá", "Tudo bem?") must reach the model without
    // requiring C1/C3/C2: when the planner produced no execution (unsupported
    // or a planner failure) an empty execution is forwarded so the model can
    // answer conversationally. ERP questions keep the full pipeline context.
    String? modelReplyText;
    String? modelUserBlock;
    PlayModelContextSelection? modelSelection;
    if (!isReadQuote &&
        _capabilities.canPlayModelContext &&
        _modelOrchestrator != null) {
      try {
        final execution =
            queryPlannerExecution ??
            PlayQueryPlannerExecutionResult(
              plan: PlayQueryPlan(
                id: 'play-casual-$_seq',
                kind: PlayQueryPlannerKind.unsupported,
                intentTypeName: primary.type.name,
              ),
              executed: false,
            );
        final turn = await _modelOrchestrator.runWithExecution(
          sourceText: effectiveText,
          execution: execution,
          context: _contextMemory.conversation,
          operationalState: _capabilities.canPlayOperationalConversationMemory
              ? _operationalMemory.state
              : null,
          history: List.unmodifiable(_conversationTurns),
        );
        modelSelection = turn.selection;
        // FEATURE-023 — the exact grounded block sent this turn becomes the next
        // turn's history entry.
        if (turn.serializedUserBlock.trim().isNotEmpty) {
          modelUserBlock = turn.serializedUserBlock;
        }
        final content = turn.response.content.trim();
        if (turn.response.isSuccess && content.isNotEmpty) {
          modelReplyText = content;
        }
      } catch (_) {
        // Silent fallback — C4 below keeps the natural reply.
      }
    }

    // AI Orchestrator C4 — natural synthesis.
    // Transforms C1 (date resolution) + C3 (plan) + C2 (module results) +
    // conversation context into a natural, contextual reply. Only takes over
    // the reply when the planner produced a plan (query or clarification)
    // AND the real LLM did not reply (C5.4 fallback); otherwise the legacy
    // composer keeps the reply. Never writes the ERP.
    PlaySynthesisHandoff? synthesisHandoff;
    if (modelReplyText == null &&
        !isReadQuote &&
        _capabilities.canPlaySynthesis &&
        queryPlannerExecution != null) {
      try {
        final input = _synthesisOrchestrator.build(
          execution: queryPlannerExecution,
          dateResolution: dateResolutionObj,
          context: _contextMemory.conversation,
          sourceText: effectiveText,
          previousResponse: _lastSynthesisResponse,
          followUpContext: _followUpContext,
        );
        if (input.kind != PlaySynthesisKind.unsupported) {
          synthesisHandoff = _playSynthesis.synthesize(input);
          _lastSynthesisResponse = synthesisHandoff.response;
        }
      } catch (_) {
        // Safe path — the legacy composer responds.
      }
    }
    PlaySynthesisDebugViewModel? synthesisVm;
    if (_capabilities.canPlaySynthesis) {
      synthesisVm = synthesisHandoff == null
          ? PlaySynthesisDebugViewModel(
              enabled: _capabilities.canPlaySynthesisDebug,
              empty: true,
            )
          : PlaySynthesisDebugViewModel.fromHandoff(
              synthesisHandoff,
              enabled: _capabilities.canPlaySynthesisDebug,
            );
    }

    // C5.4/C5.5 — CASUAL vs OPERATIONAL routing.
    // A turn with no explicit operational intent (classifier `unknown`), no
    // module planned by the query planner (`unsupported` — nothing to execute)
    // and no pending operational authorization is a natural conversation turn.
    // It must not fall into the structural ERP report: the real model answers
    // it (C5.4) and, when the model is unavailable, the conversational
    // fallback replies instead of the "intenção não identificada" diagnostics.
    // Operational turns keep the full pipeline untouched.
    final isCasualTurn =
        !isReadQuote &&
        primary.type == AssistantIntentType.unknown &&
        (queryPlannerExecution == null ||
            queryPlannerExecution.plan.kind ==
                PlayQueryPlannerKind.unsupported) &&
        !_operationalMemory.state.pendingAuthorization &&
        !_hasOperationalContextSignal(folded);

    // FASE CONVERSACIONAL — the social register of the turn ("oi", "valeu",
    // "quem é você?"), resolved from the vocabulary instead of from a phrase
    // list. It never reaches the ERP report as an "unidentified intention": the
    // model still answers it when available (C5.5), and this is what the
    // fallback says when it is not. Only a turn the social vocabulary fully
    // explains qualifies — "bom dia, o que tenho amanhã?" keeps the pipeline.
    final PlayConversationalIntent? socialIntent =
        _capabilities.canPlayConversationalBase &&
            turnText == rawText &&
            !_operationalMemory.state.pendingAuthorization
        ? const PlayConversationalIntentResolver().resolve(
            turnText,
            operationalVocabulary: _hasOperationalContextSignal(folded),
          )
        : null;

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
    // CP-2 — a turn the social vocabulary FULLY explains ("kkkk", "show",
    // "que legal") is conversation first: the register wins over a coincidental
    // operational keyword match. A bare "show" is an acknowledgement, while
    // "show do Rancho amanhã" keeps leftover tokens and stays operational, so
    // the guard is what makes this safe.
    final socialReply = socialIntent != null && socialIntent.isSocial
        ? const PlaySocialReplyComposer().compose(
            kind: socialIntent.kind,
            now: _clock(),
            introduced: _assistantTurns > 0,
            assistantTurns: _assistantTurns,
            capabilities: _capabilities,
            positioning: _positioningContext(),
          )
        : null;
    final reply =
        modelReplyText ??
        socialReply ??
        (synthesisHandoff != null
            ? synthesisHandoff.replyText
            : isCasualTurn
            ? _composeCasualReply(folded)
            : _composeReply(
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
                sourceText: effectiveText,
              ));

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

    // C5.10 — record the deterministic operational facts of this turn and, when
    // the assistant reply asks for authorization, register the pending action
    // for the next turn. Never uses the LLM to build this state.
    if (_capabilities.canPlayOperationalConversationMemory) {
      final assistantTurn = modelReplyText ?? reply;
      _operationalMemory.recordTurn(
        rawText: rawText,
        intentTypeName: primary.type.name,
        dateResolution: dateResolutionObj ?? PlayDateResolution.none(),
        execution: queryPlannerExecution,
        conversation: _contextMemory.conversation,
        assistantText: assistantTurn,
        authorizationRequested: _operationalMemory.detectAuthorizationRequest(
          assistantTurn,
        ),
        queryText: effectiveText,
        turnSeq: _seq,
        reset: resetOperationalMemory,
        isSocialTurn: socialIntent?.isSocial ?? false,
      );
      operationalMemoryVm = PlayOperationalMemoryDebugViewModel.fromState(
        _operationalMemory,
        enabled: _capabilities.canPlayOperationalConversationMemory,
      );
    }

    // FEATURE-023 — keep the transcript so the next turn has continuity.
    _rememberTurn(
      userBlock: modelUserBlock ?? 'Pergunta do usuário: $effectiveText',
      assistantText: reply,
    );

    // FEATURE-024 — project the records this turn really presented. Rebuilt from
    // the deterministic execution, so it also works when the model answered and
    // C4 synthesis never ran. A turn that executed no query (a follow-up, a
    // casual message) keeps the previous context; an executed query that found
    // nothing clears it, so a stale reference is never reused.
    if (queryPlannerExecution != null && queryPlannerExecution.executed) {
      _followUpContext = PlayFollowUpContext.fromExecution(
        queryPlannerExecution,
      );
      // CP-2 — remember the window this turn presented and whether it was
      // empty, so a positioning turn can cite it honestly.
      _lastWindowLabel = queryPlannerExecution.plan.dateLabel;
      _lastWindowFrom = queryPlannerExecution.plan.dateFrom;
      _lastWindowClear = _executionIsClear(queryPlannerExecution);
    }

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
      operationalMemory: operationalMemoryVm,
      dateResolution: dateResolutionVm,
      queryPlanner: queryPlannerVm,
      queryPlannerExecution: queryPlannerExecution,
      synthesis: synthesisVm,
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
      modelSelection: modelSelection,
      modelReplyUsed: modelReplyText != null,
      recommendations: recommendations,
      insights: insights,
      altersErp: false,
      executes: false,
    );
  }

  // ---------------------------------------------------------------------------
  // CAMADA 2 — AGENDA ACTION FLOW
  // INTENT → VALIDATION → CONFLICT → CONFIRMATION → EXECUTE → VERIFY.
  // Returns null when the turn is not an Agenda mutation, so the read pipeline
  // and the conversational path keep their exact previous behavior.
  // ---------------------------------------------------------------------------

  Future<PlayPipelineResult?> _handleAgendaActionTurn({
    required String rawText,
    required String correlationId,
  }) async {
    final port = _agendaActions;
    if (port == null || !_capabilities.canExecuteCreateEvent) return null;

    final folded = AssistantTextNormalizer.fold(rawText).trim();
    if (folded.isEmpty) return null;

    final pending = _pendingAgendaAction;
    if (pending != null) {
      if (PlayAgendaActionSession.isDenial(folded)) {
        _pendingAgendaAction = null;
        return _agendaActionResult(
          replyText: 'Entendido. Não vou criar esse evento na agenda.',
          correlationId: correlationId,
          userText: rawText,
        );
      }
      if (PlayAgendaActionSession.isAffirmation(folded) &&
          pending.awaitingConfirmation) {
        return _executeAgendaAction(
          pending: pending,
          port: port,
          correlationId: correlationId,
          userText: rawText,
        );
      }
    }

    final intent = _agendaActionIntent.resolve(rawText);
    if (pending == null && !intent.isMutation) return null;

    if (pending == null && intent.kind != PlayAgendaActionKind.createEvent) {
      // EDIT/CANCEL are the next checkpoint. Nothing is written and the DJ says
      // so instead of pretending (or falling back to a generic questionnaire).
      return _agendaActionResult(
        replyText: intent.kind == PlayAgendaActionKind.cancelEvent
            ? 'Ainda não consigo cancelar eventos pela agenda nesta versão. '
                  'Nada foi alterado.'
            : 'Ainda não consigo alterar eventos pela agenda nesta versão. '
                  'Nada foi alterado.',
        correlationId: correlationId,
        userText: rawText,
      );
    }

    // The slot the DJ has just asked for decides how a bare value in this turn
    // is read: an answer to "E o horário de término?" is the end, and can never
    // overwrite the start the user already informed.
    final fields = _agendaActionFields.extract(
      rawText,
      answering: pending?.pendingSlot,
    );

    if (pending != null && !intent.isMutation) {
      // A new consultation ("como está minha agenda?", "e a equipe?") ends the
      // draft: the partial event is dropped so the DJ answers what was asked.
      if (_agendaActionIntent.looksLikeConsultation(rawText)) {
        _pendingAgendaAction = null;
        return null;
      }
      if (fields.isEmpty) {
        // The user did try to answer, but with something the extractor cannot
        // read ("duas horas depois"). Nothing is guessed and the partial event
        // is kept — the DJ asks again instead of restarting the conversation.
        _pendingAgendaAction = pending.withAwaitingConfirmation(false);
        return _agendaActionResult(
          replyText:
              'Desculpe, não consegui entender. '
              '${pending.nextQuestion ?? 'Pode repetir essa informação?'}',
          correlationId: correlationId,
          userText: rawText,
        );
      }
    }

    final session = (pending ?? const PlayAgendaActionSession()).merge(fields);
    return _advanceAgendaAction(
      session: session,
      port: port,
      correlationId: correlationId,
      userText: rawText,
    );
  }

  /// Asks exactly what is missing, reports a real conflict, or presents what
  /// would be created and waits for confirmation. Never writes.
  Future<PlayPipelineResult> _advanceAgendaAction({
    required PlayAgendaActionSession session,
    required PlayAgendaActionPort port,
    required String correlationId,
    required String userText,
  }) async {
    final question = session.nextQuestion;
    if (question != null) {
      _pendingAgendaAction = session.withAwaitingConfirmation(false);
      return _agendaActionResult(
        replyText: question,
        correlationId: correlationId,
        userText: userText,
      );
    }

    final plan = await port.prepare(
      request: session.toRequest(),
      enabled: true,
    );

    switch (plan.state) {
      case PlayAgendaActionState.invalid:
        // An inverted window is asked again instead of being written.
        final cleaned = plan.missingFields.contains('end')
            ? session.withoutEnd()
            : session;
        _pendingAgendaAction = cleaned.withAwaitingConfirmation(false);
        return _agendaActionResult(
          replyText:
              cleaned.nextQuestion ??
              'Preciso de mais uma informação para seguir.',
          correlationId: correlationId,
          userText: userText,
        );
      case PlayAgendaActionState.conflict:
        _pendingAgendaAction = session.withAwaitingConfirmation(false);
        return _agendaActionResult(
          replyText:
              'Esse horário colide com ${plan.conflictTitles.join(', ')}. '
              'Quer que eu ajuste o horário antes de criar?',
          correlationId: correlationId,
          userText: userText,
        );
      case PlayAgendaActionState.awaitingConfirmation:
        _pendingAgendaAction = session.withAwaitingConfirmation(true);
        // The preview is the payload itself: the same renderer and the same
        // request that would be executed.
        return _agendaActionResult(
          replyText: plan.summary,
          correlationId: correlationId,
          userText: userText,
        );
      case PlayAgendaActionState.executing:
      case PlayAgendaActionState.executed:
      case PlayAgendaActionState.failed:
        _pendingAgendaAction = null;
        return _agendaActionResult(
          replyText:
              'Não consegui preparar essa criação na agenda. Nada foi alterado.',
          correlationId: correlationId,
          userText: userText,
        );
    }
  }

  /// Executes a confirmed creation. Re-checks conflicts first (the agenda may
  /// have changed since the preview) and only reports success when the write
  /// port really confirmed the record.
  Future<PlayPipelineResult> _executeAgendaAction({
    required PlayAgendaActionSession pending,
    required PlayAgendaActionPort port,
    required String correlationId,
    required String userText,
  }) async {
    final plan = await port.prepare(
      request: pending.toRequest(),
      enabled: true,
    );

    if (plan.isBlocked) {
      final cleared = plan.state == PlayAgendaActionState.invalid
          ? pending.withoutEnd()
          : pending;
      final waiting = cleared.withAwaitingConfirmation(false);
      _pendingAgendaAction = waiting;
      return _agendaActionResult(
        replyText: plan.state == PlayAgendaActionState.conflict
            ? 'Antes de criar, esse horário passou a colidir com '
                  '${plan.conflictTitles.join(', ')}. Quer ajustar o horário?'
            : (waiting.nextQuestion ??
                  'Preciso de mais uma informação para seguir.'),
        correlationId: correlationId,
        userText: userText,
      );
    }

    final result = await port.execute(plan: plan, userConfirmed: true);
    _pendingAgendaAction = null;

    if (result.succeeded) {
      // Success is reported from the record the write port read back from the
      // Agenda — never from the intent that was prepared.
      final verified = result.verified;
      final summary = verified == null
          ? pending.describe()
          : PlayAgendaEventSummary.description(
              title: verified.title,
              start: verified.start,
              end: verified.end,
              venue: pending.venue,
            );
      return _agendaActionResult(
        replyText: 'Evento criado com sucesso: $summary.',
        correlationId: correlationId,
        userText: userText,
        altersErp: true,
        executes: true,
      );
    }

    return _agendaActionResult(
      replyText:
          'Não consegui criar o evento porque '
          '${result.failureReason ?? 'a agenda não confirmou a gravação'}. '
          'Nada foi alterado.',
      correlationId: correlationId,
      userText: userText,
    );
  }

  /// Deterministic result for an answered Agenda action turn. Never asserts
  /// success unless the caller really verified it ([altersErp]/[executes] are
  /// only true after a confirmed write).
  PlayPipelineResult _agendaActionResult({
    required String replyText,
    required String correlationId,
    required String userText,
    bool altersErp = false,
    bool executes = false,
  }) {
    _rememberTurn(
      userBlock: 'Pergunta do usuário: $userText',
      assistantText: replyText,
    );
    // An explicit command supersedes an outstanding read authorization: the
    // pendency must never re-fire later as authority for this turn.
    if (_capabilities.canPlayOperationalConversationMemory) {
      _operationalMemory.clearPending();
    }
    final operationalMemoryVm =
        _capabilities.canPlayOperationalConversationMemory
        ? PlayOperationalMemoryDebugViewModel.fromState(
            _operationalMemory,
            enabled: true,
          )
        : null;
    return PlayPipelineResult(
      replyText: replyText,
      intentType: AssistantIntentType.createEvent,
      toolId: PlayAgendaActionId.createEvent.wireName,
      correlationId: correlationId,
      confidenceLabel: translateConfidence(0.9),
      operationalMemory: operationalMemoryVm,
      altersErp: altersErp,
      executes: executes,
    );
  }

  /// C5.10 — minimal deterministic result for short turns answered locally
  /// (e.g. the user denies a pending authorization). No planner, no model, no
  /// ERP calls — the pipeline returns immediately and safely.
  PlayPipelineResult _earlyReply({
    required String replyText,
    required AssistantIntentType intentType,
    required String toolId,
    required String correlationId,
    String? userText,
  }) {
    if (userText != null) {
      _rememberTurn(
        userBlock: 'Pergunta do usuário: $userText',
        assistantText: replyText,
      );
    }
    final operationalMemoryVm =
        _capabilities.canPlayOperationalConversationMemory
        ? PlayOperationalMemoryDebugViewModel.fromState(
            _operationalMemory,
            enabled: true,
          )
        : null;
    return PlayPipelineResult(
      replyText: replyText,
      intentType: intentType,
      toolId: toolId,
      correlationId: correlationId,
      confidenceLabel: translateConfidence(0.0),
      operationalMemory: operationalMemoryVm,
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

  static const Set<String> _contextStopwords = {
    'o',
    'a',
    'os',
    'as',
    'um',
    'uma',
    'do',
    'da',
    'dos',
    'das',
    'de',
    'no',
    'na',
    'nos',
    'nas',
    'em',
    'para',
    'com',
    'sem',
    'por',
    'sobre',
    'entre',
    'e',
    'ou',
    'se',
  };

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

    // C5.11 — specific equipment search term ("o qsc 12.2 está disponível?").
    final equipmentSearch = _extractEquipmentSearch(lower);
    if (equipmentSearch != null) {
      fields['equipmentSearch'] = equipmentSearch;
    }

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
        final first = parts[1].split(RegExp(r'[\s,.]')).first.trim();
        if (!_contextStopwords.contains(first.toLowerCase())) {
          fields['client'] = first;
        }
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

  /// C5.11 — extracts a specific equipment search term before a status cue:
  /// "o qsc 12.2 está disponível?" → "qsc 12.2". Aggregate questions
  /// ("quais/tem algum/quantos equipamentos...") never match. The term is the
  /// allowlisted search the C3 planner forwards as a `name contains` filter.
  /// Accents are folded so "disponível"/"manutenção" match the status cues.
  static String? _extractEquipmentSearch(String lower) {
    final folded = AssistantTextNormalizer.fold(lower);
    if (_hasAggregateEquipmentCue(folded)) return null;
    final cue = RegExp(
      r'(est[aá]|est[aã]o|estiver|fica|ficam|encontra-se|encontram-se)\s+'
      r'(disponive(?:l|is)|em manutencao|indisponive(?:l|is)|livres?'
      r'|alugados?|reservados?|em uso|parados?|paradas?|inativos?|em estoque)\b',
    ).firstMatch(folded);
    if (cue == null) return null;
    final before = folded.substring(0, cue.start).trim();
    final tokens = before
        .split(RegExp(r'\s+'))
        .where((t) => t.isNotEmpty)
        .toList();

    final item = <String>[];
    for (final token in tokens.reversed) {
      if (item.length >= 4) break;
      item.insert(0, token);
    }
    while (item.isNotEmpty && _isEquipmentSearchPrefix(item.first)) {
      item.removeAt(0);
    }
    if (item.isNotEmpty) {
      final last = item.length - 1;
      item[last] = item[last].replaceAll(RegExp(r'[?!.,;:]+$'), '');
    }
    if (item.isEmpty) return null;
    if (item.length == 1 && _isEquipmentArticle(item.first)) return null;
    return item.join(' ');
  }

  static bool _isEquipmentSearchPrefix(String token) =>
      _contextStopwords.contains(token) ||
      const {
        'tem',
        'ha',
        'há',
        'qual',
        'qualquer',
        'sabe',
        'saber',
        'se',
        'voce',
        'você',
        'me',
        'diga',
      }.contains(token);

  static bool _isEquipmentArticle(String token) => const {
    'o',
    'a',
    'os',
    'as',
    'um',
    'uma',
    'este',
    'esta',
    'esse',
    'essa',
    'isso',
    'ele',
    'ela',
  }.contains(token);

  static bool _hasAggregateEquipmentCue(String lower) {
    return lower.contains('quais') ||
        lower.contains('quantos') ||
        lower.contains('quantas') ||
        lower.contains('tem algum') ||
        lower.contains('ha algum') ||
        lower.contains('algum equipamento') ||
        lower.contains('tem equipamento') ||
        lower.contains('ha equipamento') ||
        lower.contains('listar') ||
        lower.contains('lista de equipamentos') ||
        lower.contains('todos os equipamentos');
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

  /// C5.5 / FEATURE-023 — conversational fallback for casual turns when the real
  /// model is unavailable. Never exposes intent classification, limitations,
  /// sources or the "no automatic action" report — those belong to the
  /// operational path.
  ///
  /// Introduces the assistant only on the first reply of a conversation. After
  /// that, a courteous acknowledgement gets a short natural answer instead of a
  /// fresh self-introduction.
  String _composeCasualReply(String folded) {
    if (!_capabilities.canPlayConversationalBase) {
      if (_assistantTurns == 0) {
        return '${_greetingFor(_clock())} Sou o DJ PRO AI, '
            'o assistente do OPPERAI. '
            'Posso consultar agenda, orçamentos, clientes, estoque e contratos. '
            'Como posso ajudar?';
      }
      if (_isCourtesyReply(folded)) {
        return 'Por nada! 👍 Se precisar de mais alguma coisa, estou por aqui.';
      }
      return 'Certo. Quer que eu consulte algo no OPPERAI?';
    }

    // FASE CONVERSACIONAL — a casual turn talks; it never reports on itself.
    // The assistant presents itself once per conversation and then answers like
    // a colleague, rotating the wording so a repeated "valeu" never reads like
    // a looping bot.
    const social = PlaySocialReplyComposer();
    final introduced = _assistantTurns > 0;
    if (_isCourtesyReply(folded)) {
      return social.compose(
        kind: PlayConversationalIntentKind.thanks,
        now: _clock(),
        introduced: introduced,
        assistantTurns: _assistantTurns,
        capabilities: _capabilities,
      );
    }
    if (!introduced) {
      // CP-1 — the opening promise comes from the registry too: no module is
      // offered before it is actually connected.
      final offer = const PlayToolRegistry().offerSentence(_capabilities);
      return '${_greetingFor(_clock())} 👋 '
          '${PlaySocialReplyComposer.selfIntroduction}. '
          '${offer.isEmpty ? 'Como posso ajudar?' : '$offer Como posso ajudar?'}';
    }
    // CP-1 — a casual turn with no content is answered from the real capability
    // catalogue: the DJ says what it can do about it instead of denying the
    // information exists.
    return const PlayConversationalFallback().compose(
      capabilities: _capabilities,
      sourceText: folded,
    );
  }

  /// CP-2 — the context a positioning reply may cite, or null.
  ///
  /// Only built when the previous turn really queried the Agenda and the window
  /// came back empty, so "amanhã está tranquilo" is never said about a day the
  /// DJ never looked at.
  PlayPositioningContext? _positioningContext() {
    if (!_lastWindowClear) return null;
    final label = _relativeWindowLabel() ?? _lastWindowLabel?.trim();
    if (label == null || label.isEmpty) return null;
    return PlayPositioningContext(windowLabel: label);
  }

  /// The user's own relative term when the window is today/tomorrow/yesterday,
  /// so the reply keeps the word the day was asked with ("e amanhã?" → "amanhã")
  /// instead of repeating the concrete date. Null for anything else, which
  /// falls back to the label the planner produced.
  String? _relativeWindowLabel() {
    final from = _lastWindowFrom;
    if (from == null) return null;
    final now = _clock();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(from.year, from.month, from.day);
    return switch (target.difference(today).inDays) {
      0 => 'hoje',
      1 => 'amanhã',
      -1 => 'ontem',
      _ => null,
    };
  }

  /// CP-2 — whether an executed query presented nothing at all for the Agenda.
  static bool _executionIsClear(PlayQueryPlannerExecutionResult execution) {
    if (!execution.executed) return false;
    final agenda = execution.results[PlayModule.agenda.name];
    if (agenda == null) return false;
    return !(agenda.kind == PlayModuleQueryResultKind.found &&
        agenda.records.isNotEmpty);
  }

  static bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  /// FEATURE-025 — answers "what comes after this event?" with a real query.
  ///
  /// Never asserts that it consulted something it did not: when the tool is
  /// unavailable or fails, the reply says so instead of inventing a next event.
  Future<String> _nextAfterAnswer(PlayFollowUpResolution followUp) async {
    final tools = _agendaTools;
    final after = followUp.afterInstant;
    final anchor = followUp.afterTitle ?? 'esse evento';
    if (tools == null || after == null) {
      return 'Para dizer o que vem depois de $anchor eu preciso consultar a '
          'agenda, e essa consulta não está disponível agora.';
    }
    final result = await tools.execute(
      request: PlayAgendaToolRequest(
        toolId: PlayAgendaToolId.findEvent,
        windowFrom: DateTime(after.year, after.month, after.day),
        now: after,
        limit: 5,
      ),
      enabled: _capabilities.canExecuteStructuredAgendaRead,
    );
    if (result.isFailure) {
      return 'Não consegui consultar a agenda para saber o que vem depois de '
          '$anchor.';
    }
    if (!result.hasRecords) {
      return 'Depois de $anchor não encontrei mais nada na agenda.';
    }
    final record = result.records.first;
    final start = _hhmmOf(record.attributes['startIso']);
    final end = _hhmmOf(record.attributes['endIso']);
    final buffer = StringBuffer(
      'Depois de $anchor, o próximo é ${record.displayName}',
    );
    if (start != null) buffer.write(' às $start');
    if (end != null) buffer.write(' (até $end)');
    final venue = record.attributes['venue']?.trim();
    if (venue != null && venue.isNotEmpty) buffer.write(' — $venue');
    buffer.write('.');
    return buffer.toString();
  }

  static String? _hhmmOf(String? iso) {
    if (iso == null || iso.trim().isEmpty) return null;
    final parsed = DateTime.tryParse(iso.trim());
    if (parsed == null) return null;
    final h = parsed.hour.toString().padLeft(2, '0');
    final m = parsed.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  /// FASE CONVERSACIONAL — the copilots' own sentences, with PT-BR labels.
  ///
  /// The legacy body prints English headers, plan dumps, millisecond timings
  /// and, when a capability is off, the flag name itself
  /// ("Event Brain não está habilitado (canEventBrain=false)"). None of that is
  /// a sentence a DJ would say. Here each copilot contributes only what the user
  /// can act on, and a copilot that did not run contributes nothing at all.
  static List<String> _naturalHighlights({
    required PlayCommercialSummaryViewModel? commercial,
    required PlayOperationalStateViewModel? operational,
    required PlayMultimodalSummaryViewModel? multimodal,
    required PlayProposalSummaryViewModel? proposal,
    required PlayLifecycleSummaryViewModel? lifecycle,
    required PlayDailyOperationsViewModel? daily,
    required PlayPreparationViewModel? preparation,
    required PlayEventBrainViewModel? brain,
  }) {
    final out = <String>[];

    void add(String? text) {
      final trimmed = text?.trim();
      if (trimmed == null || trimmed.isEmpty) return;
      if (out.contains(trimmed)) return;
      out.add(trimmed);
    }

    void addLabelled(String label, String? value) {
      final trimmed = value?.trim();
      if (trimmed == null || trimmed.isEmpty) return;
      add('$label $trimmed');
    }

    if (brain != null && brain.enabled && !brain.empty) {
      add(brain.summary);
      if (brain.priorities.isNotEmpty) {
        addLabelled('Prioridade:', brain.priorities.first);
      }
      if (brain.conflicts.isNotEmpty) {
        addLabelled('Ponto de atenção:', brain.conflicts.first);
      }
    }

    if (preparation != null && preparation.enabled && !preparation.empty) {
      final readiness = preparation.readinessLabel?.trim();
      add(
        'Prontidão do evento: ${preparation.readinessPercent}%'
        '${readiness != null && readiness.isNotEmpty ? ' ($readiness)' : ''}.',
      );
      add(preparation.summary);
      if (preparation.issues.isNotEmpty) {
        addLabelled('Pendência:', preparation.issues.first);
      }
    }

    if (daily != null && daily.enabled && !daily.empty) {
      add(daily.executiveSummary);
      if (daily.priorities.isNotEmpty) {
        addLabelled('Prioridade do dia:', daily.priorities.first);
      }
      if (daily.nextSteps.isNotEmpty) {
        addLabelled('Próximo passo:', daily.nextSteps.first);
      }
    }

    if (lifecycle != null && lifecycle.enabled && !lifecycle.empty) {
      add(lifecycle.headline);
      addLabelled('Fase atual:', lifecycle.currentPhase);
      if (lifecycle.blockers.isNotEmpty) {
        addLabelled('Bloqueio:', lifecycle.blockers.first);
      }
    }

    if (proposal != null && proposal.enabled && !proposal.empty) {
      add(proposal.headline);
      addLabelled('Estágio do orçamento:', proposal.stageLabel);
      if (proposal.pending.isNotEmpty) {
        addLabelled('Pendência:', proposal.pending.first);
      }
    }

    if (commercial != null && commercial.enabled && !commercial.empty) {
      addLabelled('Situação comercial:', commercial.overallSituation);
      addLabelled('Próxima ação:', commercial.nextAction);
    }

    if (operational != null && operational.enabled && !operational.empty) {
      add(operational.headline);
      addLabelled('Estado operacional:', operational.overallStatus);
      addLabelled('Próximo passo sugerido:', operational.nextSuggestedStep);
    }

    if (multimodal != null && multimodal.enabled && !multimodal.empty) {
      addLabelled('Análise do material:', multimodal.overallStatus);
      if (multimodal.mainFindings.isNotEmpty) {
        addLabelled('Achado:', multimodal.mainFindings.first);
      }
    }

    return out;
  }

  /// FEATURE-023 — greeting follows the local clock.
  ///
  /// Delegates the window to the conversational layer so the pipeline and the
  /// chat screen can never disagree about when "Bom dia" becomes "Boa tarde".
  static String _greetingFor(DateTime now) =>
      '${PlaySocialReplyComposer.greetingFor(now)}!';

  static bool _isCourtesyReply(String folded) {
    return RegExp(
      r'^(ok|okay|beleza|blz|valeu|obrigado|obrigada|muito obrigado|muito obrigada|'
      r'entendi|certo|ta bom|tá bom|ta certo|perfeito|show|legal|isso|isso mesmo|'
      r'combinado|de nada|por nada)\b',
    ).hasMatch(folded);
  }

  /// C5.5 — text-level operational context detector. A turn only counts as
  /// casual when it carries NO operational-area vocabulary. This is not a
  /// greeting list: casual is the *absence* of operational context, and the
  /// vocabulary below is the same the pipeline already uses to route the
  /// operational panels (commercial, operational, multimodal, proposal,
  /// lifecycle, daily, preparation, event-brain and the tool resolver's area
  /// branches). Ambiguous operational requests keep the full pipeline.
  static bool _hasOperationalContextSignal(String folded) {
    return folded.contains('comercial') ||
        folded.contains('oportunidade') ||
        folded.contains('risco comercial') ||
        folded.contains('operacional') ||
        folded.contains('situação do evento') ||
        folded.contains('situacao do evento') ||
        folded.contains('pendência') ||
        folded.contains('pendencia') ||
        folded.contains('pendente') ||
        folded.contains('foto') ||
        folded.contains('áudio') ||
        folded.contains('audio') ||
        folded.contains('transcri') ||
        folded.contains('proposta') ||
        folded.contains('posso enviar') ||
        folded.contains('falta alguma informação') ||
        folded.contains('falta alguma informacao') ||
        folded.contains('quais riscos') ||
        folded.contains('pronto para proposta') ||
        folded.contains('checklist da proposta') ||
        folded.contains('readiness') ||
        folded.contains('como está meu evento') ||
        folded.contains('como esta meu evento') ||
        folded.contains('estamos atrasados') ||
        folded.contains('próximo passo') ||
        folded.contains('proximo passo') ||
        folded.contains('existe algum bloqueio') ||
        folded.contains('ciclo de vida') ||
        folded.contains('lifecycle') ||
        folded.contains('fase do evento') ||
        folded.contains('saúde do evento') ||
        folded.contains('saude do evento') ||
        folded.contains('como está meu dia') ||
        folded.contains('como esta meu dia') ||
        folded.contains('minha atenção') ||
        folded.contains('minha atencao') ||
        folded.contains('prioridade') ||
        folded.contains('resumo do dia') ||
        folded.contains('operações do dia') ||
        folded.contains('operacoes do dia') ||
        folded.contains('meu dia') ||
        folded.contains('meu evento está pronto') ||
        folded.contains('meu evento esta pronto') ||
        folded.contains('falta alguma coisa') ||
        folded.contains('iniciar a montagem') ||
        folded.contains('começar a montagem') ||
        folded.contains('comecar a montagem') ||
        folded.contains('ready check') ||
        folded.contains('prontidão do evento') ||
        folded.contains('prontidao do evento') ||
        folded.contains('está preparado') ||
        folded.contains('esta preparado') ||
        folded.contains('situação geral') ||
        folded.contains('situacao geral') ||
        folded.contains('o que mais preocupa hoje') ||
        folded.contains('inconsistência') ||
        folded.contains('inconsistencia') ||
        folded.contains('decisão devo tomar') ||
        folded.contains('decisao devo tomar') ||
        folded.contains('event brain') ||
        folded.contains('decision center') ||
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
        folded.contains('cross module');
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
    String? sourceText,
  }) {
    // FASE CONVERSACIONAL — the same deterministic content, said like a person.
    // Nothing extra is computed here: the blueprint, the copilots and the
    // limitation are the ones the turn already produced; only the phrasing
    // changes. Internal vocabulary (intent label, capability flags, context
    // limitations, the "no automatic action" report) stays out of the reply.
    if (_capabilities.canPlayConversationalBase) {
      return const PlayNaturalReplyComposer().compose(
        quoteSummaryBody: quoteSummaryBody,
        blueprint: blueprint,
        highlights: _naturalHighlights(
          commercial: commercial,
          operational: operational,
          multimodal: multimodal,
          proposal: proposal,
          lifecycle: lifecycle,
          daily: daily,
          preparation: preparation,
          brain: brain,
        ),
        limitation: limitation,
        capabilities: capabilities,
        sourceText: sourceText,
      );
    }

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
      PlayQuoteSummaryFound(:final projection) => _formatFoundQuoteSummary(
        projection,
      ),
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
