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
import '../../domain/play_generated_image/play_generated_image.dart';
import '../../domain/play_generated_image/play_generated_image_inbox.dart';
import '../../domain/intelligence/intelligence.dart';
import '../../domain/multimodal/multimodal.dart';
import '../../domain/daily_operations/daily_operations.dart';
import '../../domain/event_brain/event_brain.dart';
import '../../domain/event_preparation/event_preparation.dart';
import '../../domain/executive_timeline/executive_timeline.dart';
import '../../domain/play_orchestrator/play_orchestrator.dart';
import '../../domain/lifecycle/lifecycle.dart';
import '../../domain/play_quote_summary/play_quote_summary.dart';
import '../../domain/play_revenue_forecast/play_revenue_forecast.dart';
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
import '../../domain/tool_registry/play_conversational_fallback.dart';
import '../../models/assistant_intent_type.dart';
import '../../services/assistant_capabilities.dart';
import '../../services/local_assistant_intent_classifier.dart';
import '../../services/local_assistant_response_builder.dart';
import '../../services/local_mock_tool_executor.dart';
import '../../services/local_play_query_planner_executor.dart';
import '../../services/local_play_synthesis_orchestrator.dart';
import '../../services/agent_core/agent_core_gateway.dart';
import '../../domain/agent_core/agent_core.dart';
import '../../services/play_model_orchestrator.dart';
import '../../services/play_synthesis_orchestrator.dart';
import '../../../../core/formatting/brazilian_date_format.dart';
import 'play_agenda_action_handler.dart';
import 'play_field_extractor.dart';
import 'play_pipeline_result_assembler.dart';
import 'play_natural_reply_composer.dart';
import 'play_read_bundle.dart';
import 'play_reply_selector.dart';
import 'play_tool_selector.dart';
import 'play_turn_gateway.dart';
import 'play_turn_post_processor.dart';
import 'play_turn_state.dart';
import 'play_view_models.dart';

// CP-P8 — PlayPipelineResult mudou para arquivo proprio para que o
// PlayPipelineResultAssembler pudesse monta-lo sem dependencia circular.
// Re-exportado aqui para preservar quem importava o tipo por este arquivo.
import 'play_pipeline_result.dart';
export 'play_pipeline_result.dart';

/// FEATURE-003 — local conversation pipeline:
/// Classifier → Tool mock → Engine/Facade → Response text.
///
/// Never bypasses classifier/tool framework. Never writes ERP.
class PlayLocalPipeline {
  PlayLocalPipeline({
    required AssistantCapabilities capabilities,
    this._quoteSummaryPort,
    this._revenueForecastPort,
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
    this._agentCore,
    this._generatedImageInbox,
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
  final PlayRevenueForecastPort? _revenueForecastPort;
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

  /// FASE 2.5 — this surface's conversation with the shared Agent Core brain,
  /// opened from `AgentCoreGateway`. Null keeps the legacy pipeline exactly as
  /// it was (compatibility fallback); when injected, missions and command turns
  /// are answered by the reasoning loop.
  final AgentCoreConversation? _agentCore;

  /// IMG-1 — canal lateral por onde as imagens geradas no turno chegam à
  /// conversa. Opcional: sem ele, o pipeline segue exatamente como antes e
  /// nenhuma imagem é anexada (compatibilidade com quem constrói o pipeline
  /// nos testes).
  final PlayGeneratedImageInbox? _generatedImageInbox;

  /// FASE 4D — the outcome of the last Agent Core call of this surface, even
  /// when the brain did **not** own the reply. Diagnostics only: it is how a
  /// homologation/debug surface can tell "o modelo não escolheu ferramenta" from
  /// "o backend não devolveu o canal de ferramentas" instead of seeing the
  /// legacy fallback text and guessing.
  AgentRunResult? get lastAgentOutcome => _lastAgentOutcome;
  AgentRunResult? _lastAgentOutcome;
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

  /// CP-P1 — all conversation-scoped mutable state, in one place.
  ///
  /// The nine fields that used to live here (sequence counter, previous
  /// synthesis, transcript, follow-up context, positioning window, pending
  /// Agenda action, assistant turns) moved into [PlayTurnState] without any
  /// change of value, reset rule or order of access. See that class for the
  /// per-field documentation and the `FEATURE-*`/`CP-*` traces.
  final PlayTurnState _state = PlayTurnState();

  /// CP-P2 — normalization, classification and security gates of a turn.
  ///
  /// Extracted verbatim from [process]; see [PlayTurnGateway] for what it owns
  /// and, just as important, what it deliberately does not.
  late final PlayTurnGateway _gateway = PlayTurnGateway(
    capabilities: _capabilities,
    operationalMemory: _operationalMemory,
    contextMemory: _contextMemory,
    classifier: _classifier,
  );

  static const int _maxConversationTurns = 8;

  /// CP-P3 — which read tool answers a turn and the deterministic field
  /// extraction fed to the context memory. Both are pure and stateless; the
  /// code that used to live inline in this class now lives in these two.
  static const PlayToolSelector _toolSelector = PlayToolSelector();
  static const PlayFieldExtractor _fieldExtractor = PlayFieldExtractor();

  /// CP-P8 — the only place a PlayPipelineResult is shaped.
  static const PlayPipelineResultAssembler _resultAssembler =
      PlayPipelineResultAssembler();

  /// CP-P6 — the ordered FEATURE-015..022 chain of this turn.
  late final PlayTurnPostProcessor _postProcessor = PlayTurnPostProcessor(
    evidenceExplorerFacade: _playEvidenceExplorer,
    evidenceLinkCoverageFacade: _playEvidenceLinkCoverage,
    decisionBriefFacade: _playDecisionBrief,
    guidedFollowUpsFacade: _playGuidedFollowUps,
    followUpContinuityFacade: _playFollowUpContinuity,
    turnIntegrityFacade: _playTurnIntegrity,
    groundedContextPackFacade: _playGroundedContextPack,
    aiConsentFacade: _playAiConsent,
  );

  /// CP-P4 — the CP-2 speech precedence and the conversational helpers it uses.
  late final PlayReplySelector _replySelector = PlayReplySelector(
    capabilities: _capabilities,
    clock: _clock,
  );

  /// CP-P7 — the CAMADA 2 Agenda mutation flow (the grammar fields it used to
  /// own moved with it into [PlayAgendaActionHandler]).
  late final PlayAgendaActionHandler _agendaActionHandler =
      PlayAgendaActionHandler(clock: _clock);

  LocalContextMemoryFacade get contextMemory => _contextMemory;
  LocalExecutiveTimelineFacade get executiveTimeline => _executiveTimeline;
  AssistantCapabilities get capabilities => _capabilities;

  void clearContextMemory() {
    _contextMemory.clearSession(tool: 'play.clear');
    _operationalMemory.clear();
    _agentCore?.clear();
    // IMG-1 — uma imagem pendente de um turno que foi limpo nunca deve ser
    // anexada a uma mensagem posterior.
    _generatedImageInbox?.discard();
    _state.resetConversation();
  }

  /// FEATURE-023 — appends one completed turn to the conversation transcript,
  /// bounded so the prompt never grows without limit.
  void _rememberTurn({
    required String userBlock,
    required String assistantText,
  }) {
    _state.assistantTurns++;
    final reply = assistantText.trim();
    if (reply.isEmpty) return;
    _state.conversationTurns.add(
      PlayModelConversationTurn(userBlock: userBlock, assistantText: reply),
    );
    if (_state.conversationTurns.length > _maxConversationTurns) {
      _state.conversationTurns.removeRange(
        0,
        _state.conversationTurns.length - _maxConversationTurns,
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
    final result = await _processTurn(
      rawText,
      playMessageId: playMessageId,
      userMessageId: userMessageId,
      followUpAnchor: followUpAnchor,
      originState: originState,
    );
    return _preferBrainConversation(result, rawText);
  }

  /// Voz do cérebro em turnos que a camada local não soube responder.
  ///
  /// A camada determinística continua sendo a primeira: agenda, orçamentos,
  /// clientes, estoque, contratos e faturamento têm resposta local própria e
  /// nunca passam por aqui — o que ela devolve já tem conteúdo e é mantido.
  ///
  /// Quando o resultado local é só o texto de "não entendi" (nenhuma
  /// capacidade respondeu), o modelo já respondeu NAQUELE turno e a resposta
  /// dele é uma conversa de verdade: essa é a que o dono da empresa deve ver.
  /// Antes disso, o DJ PRO AI ignorava o que o cérebro tinha acabado de dizer e
  /// despejava uma frase de catálogo — o "chatbot básico" que voltava a cada
  /// pergunta fora do script.
  PlayPipelineResult _preferBrainConversation(
    PlayPipelineResult result,
    String userText,
  ) {
    final outcome = _lastAgentOutcome;
    if (outcome == null) return result;
    final localReply = result.replyText;
    if (!PlayConversationalFallback.isFallback(localReply) &&
        !PlayConversationalFallback.isIntroduction(localReply)) {
      return result;
    }
    final reply = outcome.replyText.trim();
    if (reply.isEmpty) return result;
    if (PlayConversationalFallback.isFallback(reply)) return result;
    if (PlayConversationalFallback.isIntroduction(reply)) return result;
    if (outcome.stopReason == AgentStopReason.error) return result;
    return _agentCoreReply(
      agentResult: outcome,
      correlationId: result.correlationId,
      userText: userText,
    );
  }

  Future<PlayPipelineResult> _processTurn(
    String rawText, {
    String? playMessageId,
    String? userMessageId,
    PlayFollowUpAnchor? followUpAnchor,
    PlayFollowUpOriginState? originState,
  }) async {
    final now = _clock().toUtc();
    _state.seq++;
    final correlationId = 'play-${_state.seq}-${now.millisecondsSinceEpoch}';
    final evidenceMessageId = playMessageId ?? 'p-auto-${_state.seq}';

    // FASE 2.5 / FASE 4C — the Agent Core is the brain. PLAY only asks the
    // shared conversation whether the brain's outcome owns this reply: a write,
    // a confirmation, a missing slot, a refusal and **any turn the reasoner
    // answered by operating the ERP** (a single read included) are answered by
    // the brain. Only a turn with no tool call — pure conversation — keeps the
    // legacy path, which is preserved untouched as the controlled fallback.
    final agentBridge = _agentCore;
    if (agentBridge != null) {
      final agentResult = await agentBridge.run(
        rawText,
        correlationId: correlationId,
      );
      // FASE 4D — keep the outcome for diagnostic surfaces BEFORE the ownership
      // decision, so a turn the brain could not own still leaves evidence.
      _lastAgentOutcome = agentResult;
      if (agentBridge.ownsReply(agentResult)) {
        return _agentCoreReply(
          agentResult: agentResult,
          correlationId: correlationId,
          userText: rawText,
        );
      }

      // IMG-1 — o Agent Core rodou, mas a resposta deste turno pertence a outra
      // camada. Se uma imagem foi gerada aqui e não vai ser anexada agora (a
      // retirada acontece só em `_agentCoreReply`), ela ficaria pendente na
      // caixa e apareceria colada na mensagem de um turno POSTERIOR — uma
      // imagem de outro pedido, no lugar errado. Descartar aqui é a garantia de
      // que uma imagem só existe na mensagem do turno que a produziu.
      _generatedImageInbox?.discard();
    }

    // CAMADA 2 — DJ PRO AI AÇÃO. An explicit Agenda mutation is resolved here,
    // before any read/casual routing: it must never be answered by the
    // conversational fallback ("Quer que eu consulte algo no OPPER PRO?").
    final agendaActionTurn = await _agendaActionHandler.handleTurn(
      PlayAgendaActionTurnInput(
        rawText: rawText,
        correlationId: correlationId,
        port: _agendaActions,
        enabled: _capabilities.canExecuteCreateEvent,
        state: _state,
      ),
    );
    if (agendaActionTurn != null) {
      // CP-P7 — the handler decides the answer; shaping it into the result
      // stays here, next to PlayPipelineResult.
      return _agendaActionResult(
        replyText: agendaActionTurn.replyText,
        correlationId: correlationId,
        userText: rawText,
        altersErp: agendaActionTurn.altersErp,
        executes: agendaActionTurn.executes,
      );
    }

    // CP-P2 — normalization, classification and the security gates live in
    // [PlayTurnGateway]. It runs after the Agenda action gate above and before
    // any read/casual routing, exactly in the position the extracted code used
    // to occupy.
    final gatewayDecision = _gateway.resolve(
      rawText: rawText,
      correlationId: correlationId,
      now: now,
    );
    if (gatewayDecision.isBlocked) {
      return _earlyReply(
        replyText: gatewayDecision.blockedReplyText!,
        intentType: gatewayDecision.primary.type,
        toolId: '',
        correlationId: correlationId,
      );
    }
    final turnText = gatewayDecision.turnText;
    final primary = gatewayDecision.primary;
    final isReadQuote = gatewayDecision.isReadQuote;
    final resetOperationalMemory = gatewayDecision.resetOperationalMemory;

    // FEATURE-024 — an anaphoric follow-up ("qual é o primeiro?", "que horas
    // termina?", "onde é o aniversário?") is answered deterministically from the
    // records the previous turn really presented. The turn keeps flowing through
    // the normal pipeline (model + C4 + context memory); only the item the
    // conversation settled on is recorded here so the next follow-up keeps the
    // thread. A new question is never intercepted.
    final followUp = const PlayFollowUpResolver().resolve(
      rawText,
      _state.followUpContext,
    );
    final followUpReferenced = followUp?.referencedIndex;
    if (followUpReferenced != null && _state.followUpContext != null) {
      _state.followUpContext = _state.followUpContext!.withLastReferenced(
        followUpReferenced,
      );
    }

    // FEATURE-025 — "o que vem depois desse evento?" needs a real query past the
    // referenced event; the presented page has no such information.
    if (followUp != null &&
        followUp.kind == PlayFollowUpKind.nextAfter &&
        _state.followUpContext != null) {
      final answer = await _nextAfterAnswer(followUp);
      _state.followUpContext = _state.followUpContext!.withResolvedAnswer(
        answer,
      );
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
      toolId = _toolSelector.select(type: primary.type, raw: turnText);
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

    Map<String, Object?> fields = _fieldExtractor.extract(turnText);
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

    // CP-6 — "faturamento previsto" is a DETERMINISTIC consolidation, not a
    // read the model paraphrases: the number the owner asked for is the sum of
    // the signed contracts' values by event date, and a model rewriting it could
    // only blur it. The turn is therefore answered here, before the planner, the
    // model, the synthesis and the copilots — the same way an Agenda mutation is
    // settled before any read routing.
    //
    // The port is only consulted when the composition root wired it; without it
    // the turn keeps whatever the assistant answered before (the "not connected
    // yet" note), which is the honest fallback.
    // The phrase is read from the turn's own text, not from the
    // context-memory-enriched one: enrichment carries previous turns forward,
    // and a follow-up should not be turned into a forecast question by wording
    // the user did not say this time. The period still comes from the resolved
    // date layer.
    final forecastRequest = const PlayRevenueForecastResolver().resolve(
      turnText,
      dateResolution: dateResolutionObj,
    );
    if (forecastRequest != null && _revenueForecastPort != null) {
      final forecast = await _answerRevenueForecast(
        request: forecastRequest,
        intentType: primary.type,
        correlationId: correlationId,
        userText: rawText,
      );
      if (forecast != null) return forecast;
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
                id: 'play-casual-${_state.seq}',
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
          history: List.unmodifiable(_state.conversationTurns),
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
          previousResponse: _state.lastSynthesisResponse,
          followUpContext: _state.followUpContext,
        );
        if (input.kind != PlaySynthesisKind.unsupported) {
          synthesisHandoff = _playSynthesis.synthesize(input);
          _state.lastSynthesisResponse = synthesisHandoff.response;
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

    /// CP-P5 — module reads of this turn, bound once (see
    /// [PlayReadBundle]). Timeline/cross-insights read `effectiveText`;
    /// the individual module blocks read `rawText`.
    final readBundle = PlayReadBundle(
      lifecycle: _lifecycle,
      preparation: _preparation,
      daily: _daily,
      brain: _brain,
      proposal: _proposal,
      commercial: _commercial,
      intelligence: _intelligence,
      executiveTimeline: _executiveTimeline,
      crossModuleInsights: _crossModuleInsights,
      proposedFields: fields,
      sessionId: correlationId,
      tool: toolId,
    );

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
        final life = readBundle.analyzeLifecycle(
          effectiveText,
          enrichFromUpstream: true,
        );
        final prep = readBundle.analyzePreparation(
          effectiveText,
          enrichFromUpstream: false,
        );
        final day = readBundle.analyzeDaily(
          effectiveText,
          enrichFromUpstream: false,
        );
        final br = readBundle.analyzeBrain(
          effectiveText,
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
        final tl = readBundle.buildTimeline(
          lifecycle: life.snapshot,
          preparation: prep.snapshot,
          daily: day.snapshot,
          brain: br.snapshot,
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
        final life = readBundle.analyzeLifecycle(
          effectiveText,
          enrichFromUpstream: true,
        );
        final prep = readBundle.analyzePreparation(
          effectiveText,
          enrichFromUpstream: false,
        );
        final day = readBundle.analyzeDaily(
          effectiveText,
          enrichFromUpstream: false,
        );
        final br = readBundle.analyzeBrain(
          effectiveText,
          enrichFromUpstream: false,
        );
        final prop = readBundle.analyzeProposal(
          effectiveText,
          enrichFromUpstream: false,
        );
        final com = readBundle.runCommercial(rawText);
        final tl = readBundle.buildTimeline(
          lifecycle: life.snapshot,
          preparation: prep.snapshot,
          daily: day.snapshot,
          brain: br.snapshot,
        );
        final cmi = readBundle.buildCrossModuleInsights(
          lifecycle: life.snapshot,
          preparation: prep.snapshot,
          daily: day.snapshot,
          brain: br.snapshot,
          commercial: com.snapshot,
          proposal: prop.snapshot,
          executiveTimeline: tl?.timeline,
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
        final handoff = readBundle.runCommercial(rawText);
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
        final handoff = readBundle.runIntelligence(rawText);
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
        final handoff = readBundle.analyzeProposal(
          rawText,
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
        final handoff = readBundle.analyzeLifecycle(
          rawText,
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
        final handoff = readBundle.analyzeDaily(
          rawText,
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
        final handoff = readBundle.analyzePreparation(
          rawText,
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
        final handoff = readBundle.analyzeBrain(
          rawText,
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
    // CP-P4 — the CP-2 speech precedence (model → social → synthesis → casual →
    // structured) lives in [PlayReplySelector]; it runs here, in the exact
    // position the inline chain used to occupy. The structured composer stays
    // in this class and is reached lazily through the callback.
    final reply = _replySelector.select(
      modelReplyText: modelReplyText,
      socialIntent: socialIntent,
      synthesisHandoff: synthesisHandoff,
      isCasualTurn: isCasualTurn,
      folded: folded,
      state: _state,
      composeStructured: () => _composeReply(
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
      ),
    );

    // FEATURE-015..022 — the ordered post-processing chain lives in
    // [PlayTurnPostProcessor]; it runs here, in the exact position and order
    // the inline chain used to occupy.
    final postProcessing = _postProcessor.process(
      PlayTurnPostProcessingInput(
        evidenceMessageId: evidenceMessageId,
        blueprint: responseBlueprint,
        correlationId: correlationId,
        isReadQuote: isReadQuote,
        toolReferences: toolReferences,
        followUpAnchor: followUpAnchor,
        originState: originState,
        userMessageId: userMessageId,
        compositionResult: responseHandoff.result,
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
        turnSeq: _state.seq,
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
      _state.followUpContext = PlayFollowUpContext.fromExecution(
        queryPlannerExecution,
      );
      // CP-2 — remember the window this turn presented and whether it was
      // empty, so a positioning turn can cite it honestly.
      _state.lastWindowLabel = queryPlannerExecution.plan.dateLabel;
      _state.lastWindowFrom = queryPlannerExecution.plan.dateFrom;
      _state.lastWindowClear = _executionIsClear(queryPlannerExecution);
    }

    return _resultAssembler.forTurn(
      replyText: reply,
      intentType: primary.type,
      toolId: toolId,
      correlationId: correlationId,
      confidenceScore: primary.confidence.score,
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
      postProcessing: postProcessing,
      modelSelection: modelSelection,
      modelReplyUsed: modelReplyText != null,
      recommendations: recommendations,
      insights: insights,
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
    return _resultAssembler.forAgendaAction(
      replyText: replyText,
      correlationId: correlationId,
      operationalMemory: operationalMemoryVm,
      altersErp: altersErp,
      executes: executes,
    );
  }

  /// FASE 2.1 — deterministic result for a turn the Agent Core owned.
  ///
  /// The reply comes from the reasoning loop; the intent/tool are the ones the
  /// agent actually decided, so a read mission is not reported as a write.
  PlayPipelineResult _agentCoreReply({
    required AgentRunResult agentResult,
    required String correlationId,
    required String userText,
  }) {
    _rememberTurn(
      userBlock: 'Pergunta do usuário: $userText',
      assistantText: agentResult.replyText,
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
    // IMG-1 — retira as imagens geradas neste turno. `take()` limpa a caixa,
    // então a mesma imagem nunca é anexada a duas mensagens.
    final generatedImages =
        _generatedImageInbox?.take() ?? const <PlayGeneratedImage>[];
    return _resultAssembler.forAgentCoreTurn(
      replyText: agentResult.replyText,
      correlationId: correlationId,
      intentType: _agentIntentType(agentResult),
      toolId: agentResult.calledTools.isEmpty
          ? ''
          : agentResult.calledTools.last,
      operationalMemory: operationalMemoryVm,
      altersErp: agentResult.altersErp,
      executes: agentResult.executes,
      generatedImages: generatedImages,
      diagnostics: agentResult.diagnostics,
    );
  }

  /// Maps the agent's own decision onto the intent vocabulary the rest of the
  /// app already speaks. A write keeps its wire name; a read mission is labelled
  /// by the modules it touched, never invented.
  static AssistantIntentType _agentIntentType(AgentRunResult result) {
    final intent = result.intent;
    if (intent == 'create_event') return AssistantIntentType.createEvent;
    final tools = result.calledTools;
    if (tools.contains('check_event_contract') ||
        tools.contains('search_contracts') ||
        tools.contains('get_contract')) {
      return AssistantIntentType.contractRead;
    }
    if (tools.contains('check_equipment_availability') ||
        tools.contains('list_quote_equipment') ||
        tools.contains('query_inventory')) {
      return AssistantIntentType.equipmentRead;
    }
    if (tools.contains('search_client')) {
      return AssistantIntentType.searchClient;
    }
    if (tools.contains('find_quote') ||
        tools.contains('search_quotes') ||
        tools.contains('get_quote')) {
      return AssistantIntentType.quoteStatusRead;
    }
    if (tools.contains('check_availability')) {
      return AssistantIntentType.checkAvailability;
    }
    if (tools.contains('query_agenda')) {
      return AssistantIntentType.checkSchedule;
    }
    return AssistantIntentType.unknown;
  }

  /// CP-6 — deterministic "faturamento previsto" answer.
  ///
  /// Read-only. When the phrase carries no period, no window is invented: the
  /// assistant asks for it. When the ERP read fails, the failure is admitted —
  /// it never becomes a reassuring "R$ 0,00".
  Future<PlayPipelineResult?> _answerRevenueForecast({
    required PlayRevenueForecastRequest request,
    required AssistantIntentType intentType,
    required String correlationId,
    required String userText,
  }) async {
    final port = _revenueForecastPort;
    if (port == null) return null;

    late final PlayRevenueForecastResult result;
    try {
      if (!request.hasPeriod) {
        result = const PlayRevenueForecastMissingPeriod();
      } else {
        result = await port.forecastSignedContracts(
          periodFrom: request.periodFrom!,
          periodTo: request.periodTo!,
          capabilities: _capabilities,
        );
      }
    } catch (_) {
      result = const PlayRevenueForecastInternalFallback();
    }

    return _earlyReply(
      replyText: PlayRevenueForecastPhraser.phrase(result),
      intentType: intentType,
      toolId: '',
      correlationId: correlationId,
      userText: userText,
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
    return _resultAssembler.forEarlyReply(
      replyText: replyText,
      intentType: intentType,
      toolId: toolId,
      correlationId: correlationId,
      operationalMemory: operationalMemoryVm,
    );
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

  PlayContext _playContextForFoundQuote(PlayQuoteSummaryProjection projection) {
    final summaries = <String>[
      'Resumo do orçamento ${projection.publicNumber}',
      if ((projection.clientName ?? '').trim().isNotEmpty)
        'Cliente: ${projection.clientName!.trim()}',
      'Status: ${projection.statusLabelPt}',
    ];
    return PlayContext(summaries: List.unmodifiable(summaries));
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
