import '../models/assistant_integration_mode.dart';

/// Locally configurable capability flags for the assistant planner/consultant.
///
/// Separates **planning** (may describe a step) from **execution** (may invoke
/// a registered read/write executor for the current configuration).
///
/// Important:
/// - `canExecuteClientSearch` / `canExecuteScheduleRead` /
///   `canExecuteAvailabilityRead` mean only that a **read executor may be
///   invoked** when a matching gateway is registered.
/// - They do **not** mean ERP database access, productive data, or a trusted
///   operational source. Trust/environment is [integrationMode] +
///   `AssistantModuleDataSource` on each result.
class AssistantCapabilities {
  const AssistantCapabilities({
    this.integrationMode = AssistantIntegrationMode.none,
    this.canPlanCreateEvent = true,
    this.canPlanCreateQuote = true,
    this.canPlanCheckSchedule = true,
    this.canPlanCheckAvailability = true,
    this.canPlanSearchClient = true,
    this.canPlanLookupQuote = false,
    this.canPlanSearchInventory = false,
    this.canPlanSearchTeam = false,
    this.canPlanStructuredQuoteRead = false,
    this.canPlanQuoteInsights = false,
    this.canPlanSmartActions = false,
    this.canPlanSafeConfirmation = false,
    this.canPlanTransactionExecution = false,
    this.canPlanAuditTrail = false,
    this.canPlanWorkflow = false,
    this.canPlanBusinessWorkflow = false,
    this.canExecuteCreateEvent = false,
    this.canExecuteCreateQuote = false,
    // IMG-1 — geração de imagem no chat. Não é escrita no ERP (ver a nota em
    // [anyWriteExecutionEnabled]), por isso tem um switch próprio e vive na
    // camada de imagem, não na de operações do ERP.
    this.canExecuteGenerateImage = false,
    this.canExecuteCreateClient = false,
    this.canExecuteUpdateClient = false,
    this.canExecuteUpdateEquipment = false,
    this.canExecuteScheduleRead = false,
    this.canExecuteAvailabilityRead = false,
    this.canExecuteClientSearch = false,
    this.canExecuteLookupQuote = false,
    this.canExecuteSearchInventory = false,
    this.canExecuteSearchTeam = false,
    this.canExecuteStructuredQuoteRead = false,
    this.canExecuteStructuredClientRead = false,
    this.canExecuteStructuredAgendaRead = false,
    this.canExecuteStructuredEquipmentRead = false,
    this.canExecuteStructuredContractRead = false,
    this.canExecuteStructuredOperationalLotRead = false,
    this.canExecuteStructuredVehicleRead = false,
    this.canExecuteStructuredCatalogRead = false,
    this.canExecuteQuoteInsights = false,
    this.canExecuteSmartActions = false,
    this.canExecuteSafeConfirmation = false,
    this.canExecuteTransactionExecution = false,
    this.canExecuteAuditTrail = false,
    this.canExecuteWorkflow = false,
    this.canExecuteBusinessWorkflow = false,
    this.canUseOCR = false,
    this.canUseSpeech = false,
    this.canUseVision = false,
    this.canUseLLM = false,
    this.canUseMultimodalInput = false,
    this.canUseContextEngine = false,
    this.canUseGatewayIntelligence = false,
    this.canUseBusinessReasoning = false,
    this.canUsePersistentMemory = false,
    this.canUseModelProvider = false,
    this.canUseVisionEngine = false,
    this.canUseVoiceEngine = false,
    this.canUseToolFramework = false,
    this.canOperationalRecommendations = false,
    this.canOperationalInsights = false,
    this.canOperationalIntelligence = false,
    this.canCommercialCopilot = false,
    this.canMultimodalIntelligence = false,
    this.canProposalCopilot = false,
    this.canEventLifecycle = false,
    this.canDailyOperations = false,
    this.canEventPreparation = false,
    this.canEventBrain = false,
    this.canPlayOrchestrator = false,
    this.canPlayOrchestratorDebug = false,
    this.canPlayDateResolution = false,
    this.canPlayQueryPlanner = false,
    this.canPlayQueryPlannerDebug = false,
    this.canPlaySynthesis = false,
    this.canPlaySynthesisDebug = false,
    this.canContextMemory = false,
    this.canContextMemoryDebug = false,
    this.canExecutiveTimeline = false,
    this.canExecutiveTimelineDebug = false,
    this.canCrossModuleInsights = false,
    this.canCrossModuleInsightsDebug = false,
    this.canPlayResponseBuilder = false,
    this.canPlayResponseBuilderDebug = false,
    this.canPlayEvidenceExplorer = false,
    this.canPlayEvidenceExplorerDebug = false,
    this.canPlayDecisionBrief = false,
    this.canPlayDecisionBriefDebug = false,
    this.canPlayGuidedFollowUps = false,
    this.canPlayGuidedFollowUpsDebug = false,
    this.canPlayFollowUpContinuity = false,
    this.canPlayFollowUpContinuityDebug = false,
    this.canPlayEvidenceLinkCoverage = false,
    this.canPlayEvidenceLinkCoverageDebug = false,
    this.canPlayTurnIntegrity = false,
    this.canPlayTurnIntegrityDebug = false,
    this.canPlayGroundedContextPack = false,
    this.canPlayGroundedContextPackDebug = false,
    this.canPlayAiConsent = false,
    this.canPlayAiConsentDebug = false,
    this.canPlayConsentedRequestEnvelope = false,
    this.canPlayConsentedRequestEnvelopeDebug = false,
    this.canPlayAuthorizedLocalModelExecution = false,
    this.canPlayAuthorizedLocalModelExecutionDebug = false,
    this.canPlayModelOutputIntegrity = false,
    this.canPlayModelOutputIntegrityDebug = false,
    this.canPlayLocalPhotoAttach = false,
    this.canPlayLocalSpeechInput = false,
    this.canPlayModelContext = false,
    this.canPlayModelContextDebug = false,
    this.canPlayOperationalConversationMemory = false,
    this.canPlayDiagnosticSurfaces = false,
    this.canPlayConversationalBase = false,
  });

  /// Trust/environment level. ERP mode is reserved for a future approved adapter.
  final AssistantIntegrationMode integrationMode;

  // --- Planning ---
  final bool canPlanCreateEvent;
  final bool canPlanCreateQuote;
  final bool canPlanCheckSchedule;
  final bool canPlanCheckAvailability;
  final bool canPlanSearchClient;
  final bool canPlanLookupQuote;
  final bool canPlanSearchInventory;
  final bool canPlanSearchTeam;
  final bool canPlanStructuredQuoteRead;
  final bool canPlanQuoteInsights;
  final bool canPlanSmartActions;
  final bool canPlanSafeConfirmation;
  final bool canPlanTransactionExecution;
  final bool canPlanAuditTrail;
  final bool canPlanWorkflow;
  final bool canPlanBusinessWorkflow;

  // --- Execution (writes always false by default; reads opt-in) ---
  final bool canExecuteCreateEvent;
  final bool canExecuteCreateQuote;

  /// IMG-1 — geração de imagem (provedor pago) no chat do DJ PRO AI.
  ///
  /// Deliberadamente fora de [anyWriteExecutionEnabled]: nada no ERP muda, e
  /// tratá-la como escrita faria a UI anunciar uma alteração operacional que
  /// não existe. O que ela exige é confirmação explícita de **custo**, feita
  /// pelo Write Guard (prepare → confirmar → executar).
  final bool canExecuteGenerateImage;

  /// FASE 3 — operational writes gated per operation. Default false: the
  /// assistant never writes these modules unless a surface turns the switch on.
  /// Every execution still requires confirmation and a read-back verification.
  final bool canExecuteCreateClient;
  final bool canExecuteUpdateClient;
  final bool canExecuteUpdateEquipment;
  final bool canExecuteScheduleRead;
  final bool canExecuteAvailabilityRead;
  final bool canExecuteClientSearch;
  final bool canExecuteLookupQuote;
  final bool canExecuteSearchInventory;
  final bool canExecuteSearchTeam;
  final bool canExecuteStructuredQuoteRead;
  final bool canExecuteStructuredClientRead;
  final bool canExecuteStructuredAgendaRead;
  final bool canExecuteStructuredEquipmentRead;

  /// CP-4 — read-only structured Contratos reads.
  ///
  /// Gates the contract read adapter, the planner step and the contract summary
  /// port. There is deliberately no write counterpart: the assistant never
  /// creates, edits, approves, cancels or alters a contract, so no flag exists
  /// to turn such an action on.
  final bool canExecuteStructuredContractRead;

  /// CP-5 — read-only structured Operações (lotes operacionais) reads.
  ///
  /// Gates the operational-lot read adapter and the planner step. There is
  /// deliberately no write counterpart: the assistant never creates a lot,
  /// advances its operational status, registers a movement nor closes a
  /// checklist from the conversation.
  final bool canExecuteStructuredOperationalLotRead;

  /// CP-5 — read-only structured Logística (frota) reads.
  ///
  /// Gates the vehicle read adapter and the planner step. There is deliberately
  /// no write counterpart: the assistant never registers a vehicle, changes its
  /// status nor assigns it to a quote.
  final bool canExecuteStructuredVehicleRead;

  /// OMO-1 — read-only structured Catálogo reads (itens e pacotes).
  ///
  /// Gates the catalog read adapter and the `search_catalog` tool. There is no
  /// write counterpart: the assistant reads commercial prices but never
  /// registers, edits or deletes a catalog item.
  final bool canExecuteStructuredCatalogRead;

  final bool canExecuteQuoteInsights;
  final bool canExecuteSmartActions;
  final bool canExecuteSafeConfirmation;
  final bool canExecuteTransactionExecution;
  final bool canExecuteAuditTrail;
  final bool canExecuteWorkflow;
  final bool canExecuteBusinessWorkflow;

  final bool canUseOCR;
  final bool canUseSpeech;
  final bool canUseVision;
  final bool canUseLLM;

  /// Opt-in multimodal intake pipeline (AI-020) before interpretation.
  final bool canUseMultimodalInput;

  /// Opt-in conversational Context Engine (AI-021) — in-memory only.
  final bool canUseContextEngine;

  /// Opt-in Gateway Intelligence discovery (AI-022) — no LLM/HTTP.
  final bool canUseGatewayIntelligence;

  /// Opt-in Business Reasoning rules engine (AI-023) — no LLM/NLP/HTTP.
  final bool canUseBusinessReasoning;

  /// Opt-in Persistent Memory Engine (AI-024) — in-memory operational memory.
  final bool canUsePersistentMemory;

  /// Opt-in Model Provider abstraction (AI-025) — no vendor SDKs / HTTP.
  final bool canUseModelProvider;

  /// Opt-in Vision Engine (AI-026) — structured facts only, no real OCR/vendors.
  final bool canUseVisionEngine;

  /// Opt-in Voice Engine (AI-027) — structured audio facts, no real STT/TTS.
  final bool canUseVoiceEngine;

  /// Opt-in Tool Calling Framework (AI-028) — mock tools only, no real side effects.
  final bool canUseToolFramework;

  // --- PLAY Intelligence Foundation (FEATURE-001…014 + INT-033/034/035) ---
  /// Operational Recommendations (INT-033) — used by PLAY panels.
  final bool canOperationalRecommendations;

  /// Operational Insights (INT-034) — used by PLAY panels.
  final bool canOperationalInsights;

  /// Operational Intelligence (INT-035) — used by PLAY pipeline.
  final bool canOperationalIntelligence;

  /// Commercial Copilot (FEATURE-001).
  final bool canCommercialCopilot;

  /// Multimodal Intelligence (FEATURE-002).
  final bool canMultimodalIntelligence;

  /// Proposal Copilot (FEATURE-004).
  final bool canProposalCopilot;

  /// Event Lifecycle Copilot (FEATURE-005).
  final bool canEventLifecycle;

  /// Daily Operations Copilot (FEATURE-006).
  final bool canDailyOperations;

  /// Event Preparation Copilot (FEATURE-008).
  final bool canEventPreparation;

  /// Event Brain (FEATURE-009).
  final bool canEventBrain;

  /// PLAY Session Orchestrator (FEATURE-010).
  final bool canPlayOrchestrator;

  /// PLAY Orchestrator debug panel.
  final bool canPlayOrchestratorDebug;

  /// PLAY date resolution (AI Orchestrator C1) — resolves date windows from
  /// natural language input into concrete `dateFrom`/`dateTo` fields.
  final bool canPlayDateResolution;

  /// PLAY Query Planner (AI Orchestrator C3) — deterministic read planning.
  final bool canPlayQueryPlanner;

  /// PLAY Query Planner debug panel.
  final bool canPlayQueryPlannerDebug;

  /// PLAY Synthesis (AI Orchestrator C4) — natural, evidence-based reply.
  final bool canPlaySynthesis;

  /// PLAY Synthesis debug panel.
  final bool canPlaySynthesisDebug;

  /// Context Memory (FEATURE-011).
  final bool canContextMemory;

  /// Context Memory debug panel.
  final bool canContextMemoryDebug;

  /// Executive Timeline (FEATURE-012).
  final bool canExecutiveTimeline;

  /// Executive Timeline debug panel.
  final bool canExecutiveTimelineDebug;

  /// Cross Module Insights (FEATURE-013).
  final bool canCrossModuleInsights;

  /// Cross Module Insights debug panel.
  final bool canCrossModuleInsightsDebug;

  /// PLAY Response Builder (FEATURE-014).
  final bool canPlayResponseBuilder;

  /// PLAY Response Builder debug panel.
  final bool canPlayResponseBuilderDebug;

  /// PLAY Evidence Explorer (FEATURE-015).
  final bool canPlayEvidenceExplorer;

  /// PLAY Evidence Explorer debug panel.
  final bool canPlayEvidenceExplorerDebug;

  /// PLAY Decision Brief (FEATURE-016).
  final bool canPlayDecisionBrief;

  /// PLAY Decision Brief debug panel.
  final bool canPlayDecisionBriefDebug;

  /// FEATURE-017 — Guided Follow-ups chips (read-only; fill composer only).
  final bool canPlayGuidedFollowUps;

  /// FEATURE-017 — debug panel for Guided Follow-ups.
  final bool canPlayGuidedFollowUpsDebug;

  /// FEATURE-018 — Follow-up Continuity (ephemeral causal bridge).
  final bool canPlayFollowUpContinuity;

  /// FEATURE-018 — debug panel for Follow-up Continuity.
  final bool canPlayFollowUpContinuityDebug;

  /// FEATURE-019 — Evidence Link Coverage (tool references → safe source links).
  final bool canPlayEvidenceLinkCoverage;

  /// FEATURE-019 — debug panel for Evidence Link Coverage.
  final bool canPlayEvidenceLinkCoverageDebug;

  /// FEATURE-020 — Turn Integrity (structural post-pipeline check).
  final bool canPlayTurnIntegrity;

  /// FEATURE-020 — debug panel for Turn Integrity.
  final bool canPlayTurnIntegrityDebug;

  /// FEATURE-021 — Grounded Context Pack (local untrusted pack; no transmission).
  final bool canPlayGroundedContextPack;

  /// FEATURE-021 — debug panel for Grounded Context Pack (no full text).
  final bool canPlayGroundedContextPackDebug;

  /// FEATURE-022 — AI Disclosure & Consent Gate (local; no transmission).
  final bool canPlayAiConsent;

  /// FEATURE-022 — debug panel for AI consent (opaque ids only).
  final bool canPlayAiConsentDebug;

  /// FEATURE-023 — Consented Request Envelope (local; no transmission).
  final bool canPlayConsentedRequestEnvelope;

  /// FEATURE-023 — debug panel for consented request (opaque ids only).
  final bool canPlayConsentedRequestEnvelopeDebug;

  /// FEATURE-024 — authorized local model execution (explicit gesture only).
  final bool canPlayAuthorizedLocalModelExecution;

  /// FEATURE-024 — authorized local execution debug panel.
  final bool canPlayAuthorizedLocalModelExecutionDebug;

  /// FEATURE-025 — model output integrity gate.
  final bool canPlayModelOutputIntegrity;

  /// FEATURE-025 — integrity debug panel.
  final bool canPlayModelOutputIntegrityDebug;

  /// RC-MM-PHOTO-001 — local JPG/PNG attach + thumbnail (no OCR / no transmit).
  final bool canPlayLocalPhotoAttach;

  /// RC-MM-VOICE-001 — local on-device speech → editable composer (macOS).
  final bool canPlayLocalSpeechInput;

  /// C5.3 — context-aware LLM orchestration (AI Orchestrator bridge).
  /// Default false: the PLAY visual pipeline never uses it.
  final bool canPlayModelContext;

  /// C5.3 — debug surface for context selection (opaque counts only).
  final bool canPlayModelContextDebug;

  /// C5.10 — operational conversational memory (deterministic, session-only).
  ///
  /// Enables short-turn resolution (authorization, confirmation, temporal and
  /// entity continuity, explicit correction). Default false: without it the
  /// pipeline behaves exactly as before this checkpoint.
  final bool canPlayOperationalConversationMemory;

  /// C5.5 — diagnostic surfaces in the PLAY conversation.
  ///
  /// Default false: the normal conversation is a single chat screen without
  /// confidence badges, evidence/brief/traceability panels, AI-consent review
  /// or debug cards. Components remain available for tests when explicitly
  /// enabled. Never affects the pipeline — facades keep producing structured
  /// results (observability preserved) even when the UI hides them.
  final bool canPlayDiagnosticSurfaces;

  /// FASE CONVERSACIONAL — the assistant talks like a person.
  ///
  /// Enables the conversational layer of the PLAY pipeline:
  ///
  /// * social turns ("oi", "valeu", "quem é você?") are answered locally and
  ///   never reach the ERP planner as an unidentified intention;
  /// * the deterministic fallback replies are phrased naturally, without
  ///   internal vocabulary ("Interpretei como…", capability flags, context
  ///   limitations) and without re-presenting the assistant every turn.
  ///
  /// Default false: without it the pipeline composes exactly as before this
  /// checkpoint. Structured results (blueprint, limitations, copilots) keep
  /// being produced — only the user-facing phrasing changes.
  final bool canPlayConversationalBase;

  /// Default: planning on for core intents, no read/write executors.
  factory AssistantCapabilities.localDefaults() =>
      const AssistantCapabilities();

  /// In-memory demo/test profile: read executors for client/agenda only.
  ///
  /// Writes remain false. [integrationMode] is [AssistantIntegrationMode.inMemory].
  factory AssistantCapabilities.localReadIntegration() =>
      const AssistantCapabilities(
        integrationMode: AssistantIntegrationMode.inMemory,
        canExecuteScheduleRead: true,
        canExecuteAvailabilityRead: true,
        canExecuteClientSearch: true,
      );

  /// Structured ERP quote reads (AI-008) — still no writes.
  factory AssistantCapabilities.localStructuredQuoteRead() =>
      const AssistantCapabilities(
        integrationMode: AssistantIntegrationMode.erp,
        canPlanStructuredQuoteRead: true,
        canExecuteStructuredQuoteRead: true,
      );

  /// CP-4 — structured ERP contract reads only. No writes exist to enable.
  factory AssistantCapabilities.localStructuredContractRead() =>
      const AssistantCapabilities(
        integrationMode: AssistantIntegrationMode.erp,
        canExecuteStructuredContractRead: true,
      );

  /// CP-5 — structured ERP Operações (lotes) reads only. No writes exist.
  factory AssistantCapabilities.localStructuredOperationalLotRead() =>
      const AssistantCapabilities(
        integrationMode: AssistantIntegrationMode.erp,
        canExecuteStructuredOperationalLotRead: true,
      );

  /// CP-5 — structured ERP Logística (frota) reads only. No writes exist.
  factory AssistantCapabilities.localStructuredVehicleRead() =>
      const AssistantCapabilities(
        integrationMode: AssistantIntegrationMode.erp,
        canExecuteStructuredVehicleRead: true,
      );

  /// OMO-1 — structured ERP Catálogo reads only. No writes exist to enable.
  factory AssistantCapabilities.localStructuredCatalogRead() =>
      const AssistantCapabilities(
        integrationMode: AssistantIntegrationMode.erp,
        canExecuteStructuredCatalogRead: true,
      );

  /// Quote insights (AI-011) + structured reads for conversational compat.
  factory AssistantCapabilities.localQuoteInsights() =>
      const AssistantCapabilities(
        integrationMode: AssistantIntegrationMode.erp,
        canPlanStructuredQuoteRead: true,
        canExecuteStructuredQuoteRead: true,
        canPlanQuoteInsights: true,
        canExecuteQuoteInsights: true,
      );

  /// Smart actions (AI-012) + insights/reads for cross-pipeline compat tests.
  factory AssistantCapabilities.localSmartActions() =>
      const AssistantCapabilities(
        integrationMode: AssistantIntegrationMode.erp,
        canPlanStructuredQuoteRead: true,
        canExecuteStructuredQuoteRead: true,
        canPlanQuoteInsights: true,
        canExecuteQuoteInsights: true,
        canPlanSmartActions: true,
        canExecuteSmartActions: true,
      );

  /// Safe confirmation engine (AI-013) + actions for cross-pipeline compat.
  factory AssistantCapabilities.localSafeConfirmation() =>
      const AssistantCapabilities(
        integrationMode: AssistantIntegrationMode.erp,
        canPlanStructuredQuoteRead: true,
        canExecuteStructuredQuoteRead: true,
        canPlanQuoteInsights: true,
        canExecuteQuoteInsights: true,
        canPlanSmartActions: true,
        canExecuteSmartActions: true,
        canPlanSafeConfirmation: true,
        canExecuteSafeConfirmation: true,
      );

  /// Transaction execution (AI-014) after safe confirmation — Create Quote Draft.
  factory AssistantCapabilities.localTransactionExecution() =>
      const AssistantCapabilities(
        integrationMode: AssistantIntegrationMode.erp,
        canPlanStructuredQuoteRead: true,
        canExecuteStructuredQuoteRead: true,
        canPlanQuoteInsights: true,
        canExecuteQuoteInsights: true,
        canPlanSmartActions: true,
        canExecuteSmartActions: true,
        canPlanSafeConfirmation: true,
        canExecuteSafeConfirmation: true,
        canPlanTransactionExecution: true,
        canExecuteTransactionExecution: true,
        canExecuteCreateQuote: true,
      );

  /// Audit trail (AI-015) over confirmation + transaction execution.
  factory AssistantCapabilities.localAuditTrail() =>
      const AssistantCapabilities(
        integrationMode: AssistantIntegrationMode.erp,
        canPlanStructuredQuoteRead: true,
        canExecuteStructuredQuoteRead: true,
        canPlanQuoteInsights: true,
        canExecuteQuoteInsights: true,
        canPlanSmartActions: true,
        canExecuteSmartActions: true,
        canPlanSafeConfirmation: true,
        canExecuteSafeConfirmation: true,
        canPlanTransactionExecution: true,
        canExecuteTransactionExecution: true,
        canExecuteCreateQuote: true,
        canPlanAuditTrail: true,
        canExecuteAuditTrail: true,
      );

  /// Workflow engine (AI-016) composing existing pipelines.
  factory AssistantCapabilities.localWorkflow() => const AssistantCapabilities(
    integrationMode: AssistantIntegrationMode.erp,
    canPlanStructuredQuoteRead: true,
    canExecuteStructuredQuoteRead: true,
    canPlanQuoteInsights: true,
    canExecuteQuoteInsights: true,
    canPlanSmartActions: true,
    canExecuteSmartActions: true,
    canPlanSafeConfirmation: true,
    canExecuteSafeConfirmation: true,
    canPlanTransactionExecution: true,
    canExecuteTransactionExecution: true,
    canExecuteCreateQuote: true,
    canPlanAuditTrail: true,
    canExecuteAuditTrail: true,
    canPlanWorkflow: true,
    canExecuteWorkflow: true,
  );

  /// Business workflow integration (AI-017) over AI-016 stubs.
  factory AssistantCapabilities.localBusinessWorkflow() =>
      const AssistantCapabilities(
        integrationMode: AssistantIntegrationMode.erp,
        canPlanStructuredQuoteRead: true,
        canExecuteStructuredQuoteRead: true,
        canPlanQuoteInsights: true,
        canExecuteQuoteInsights: true,
        canPlanSmartActions: true,
        canExecuteSmartActions: true,
        canPlanSafeConfirmation: true,
        canExecuteSafeConfirmation: true,
        canPlanTransactionExecution: true,
        canExecuteTransactionExecution: true,
        canExecuteCreateQuote: true,
        canPlanAuditTrail: true,
        canExecuteAuditTrail: true,
        canPlanWorkflow: true,
        canExecuteWorkflow: true,
        canPlanBusinessWorkflow: true,
        canExecuteBusinessWorkflow: true,
      );

  /// Multimodal input engine (AI-020) — normalize text before interpretation.
  factory AssistantCapabilities.localMultimodalInput() =>
      const AssistantCapabilities(canUseMultimodalInput: true);

  /// Context Engine (AI-021) — conversational memory + execution context.
  factory AssistantCapabilities.localContextEngine() =>
      const AssistantCapabilities(canUseContextEngine: true);

  /// Gateway Intelligence (AI-022) — entity discovery via local composition.
  factory AssistantCapabilities.localGatewayIntelligence() =>
      const AssistantCapabilities(
        canUseGatewayIntelligence: true,
        integrationMode: AssistantIntegrationMode.inMemory,
        canExecuteClientSearch: true,
        canExecuteLookupQuote: true,
      );

  /// Business Reasoning (AI-023) — deterministic ERP rule evaluation.
  factory AssistantCapabilities.localBusinessReasoning() =>
      const AssistantCapabilities(
        canUseBusinessReasoning: true,
        canUseGatewayIntelligence: true,
        integrationMode: AssistantIntegrationMode.inMemory,
      );

  /// Persistent Memory Engine (AI-024) — operational memory + context hints.
  factory AssistantCapabilities.localPersistentMemory() =>
      const AssistantCapabilities(
        canUsePersistentMemory: true,
        canUseContextEngine: true,
      );

  /// Model Provider abstraction (AI-025) — local mock only, no vendor SDKs.
  factory AssistantCapabilities.localModelProvider() =>
      const AssistantCapabilities(canUseModelProvider: true);

  /// Vision Engine (AI-026) — structured visual facts via local mock.
  factory AssistantCapabilities.localVisionEngine() =>
      const AssistantCapabilities(canUseVisionEngine: true);

  /// Voice Engine (AI-027) — structured audio facts via local mock.
  factory AssistantCapabilities.localVoiceEngine() =>
      const AssistantCapabilities(canUseVoiceEngine: true);

  /// Tool Calling Framework (AI-028) — registry/router/mock executor only.
  factory AssistantCapabilities.localToolFramework() =>
      const AssistantCapabilities(canUseToolFramework: true);

  /// FEATURE-003 PLAY UI — conversation + cognitive panels for local UI/tests.
  ///
  /// Individual cognitive caps default false on the constructor; this factory
  /// enables them only for the PLAY entry route/tests.
  factory AssistantCapabilities.localPlayUi({
    bool enableCognitivePanels = true,
    bool demoFriendly = false,
  }) => AssistantCapabilities(
    integrationMode: AssistantIntegrationMode.erp,
    canPlanStructuredQuoteRead: true,
    canExecuteStructuredQuoteRead: true,
    canExecuteStructuredClientRead: true,
    canExecuteStructuredAgendaRead: true,
    canExecuteStructuredEquipmentRead: true,
    canExecuteStructuredContractRead: true,
    canExecuteStructuredOperationalLotRead: true,
    canExecuteStructuredVehicleRead: true,
    canExecuteStructuredCatalogRead: true,
    canOperationalIntelligence: enableCognitivePanels,
    canOperationalRecommendations: enableCognitivePanels,
    canOperationalInsights: enableCognitivePanels,
    canCommercialCopilot: enableCognitivePanels,
    canMultimodalIntelligence: enableCognitivePanels,
    canProposalCopilot: enableCognitivePanels,
    canEventLifecycle: enableCognitivePanels,
    canDailyOperations: enableCognitivePanels,
    canEventPreparation: enableCognitivePanels,
    canEventBrain: enableCognitivePanels,
    canPlayOrchestrator: enableCognitivePanels,
    canPlayOrchestratorDebug: demoFriendly,
    canPlayDateResolution: true,
    canPlayQueryPlanner: true,
    canPlayQueryPlannerDebug: demoFriendly,
    canPlaySynthesis: true,
    canPlaySynthesisDebug: demoFriendly,
    canContextMemory: enableCognitivePanels,
    canContextMemoryDebug: demoFriendly,
    canExecutiveTimeline: enableCognitivePanels,
    canExecutiveTimelineDebug: demoFriendly,
    canCrossModuleInsights: enableCognitivePanels,
    canCrossModuleInsightsDebug: demoFriendly,
    canPlayResponseBuilder: enableCognitivePanels,
    canPlayResponseBuilderDebug: demoFriendly,
    canPlayEvidenceExplorer: enableCognitivePanels,
    canPlayEvidenceExplorerDebug: demoFriendly,
    canPlayDecisionBrief: enableCognitivePanels,
    canPlayDecisionBriefDebug: demoFriendly,
    canPlayGuidedFollowUps: enableCognitivePanels,
    canPlayGuidedFollowUpsDebug: demoFriendly,
    canPlayFollowUpContinuity: enableCognitivePanels,
    canPlayFollowUpContinuityDebug: demoFriendly,
    canPlayEvidenceLinkCoverage: enableCognitivePanels,
    canPlayEvidenceLinkCoverageDebug: demoFriendly,
    canPlayTurnIntegrity: enableCognitivePanels,
    canPlayTurnIntegrityDebug: demoFriendly,
    canPlayGroundedContextPack: enableCognitivePanels,
    canPlayGroundedContextPackDebug: demoFriendly,
    canPlayAiConsent: enableCognitivePanels,
    canPlayAiConsentDebug: demoFriendly,
    canPlayConsentedRequestEnvelope: enableCognitivePanels,
    canPlayConsentedRequestEnvelopeDebug: demoFriendly,
    canPlayAuthorizedLocalModelExecution: enableCognitivePanels,
    canPlayAuthorizedLocalModelExecutionDebug: demoFriendly,
    canPlayModelOutputIntegrity: enableCognitivePanels,
    canPlayModelOutputIntegrityDebug: demoFriendly,
    canPlayLocalPhotoAttach: true,
    canPlayLocalSpeechInput: true,
    canPlayOperationalConversationMemory: true,
    canPlayDiagnosticSurfaces: enableCognitivePanels,
    canPlayConversationalBase: true,
  );

  /// RC-MM-PHOTO-001 — isolated factory remains off by default.
  factory AssistantCapabilities.localPlayLocalPhotoAttach() =>
      const AssistantCapabilities();

  /// RC-MM-VOICE-001 — isolated factory remains off by default.
  factory AssistantCapabilities.localPlayLocalSpeechInput() =>
      const AssistantCapabilities();

  /// Operational Recommendations (INT-033) — support for PLAY; cap remains false.
  factory AssistantCapabilities.localOperationalRecommendations() =>
      const AssistantCapabilities();

  /// Operational Insights (INT-034) — support for PLAY; cap remains false.
  factory AssistantCapabilities.localOperationalInsights() =>
      const AssistantCapabilities();

  /// Operational Intelligence (INT-035) — support for PLAY; cap remains false.
  factory AssistantCapabilities.localOperationalIntelligence() =>
      const AssistantCapabilities();

  /// Commercial Copilot (FEATURE-001) — cap remains false.
  factory AssistantCapabilities.localCommercialCopilot() =>
      const AssistantCapabilities();

  /// Multimodal Intelligence (FEATURE-002) — cap remains false.
  factory AssistantCapabilities.localMultimodalIntelligence() =>
      const AssistantCapabilities();

  /// Proposal Copilot (FEATURE-004) — cap remains false.
  factory AssistantCapabilities.localProposalCopilot() =>
      const AssistantCapabilities();

  /// Event Lifecycle Copilot (FEATURE-005) — cap remains false.
  factory AssistantCapabilities.localEventLifecycle() =>
      const AssistantCapabilities();

  /// Daily Operations Copilot (FEATURE-006) — cap remains false.
  factory AssistantCapabilities.localDailyOperations() =>
      const AssistantCapabilities();

  /// Event Preparation Copilot (FEATURE-008) — cap remains false.
  factory AssistantCapabilities.localEventPreparation() =>
      const AssistantCapabilities();

  /// Event Brain (FEATURE-009) — cap remains false.
  factory AssistantCapabilities.localEventBrain() =>
      const AssistantCapabilities();

  /// PLAY Session Orchestrator (FEATURE-010) — cap remains false.
  factory AssistantCapabilities.localPlayOrchestrator() =>
      const AssistantCapabilities();

  /// PLAY Query Planner (C3) — cap remains false.
  factory AssistantCapabilities.localPlayQueryPlanner() =>
      const AssistantCapabilities();

  /// PLAY Synthesis (C4) — cap remains false.
  factory AssistantCapabilities.localPlaySynthesis() =>
      const AssistantCapabilities();

  /// Context Memory (FEATURE-011) — cap remains false.
  factory AssistantCapabilities.localContextMemory() =>
      const AssistantCapabilities();

  /// Executive Timeline (FEATURE-012) — cap remains false.
  factory AssistantCapabilities.localExecutiveTimeline() =>
      const AssistantCapabilities();

  /// Cross Module Insights (FEATURE-013) — cap remains false.
  factory AssistantCapabilities.localCrossModuleInsights() =>
      const AssistantCapabilities();

  /// PLAY Response Builder (FEATURE-014) — cap remains false.
  factory AssistantCapabilities.localPlayResponseBuilder() =>
      const AssistantCapabilities();

  /// PLAY Evidence Explorer (FEATURE-015) — exploration only; cap remains false.
  factory AssistantCapabilities.localPlayEvidenceExplorer() =>
      const AssistantCapabilities();

  /// PLAY Decision Brief (FEATURE-016) — exploration only; cap remains false.
  factory AssistantCapabilities.localPlayDecisionBrief() =>
      const AssistantCapabilities();

  /// PLAY Guided Follow-ups (FEATURE-017) — exploration only; cap remains false.
  factory AssistantCapabilities.localPlayGuidedFollowUps() =>
      const AssistantCapabilities();

  /// PLAY Follow-up Continuity (FEATURE-018) — exploration only; cap remains false.
  factory AssistantCapabilities.localPlayFollowUpContinuity() =>
      const AssistantCapabilities();

  /// PLAY Evidence Link Coverage (FEATURE-019) — exploration only; cap remains false.
  factory AssistantCapabilities.localPlayEvidenceLinkCoverage() =>
      const AssistantCapabilities();

  /// PLAY Turn Integrity (FEATURE-020) — exploration only; cap remains false.
  factory AssistantCapabilities.localPlayTurnIntegrity() =>
      const AssistantCapabilities();

  /// PLAY Grounded Context Pack (FEATURE-021) — exploration only; cap remains false.
  factory AssistantCapabilities.localPlayGroundedContextPack() =>
      const AssistantCapabilities();

  /// PLAY AI Disclosure & Consent (FEATURE-022) — caps remain false.
  factory AssistantCapabilities.localPlayAiConsent() =>
      const AssistantCapabilities();

  /// PLAY Consented Request Envelope (FEATURE-023) — caps remain false.
  factory AssistantCapabilities.localPlayConsentedRequestEnvelope() =>
      const AssistantCapabilities();

  bool get anyExecutionEnabled =>
      canExecuteCreateEvent ||
      canExecuteCreateQuote ||
      canExecuteCreateClient ||
      canExecuteUpdateClient ||
      canExecuteUpdateEquipment ||
      canExecuteScheduleRead ||
      canExecuteAvailabilityRead ||
      canExecuteClientSearch ||
      canExecuteLookupQuote ||
      canExecuteSearchInventory ||
      canExecuteSearchTeam ||
      canExecuteStructuredQuoteRead ||
      canExecuteStructuredClientRead ||
      canExecuteStructuredAgendaRead ||
      canExecuteStructuredEquipmentRead ||
      canExecuteStructuredContractRead ||
      canExecuteStructuredOperationalLotRead ||
      canExecuteStructuredVehicleRead ||
      canExecuteStructuredCatalogRead ||
      canExecuteQuoteInsights ||
      canExecuteSmartActions ||
      canExecuteSafeConfirmation ||
      canExecuteTransactionExecution ||
      canExecuteAuditTrail ||
      canExecuteWorkflow ||
      canExecuteBusinessWorkflow;

  bool get anyWriteExecutionEnabled =>
      canExecuteCreateEvent ||
      canExecuteCreateQuote ||
      canExecuteCreateClient ||
      canExecuteUpdateClient ||
      canExecuteUpdateEquipment;

  bool get claimsErpIntegration =>
      integrationMode == AssistantIntegrationMode.erp;

  AssistantCapabilities copyWith({
    AssistantIntegrationMode? integrationMode,
    bool? canPlanCreateEvent,
    bool? canPlanCreateQuote,
    bool? canPlanCheckSchedule,
    bool? canPlanCheckAvailability,
    bool? canPlanSearchClient,
    bool? canPlanLookupQuote,
    bool? canPlanSearchInventory,
    bool? canPlanSearchTeam,
    bool? canPlanStructuredQuoteRead,
    bool? canPlanQuoteInsights,
    bool? canPlanSmartActions,
    bool? canPlanSafeConfirmation,
    bool? canPlanTransactionExecution,
    bool? canPlanAuditTrail,
    bool? canPlanWorkflow,
    bool? canPlanBusinessWorkflow,
    bool? canExecuteCreateEvent,
    bool? canExecuteCreateQuote,
    bool? canExecuteGenerateImage,
    bool? canExecuteCreateClient,
    bool? canExecuteUpdateClient,
    bool? canExecuteUpdateEquipment,
    bool? canExecuteScheduleRead,
    bool? canExecuteAvailabilityRead,
    bool? canExecuteClientSearch,
    bool? canExecuteLookupQuote,
    bool? canExecuteSearchInventory,
    bool? canExecuteSearchTeam,
    bool? canExecuteStructuredQuoteRead,
    bool? canExecuteStructuredClientRead,
    bool? canExecuteStructuredAgendaRead,
    bool? canExecuteStructuredEquipmentRead,
    bool? canExecuteStructuredContractRead,
    bool? canExecuteStructuredOperationalLotRead,
    bool? canExecuteStructuredVehicleRead,
    bool? canExecuteStructuredCatalogRead,
    bool? canExecuteQuoteInsights,
    bool? canExecuteSmartActions,
    bool? canExecuteSafeConfirmation,
    bool? canExecuteTransactionExecution,
    bool? canExecuteAuditTrail,
    bool? canExecuteWorkflow,
    bool? canExecuteBusinessWorkflow,
    bool? canUseOCR,
    bool? canUseSpeech,
    bool? canUseVision,
    bool? canUseLLM,
    bool? canUseMultimodalInput,
    bool? canUseContextEngine,
    bool? canUseGatewayIntelligence,
    bool? canUseBusinessReasoning,
    bool? canUsePersistentMemory,
    bool? canUseModelProvider,
    bool? canUseVisionEngine,
    bool? canUseVoiceEngine,
    bool? canUseToolFramework,
    bool? canOperationalRecommendations,
    bool? canOperationalInsights,
    bool? canOperationalIntelligence,
    bool? canCommercialCopilot,
    bool? canMultimodalIntelligence,
    bool? canProposalCopilot,
    bool? canEventLifecycle,
    bool? canDailyOperations,
    bool? canEventPreparation,
    bool? canEventBrain,
    bool? canPlayOrchestrator,
    bool? canPlayOrchestratorDebug,
    bool? canPlayDateResolution,
    bool? canPlayQueryPlanner,
    bool? canPlayQueryPlannerDebug,
    bool? canPlaySynthesis,
    bool? canPlaySynthesisDebug,
    bool? canContextMemory,
    bool? canContextMemoryDebug,
    bool? canExecutiveTimeline,
    bool? canExecutiveTimelineDebug,
    bool? canCrossModuleInsights,
    bool? canCrossModuleInsightsDebug,
    bool? canPlayResponseBuilder,
    bool? canPlayResponseBuilderDebug,
    bool? canPlayEvidenceExplorer,
    bool? canPlayEvidenceExplorerDebug,
    bool? canPlayDecisionBrief,
    bool? canPlayDecisionBriefDebug,
    bool? canPlayGuidedFollowUps,
    bool? canPlayGuidedFollowUpsDebug,
    bool? canPlayFollowUpContinuity,
    bool? canPlayFollowUpContinuityDebug,
    bool? canPlayEvidenceLinkCoverage,
    bool? canPlayEvidenceLinkCoverageDebug,
    bool? canPlayTurnIntegrity,
    bool? canPlayTurnIntegrityDebug,
    bool? canPlayGroundedContextPack,
    bool? canPlayGroundedContextPackDebug,
    bool? canPlayAiConsent,
    bool? canPlayAiConsentDebug,
    bool? canPlayConsentedRequestEnvelope,
    bool? canPlayConsentedRequestEnvelopeDebug,
    bool? canPlayAuthorizedLocalModelExecution,
    bool? canPlayAuthorizedLocalModelExecutionDebug,
    bool? canPlayModelOutputIntegrity,
    bool? canPlayModelOutputIntegrityDebug,
    bool? canPlayLocalPhotoAttach,
    bool? canPlayLocalSpeechInput,
    bool? canPlayModelContext,
    bool? canPlayModelContextDebug,
    bool? canPlayOperationalConversationMemory,
    bool? canPlayDiagnosticSurfaces,
    bool? canPlayConversationalBase,
  }) {
    return AssistantCapabilities(
      integrationMode: integrationMode ?? this.integrationMode,
      canPlanCreateEvent: canPlanCreateEvent ?? this.canPlanCreateEvent,
      canPlanCreateQuote: canPlanCreateQuote ?? this.canPlanCreateQuote,
      canPlanCheckSchedule: canPlanCheckSchedule ?? this.canPlanCheckSchedule,
      canPlanCheckAvailability:
          canPlanCheckAvailability ?? this.canPlanCheckAvailability,
      canPlanSearchClient: canPlanSearchClient ?? this.canPlanSearchClient,
      canPlanLookupQuote: canPlanLookupQuote ?? this.canPlanLookupQuote,
      canPlanSearchInventory:
          canPlanSearchInventory ?? this.canPlanSearchInventory,
      canPlanSearchTeam: canPlanSearchTeam ?? this.canPlanSearchTeam,
      canPlanStructuredQuoteRead:
          canPlanStructuredQuoteRead ?? this.canPlanStructuredQuoteRead,
      canPlanQuoteInsights: canPlanQuoteInsights ?? this.canPlanQuoteInsights,
      canPlanSmartActions: canPlanSmartActions ?? this.canPlanSmartActions,
      canPlanSafeConfirmation:
          canPlanSafeConfirmation ?? this.canPlanSafeConfirmation,
      canPlanTransactionExecution:
          canPlanTransactionExecution ?? this.canPlanTransactionExecution,
      canPlanAuditTrail: canPlanAuditTrail ?? this.canPlanAuditTrail,
      canPlanWorkflow: canPlanWorkflow ?? this.canPlanWorkflow,
      canPlanBusinessWorkflow:
          canPlanBusinessWorkflow ?? this.canPlanBusinessWorkflow,
      canExecuteCreateEvent:
          canExecuteCreateEvent ?? this.canExecuteCreateEvent,
      canExecuteCreateQuote:
          canExecuteCreateQuote ?? this.canExecuteCreateQuote,
      canExecuteGenerateImage:
          canExecuteGenerateImage ?? this.canExecuteGenerateImage,
      canExecuteCreateClient:
          canExecuteCreateClient ?? this.canExecuteCreateClient,
      canExecuteUpdateClient:
          canExecuteUpdateClient ?? this.canExecuteUpdateClient,
      canExecuteUpdateEquipment:
          canExecuteUpdateEquipment ?? this.canExecuteUpdateEquipment,
      canExecuteScheduleRead:
          canExecuteScheduleRead ?? this.canExecuteScheduleRead,
      canExecuteAvailabilityRead:
          canExecuteAvailabilityRead ?? this.canExecuteAvailabilityRead,
      canExecuteClientSearch:
          canExecuteClientSearch ?? this.canExecuteClientSearch,
      canExecuteLookupQuote:
          canExecuteLookupQuote ?? this.canExecuteLookupQuote,
      canExecuteSearchInventory:
          canExecuteSearchInventory ?? this.canExecuteSearchInventory,
      canExecuteSearchTeam: canExecuteSearchTeam ?? this.canExecuteSearchTeam,
      canExecuteStructuredQuoteRead:
          canExecuteStructuredQuoteRead ?? this.canExecuteStructuredQuoteRead,
      canExecuteStructuredClientRead:
          canExecuteStructuredClientRead ?? this.canExecuteStructuredClientRead,
      canExecuteStructuredAgendaRead:
          canExecuteStructuredAgendaRead ?? this.canExecuteStructuredAgendaRead,
      canExecuteStructuredEquipmentRead:
          canExecuteStructuredEquipmentRead ??
          this.canExecuteStructuredEquipmentRead,
      canExecuteStructuredContractRead:
          canExecuteStructuredContractRead ??
          this.canExecuteStructuredContractRead,
      canExecuteStructuredOperationalLotRead:
          canExecuteStructuredOperationalLotRead ??
          this.canExecuteStructuredOperationalLotRead,
      canExecuteStructuredVehicleRead:
          canExecuteStructuredVehicleRead ??
          this.canExecuteStructuredVehicleRead,
      canExecuteStructuredCatalogRead:
          canExecuteStructuredCatalogRead ??
          this.canExecuteStructuredCatalogRead,
      canExecuteQuoteInsights:
          canExecuteQuoteInsights ?? this.canExecuteQuoteInsights,
      canExecuteSmartActions:
          canExecuteSmartActions ?? this.canExecuteSmartActions,
      canExecuteSafeConfirmation:
          canExecuteSafeConfirmation ?? this.canExecuteSafeConfirmation,
      canExecuteTransactionExecution:
          canExecuteTransactionExecution ?? this.canExecuteTransactionExecution,
      canExecuteAuditTrail: canExecuteAuditTrail ?? this.canExecuteAuditTrail,
      canExecuteWorkflow: canExecuteWorkflow ?? this.canExecuteWorkflow,
      canExecuteBusinessWorkflow:
          canExecuteBusinessWorkflow ?? this.canExecuteBusinessWorkflow,
      canUseOCR: canUseOCR ?? this.canUseOCR,
      canUseSpeech: canUseSpeech ?? this.canUseSpeech,
      canUseVision: canUseVision ?? this.canUseVision,
      canUseLLM: canUseLLM ?? this.canUseLLM,
      canUseMultimodalInput:
          canUseMultimodalInput ?? this.canUseMultimodalInput,
      canUseContextEngine: canUseContextEngine ?? this.canUseContextEngine,
      canUseGatewayIntelligence:
          canUseGatewayIntelligence ?? this.canUseGatewayIntelligence,
      canUseBusinessReasoning:
          canUseBusinessReasoning ?? this.canUseBusinessReasoning,
      canUsePersistentMemory:
          canUsePersistentMemory ?? this.canUsePersistentMemory,
      canUseModelProvider: canUseModelProvider ?? this.canUseModelProvider,
      canUseVisionEngine: canUseVisionEngine ?? this.canUseVisionEngine,
      canUseVoiceEngine: canUseVoiceEngine ?? this.canUseVoiceEngine,
      canUseToolFramework: canUseToolFramework ?? this.canUseToolFramework,
      canOperationalRecommendations:
          canOperationalRecommendations ?? this.canOperationalRecommendations,
      canOperationalInsights:
          canOperationalInsights ?? this.canOperationalInsights,
      canOperationalIntelligence:
          canOperationalIntelligence ?? this.canOperationalIntelligence,
      canCommercialCopilot: canCommercialCopilot ?? this.canCommercialCopilot,
      canMultimodalIntelligence:
          canMultimodalIntelligence ?? this.canMultimodalIntelligence,
      canProposalCopilot: canProposalCopilot ?? this.canProposalCopilot,
      canEventLifecycle: canEventLifecycle ?? this.canEventLifecycle,
      canDailyOperations: canDailyOperations ?? this.canDailyOperations,
      canEventPreparation: canEventPreparation ?? this.canEventPreparation,
      canEventBrain: canEventBrain ?? this.canEventBrain,
      canPlayOrchestrator: canPlayOrchestrator ?? this.canPlayOrchestrator,
      canPlayOrchestratorDebug:
          canPlayOrchestratorDebug ?? this.canPlayOrchestratorDebug,
      canPlayDateResolution:
          canPlayDateResolution ?? this.canPlayDateResolution,
      canPlayQueryPlanner: canPlayQueryPlanner ?? this.canPlayQueryPlanner,
      canPlayQueryPlannerDebug:
          canPlayQueryPlannerDebug ?? this.canPlayQueryPlannerDebug,
      canPlaySynthesis: canPlaySynthesis ?? this.canPlaySynthesis,
      canPlaySynthesisDebug:
          canPlaySynthesisDebug ?? this.canPlaySynthesisDebug,
      canContextMemory: canContextMemory ?? this.canContextMemory,
      canContextMemoryDebug:
          canContextMemoryDebug ?? this.canContextMemoryDebug,
      canExecutiveTimeline: canExecutiveTimeline ?? this.canExecutiveTimeline,
      canExecutiveTimelineDebug:
          canExecutiveTimelineDebug ?? this.canExecutiveTimelineDebug,
      canCrossModuleInsights:
          canCrossModuleInsights ?? this.canCrossModuleInsights,
      canCrossModuleInsightsDebug:
          canCrossModuleInsightsDebug ?? this.canCrossModuleInsightsDebug,
      canPlayResponseBuilder:
          canPlayResponseBuilder ?? this.canPlayResponseBuilder,
      canPlayResponseBuilderDebug:
          canPlayResponseBuilderDebug ?? this.canPlayResponseBuilderDebug,
      canPlayEvidenceExplorer:
          canPlayEvidenceExplorer ?? this.canPlayEvidenceExplorer,
      canPlayEvidenceExplorerDebug:
          canPlayEvidenceExplorerDebug ?? this.canPlayEvidenceExplorerDebug,
      canPlayDecisionBrief: canPlayDecisionBrief ?? this.canPlayDecisionBrief,
      canPlayDecisionBriefDebug:
          canPlayDecisionBriefDebug ?? this.canPlayDecisionBriefDebug,
      canPlayGuidedFollowUps:
          canPlayGuidedFollowUps ?? this.canPlayGuidedFollowUps,
      canPlayGuidedFollowUpsDebug:
          canPlayGuidedFollowUpsDebug ?? this.canPlayGuidedFollowUpsDebug,
      canPlayFollowUpContinuity:
          canPlayFollowUpContinuity ?? this.canPlayFollowUpContinuity,
      canPlayFollowUpContinuityDebug:
          canPlayFollowUpContinuityDebug ?? this.canPlayFollowUpContinuityDebug,
      canPlayEvidenceLinkCoverage:
          canPlayEvidenceLinkCoverage ?? this.canPlayEvidenceLinkCoverage,
      canPlayEvidenceLinkCoverageDebug:
          canPlayEvidenceLinkCoverageDebug ??
          this.canPlayEvidenceLinkCoverageDebug,
      canPlayTurnIntegrity: canPlayTurnIntegrity ?? this.canPlayTurnIntegrity,
      canPlayTurnIntegrityDebug:
          canPlayTurnIntegrityDebug ?? this.canPlayTurnIntegrityDebug,
      canPlayGroundedContextPack:
          canPlayGroundedContextPack ?? this.canPlayGroundedContextPack,
      canPlayGroundedContextPackDebug:
          canPlayGroundedContextPackDebug ??
          this.canPlayGroundedContextPackDebug,
      canPlayAiConsent: canPlayAiConsent ?? this.canPlayAiConsent,
      canPlayAiConsentDebug:
          canPlayAiConsentDebug ?? this.canPlayAiConsentDebug,
      canPlayConsentedRequestEnvelope:
          canPlayConsentedRequestEnvelope ??
          this.canPlayConsentedRequestEnvelope,
      canPlayConsentedRequestEnvelopeDebug:
          canPlayConsentedRequestEnvelopeDebug ??
          this.canPlayConsentedRequestEnvelopeDebug,
      canPlayAuthorizedLocalModelExecution:
          canPlayAuthorizedLocalModelExecution ??
          this.canPlayAuthorizedLocalModelExecution,
      canPlayAuthorizedLocalModelExecutionDebug:
          canPlayAuthorizedLocalModelExecutionDebug ??
          this.canPlayAuthorizedLocalModelExecutionDebug,
      canPlayModelOutputIntegrity:
          canPlayModelOutputIntegrity ?? this.canPlayModelOutputIntegrity,
      canPlayModelOutputIntegrityDebug:
          canPlayModelOutputIntegrityDebug ??
          this.canPlayModelOutputIntegrityDebug,
      canPlayLocalPhotoAttach:
          canPlayLocalPhotoAttach ?? this.canPlayLocalPhotoAttach,
      canPlayLocalSpeechInput:
          canPlayLocalSpeechInput ?? this.canPlayLocalSpeechInput,
      canPlayModelContext: canPlayModelContext ?? this.canPlayModelContext,
      canPlayModelContextDebug:
          canPlayModelContextDebug ?? this.canPlayModelContextDebug,
      canPlayOperationalConversationMemory:
          canPlayOperationalConversationMemory ??
          this.canPlayOperationalConversationMemory,
      canPlayDiagnosticSurfaces:
          canPlayDiagnosticSurfaces ?? this.canPlayDiagnosticSurfaces,
      canPlayConversationalBase:
          canPlayConversationalBase ?? this.canPlayConversationalBase,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is AssistantCapabilities &&
            other.integrationMode == integrationMode &&
            other.canPlanCreateEvent == canPlanCreateEvent &&
            other.canPlanCreateQuote == canPlanCreateQuote &&
            other.canPlanCheckSchedule == canPlanCheckSchedule &&
            other.canPlanCheckAvailability == canPlanCheckAvailability &&
            other.canPlanSearchClient == canPlanSearchClient &&
            other.canPlanLookupQuote == canPlanLookupQuote &&
            other.canPlanSearchInventory == canPlanSearchInventory &&
            other.canPlanSearchTeam == canPlanSearchTeam &&
            other.canPlanStructuredQuoteRead == canPlanStructuredQuoteRead &&
            other.canPlanQuoteInsights == canPlanQuoteInsights &&
            other.canPlanSmartActions == canPlanSmartActions &&
            other.canPlanSafeConfirmation == canPlanSafeConfirmation &&
            other.canPlanTransactionExecution == canPlanTransactionExecution &&
            other.canPlanAuditTrail == canPlanAuditTrail &&
            other.canPlanWorkflow == canPlanWorkflow &&
            other.canPlanBusinessWorkflow == canPlanBusinessWorkflow &&
            other.canExecuteCreateEvent == canExecuteCreateEvent &&
            other.canExecuteCreateQuote == canExecuteCreateQuote &&
            other.canExecuteGenerateImage == canExecuteGenerateImage &&
            other.canExecuteCreateClient == canExecuteCreateClient &&
            other.canExecuteUpdateClient == canExecuteUpdateClient &&
            other.canExecuteUpdateEquipment == canExecuteUpdateEquipment &&
            other.canExecuteScheduleRead == canExecuteScheduleRead &&
            other.canExecuteAvailabilityRead == canExecuteAvailabilityRead &&
            other.canExecuteClientSearch == canExecuteClientSearch &&
            other.canExecuteLookupQuote == canExecuteLookupQuote &&
            other.canExecuteSearchInventory == canExecuteSearchInventory &&
            other.canExecuteSearchTeam == canExecuteSearchTeam &&
            other.canExecuteStructuredQuoteRead ==
                canExecuteStructuredQuoteRead &&
            other.canExecuteStructuredClientRead ==
                canExecuteStructuredClientRead &&
            other.canExecuteStructuredAgendaRead ==
                canExecuteStructuredAgendaRead &&
            other.canExecuteStructuredEquipmentRead ==
                canExecuteStructuredEquipmentRead &&
            other.canExecuteStructuredContractRead ==
                canExecuteStructuredContractRead &&
            other.canExecuteStructuredOperationalLotRead ==
                canExecuteStructuredOperationalLotRead &&
            other.canExecuteStructuredVehicleRead ==
                canExecuteStructuredVehicleRead &&
            other.canExecuteStructuredCatalogRead ==
                canExecuteStructuredCatalogRead &&
            other.canExecuteQuoteInsights == canExecuteQuoteInsights &&
            other.canExecuteSmartActions == canExecuteSmartActions &&
            other.canExecuteSafeConfirmation == canExecuteSafeConfirmation &&
            other.canExecuteTransactionExecution ==
                canExecuteTransactionExecution &&
            other.canExecuteAuditTrail == canExecuteAuditTrail &&
            other.canExecuteWorkflow == canExecuteWorkflow &&
            other.canExecuteBusinessWorkflow == canExecuteBusinessWorkflow &&
            other.canUseOCR == canUseOCR &&
            other.canUseSpeech == canUseSpeech &&
            other.canUseVision == canUseVision &&
            other.canUseLLM == canUseLLM &&
            other.canUseMultimodalInput == canUseMultimodalInput &&
            other.canUseContextEngine == canUseContextEngine &&
            other.canUseGatewayIntelligence == canUseGatewayIntelligence &&
            other.canUseBusinessReasoning == canUseBusinessReasoning &&
            other.canUsePersistentMemory == canUsePersistentMemory &&
            other.canUseModelProvider == canUseModelProvider &&
            other.canUseVisionEngine == canUseVisionEngine &&
            other.canUseVoiceEngine == canUseVoiceEngine &&
            other.canUseToolFramework == canUseToolFramework &&
            other.canOperationalRecommendations ==
                canOperationalRecommendations &&
            other.canOperationalInsights == canOperationalInsights &&
            other.canOperationalIntelligence == canOperationalIntelligence &&
            other.canCommercialCopilot == canCommercialCopilot &&
            other.canMultimodalIntelligence == canMultimodalIntelligence &&
            other.canProposalCopilot == canProposalCopilot &&
            other.canEventLifecycle == canEventLifecycle &&
            other.canDailyOperations == canDailyOperations &&
            other.canEventPreparation == canEventPreparation &&
            other.canEventBrain == canEventBrain &&
            other.canPlayOrchestrator == canPlayOrchestrator &&
            other.canPlayOrchestratorDebug == canPlayOrchestratorDebug &&
            other.canPlayDateResolution == canPlayDateResolution &&
            other.canPlayQueryPlanner == canPlayQueryPlanner &&
            other.canPlayQueryPlannerDebug == canPlayQueryPlannerDebug &&
            other.canPlaySynthesis == canPlaySynthesis &&
            other.canPlaySynthesisDebug == canPlaySynthesisDebug &&
            other.canContextMemory == canContextMemory &&
            other.canContextMemoryDebug == canContextMemoryDebug &&
            other.canExecutiveTimeline == canExecutiveTimeline &&
            other.canExecutiveTimelineDebug == canExecutiveTimelineDebug &&
            other.canCrossModuleInsights == canCrossModuleInsights &&
            other.canCrossModuleInsightsDebug == canCrossModuleInsightsDebug &&
            other.canPlayResponseBuilder == canPlayResponseBuilder &&
            other.canPlayResponseBuilderDebug == canPlayResponseBuilderDebug &&
            other.canPlayEvidenceExplorer == canPlayEvidenceExplorer &&
            other.canPlayEvidenceExplorerDebug ==
                canPlayEvidenceExplorerDebug &&
            other.canPlayDecisionBrief == canPlayDecisionBrief &&
            other.canPlayDecisionBriefDebug == canPlayDecisionBriefDebug &&
            other.canPlayGuidedFollowUps == canPlayGuidedFollowUps &&
            other.canPlayGuidedFollowUpsDebug == canPlayGuidedFollowUpsDebug &&
            other.canPlayFollowUpContinuity == canPlayFollowUpContinuity &&
            other.canPlayFollowUpContinuityDebug ==
                canPlayFollowUpContinuityDebug &&
            other.canPlayEvidenceLinkCoverage == canPlayEvidenceLinkCoverage &&
            other.canPlayEvidenceLinkCoverageDebug ==
                canPlayEvidenceLinkCoverageDebug &&
            other.canPlayTurnIntegrity == canPlayTurnIntegrity &&
            other.canPlayTurnIntegrityDebug == canPlayTurnIntegrityDebug &&
            other.canPlayGroundedContextPack == canPlayGroundedContextPack &&
            other.canPlayGroundedContextPackDebug ==
                canPlayGroundedContextPackDebug &&
            other.canPlayAiConsent == canPlayAiConsent &&
            other.canPlayAiConsentDebug == canPlayAiConsentDebug &&
            other.canPlayConsentedRequestEnvelope ==
                canPlayConsentedRequestEnvelope &&
            other.canPlayConsentedRequestEnvelopeDebug ==
                canPlayConsentedRequestEnvelopeDebug &&
            other.canPlayAuthorizedLocalModelExecution ==
                canPlayAuthorizedLocalModelExecution &&
            other.canPlayAuthorizedLocalModelExecutionDebug ==
                canPlayAuthorizedLocalModelExecutionDebug &&
            other.canPlayModelOutputIntegrity == canPlayModelOutputIntegrity &&
            other.canPlayModelOutputIntegrityDebug ==
                canPlayModelOutputIntegrityDebug &&
            other.canPlayLocalPhotoAttach == canPlayLocalPhotoAttach &&
            other.canPlayLocalSpeechInput == canPlayLocalSpeechInput &&
            other.canPlayModelContext == canPlayModelContext &&
            other.canPlayModelContextDebug == canPlayModelContextDebug &&
            other.canPlayOperationalConversationMemory ==
                canPlayOperationalConversationMemory &&
            other.canPlayDiagnosticSurfaces == canPlayDiagnosticSurfaces &&
            other.canPlayConversationalBase == canPlayConversationalBase;
  }

  @override
  int get hashCode => Object.hashAll([
    integrationMode,
    canPlanCreateEvent,
    canPlanCreateQuote,
    canPlanCheckSchedule,
    canPlanCheckAvailability,
    canPlanSearchClient,
    canPlanLookupQuote,
    canPlanSearchInventory,
    canPlanSearchTeam,
    canPlanStructuredQuoteRead,
    canPlanQuoteInsights,
    canPlanSmartActions,
    canPlanSafeConfirmation,
    canPlanTransactionExecution,
    canPlanAuditTrail,
    canPlanWorkflow,
    canPlanBusinessWorkflow,
    canExecuteCreateEvent,
    canExecuteCreateQuote,
    canExecuteGenerateImage,
    canExecuteCreateClient,
    canExecuteUpdateClient,
    canExecuteUpdateEquipment,
    canExecuteScheduleRead,
    canExecuteAvailabilityRead,
    canExecuteClientSearch,
    canExecuteLookupQuote,
    canExecuteSearchInventory,
    canExecuteSearchTeam,
    canExecuteStructuredQuoteRead,
    canExecuteStructuredClientRead,
    canExecuteStructuredAgendaRead,
    canExecuteStructuredEquipmentRead,
    canExecuteStructuredContractRead,
    canExecuteStructuredOperationalLotRead,
    canExecuteStructuredVehicleRead,
    canExecuteStructuredCatalogRead,
    canExecuteQuoteInsights,
    canExecuteSmartActions,
    canExecuteSafeConfirmation,
    canExecuteTransactionExecution,
    canExecuteAuditTrail,
    canExecuteWorkflow,
    canExecuteBusinessWorkflow,
    canUseOCR,
    canUseSpeech,
    canUseVision,
    canUseLLM,
    canUseMultimodalInput,
    canUseContextEngine,
    canUseGatewayIntelligence,
    canUseBusinessReasoning,
    canUsePersistentMemory,
    canUseModelProvider,
    canUseVisionEngine,
    canUseVoiceEngine,
    canUseToolFramework,
    canOperationalRecommendations,
    canOperationalInsights,
    canOperationalIntelligence,
    canCommercialCopilot,
    canMultimodalIntelligence,
    canProposalCopilot,
    canEventLifecycle,
    canDailyOperations,
    canEventPreparation,
    canEventBrain,
    canPlayOrchestrator,
    canPlayOrchestratorDebug,
    canPlayDateResolution,
    canPlayQueryPlanner,
    canPlayQueryPlannerDebug,
    canPlaySynthesis,
    canPlaySynthesisDebug,
    canContextMemory,
    canContextMemoryDebug,
    canExecutiveTimeline,
    canExecutiveTimelineDebug,
    canCrossModuleInsights,
    canCrossModuleInsightsDebug,
    canPlayResponseBuilder,
    canPlayResponseBuilderDebug,
    canPlayEvidenceExplorer,
    canPlayEvidenceExplorerDebug,
    canPlayDecisionBrief,
    canPlayDecisionBriefDebug,
    canPlayGuidedFollowUps,
    canPlayGuidedFollowUpsDebug,
    canPlayFollowUpContinuity,
    canPlayFollowUpContinuityDebug,
    canPlayEvidenceLinkCoverage,
    canPlayEvidenceLinkCoverageDebug,
    canPlayTurnIntegrity,
    canPlayTurnIntegrityDebug,
    canPlayGroundedContextPack,
    canPlayGroundedContextPackDebug,
    canPlayAiConsent,
    canPlayAiConsentDebug,
    canPlayConsentedRequestEnvelope,
    canPlayConsentedRequestEnvelopeDebug,
    canPlayAuthorizedLocalModelExecution,
    canPlayAuthorizedLocalModelExecutionDebug,
    canPlayModelOutputIntegrity,
    canPlayModelOutputIntegrityDebug,
    canPlayLocalPhotoAttach,
    canPlayLocalSpeechInput,
    canPlayModelContext,
    canPlayModelContextDebug,
    canPlayOperationalConversationMemory,
    canPlayDiagnosticSurfaces,
    canPlayConversationalBase,
  ]);
}
