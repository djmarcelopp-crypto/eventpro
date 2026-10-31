import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../domain/play_conversation/play_conversation.dart';
import '../../domain/play_evidence_explorer/play_evidence_explorer.dart';
import '../../domain/play_follow_up_continuity/play_follow_up_continuity.dart';
import '../../domain/play_guided_follow_ups/play_guided_follow_ups.dart';
import '../../domain/play_ai_disclosure_consent/play_ai_disclosure_consent.dart';
import '../../domain/play_consented_request_envelope/play_consented_request_envelope.dart';
import '../../domain/play_authorized_local_model_execution/play_authorized_local_model_execution.dart';
import '../../domain/play_model_output_integrity/play_model_output_integrity.dart';
import '../../domain/play_quote_summary/play_quote_summary.dart';
import '../../domain/play_revenue_forecast/play_revenue_forecast.dart';
import '../../domain/play_agenda_tools/play_agenda_tools.dart';
import '../../domain/play_agenda_actions/play_agenda_actions.dart';
import '../../domain/play_module_query/play_module_query.dart';
import '../../domain/play_local_photo/play_local_photo.dart';
import '../../domain/play_generated_image/play_generated_image_inbox.dart';
import '../../domain/play_local_speech/play_local_speech.dart';
import '../../domain/play_voice_output/play_voice_output.dart';
import '../../services/assistant_capabilities.dart';
import '../../services/agent_core/agent_core_gateway.dart';
import '../../services/local_mock_play_authorized_execution_adapter.dart';
import '../../services/play_local_photo_ingest_service.dart';
import '../../services/play_model_orchestrator.dart';
import 'play_conversation_types.dart';
import 'play_evidence_route_resolver.dart';
import 'play_local_pipeline.dart';
import 'play_ui_observability.dart';
import 'play_view_models.dart';

/// FEATURE-003 — PLAY conversation controller (ChangeNotifier, matches shell).
class PlayConversationController extends ChangeNotifier {
  PlayConversationController({
    required AssistantCapabilities capabilities,
    PlayLocalPipeline? pipeline,
    PlayQuoteSummaryPort? quoteSummaryPort,
    PlayRevenueForecastPort? revenueForecastPort,
    PlayModuleQueryPort? moduleQueryPort,
    PlayAgendaToolPort? agendaTools,
    PlayAgendaActionPort? agendaActions,
    AgentCoreConversation? agentCore,
    PlayGeneratedImageInbox? generatedImageInbox,
    PlayAiConsentDestination? aiConsentDestination,
    PlayModelOrchestrator? modelOrchestrator,
    this._photoPicker,
    this._photoStore,
    this._photoIngest,
    PlayLocalPhotoIdGenerator? photoIdGenerator,
    this._speechPort,
    PlayVoiceOutput? voiceOutput,
    bool voiceRepliesEnabled = true,
    PlayUiObserver? observer,
    DateTime Function()? clock,
    LocalPlayConsentedRequestFacade? consentedRequestFacade,
    PlayConsentedRequestPackProjectionAdapter? packProjectionAdapter,
    PlayConsentedRequestConsentProjectionAdapter? consentProjectionAdapter,
    PlayAuthorizedLocalExecutionPort? authorizedExecutionPort,
    LocalPlayAuthorizedLocalExecutionFacade? authorizedExecutionFacade,
    PlayAuthorizedLocalExecutionConsentProjectionAdapter?
    authorizedConsentProjectionAdapter,
    PlayAuthorizedLocalExecutionEnvelopeProjectionAdapter?
    authorizedEnvelopeProjectionAdapter,
    LocalPlayModelOutputIntegrityFacade? modelOutputIntegrityFacade,
    PlayModelOutputIntegrityProjectionAdapter?
    modelOutputIntegrityProjectionAdapter,
  }) : _capabilities = capabilities,
       _clock = clock ?? DateTime.now,
       _voiceOutput = voiceOutput,
       _voiceRepliesEnabled = voiceRepliesEnabled,
       _observer = observer ?? const NoopPlayUiObserver(),
       _photoIdGenerator =
           photoIdGenerator ?? SecurePlayLocalPhotoIdGenerator(),
       _packProjectionAdapter =
           packProjectionAdapter ??
           const PlayConsentedRequestPackProjectionAdapter(),
       _consentProjectionAdapter =
           consentProjectionAdapter ??
           const PlayConsentedRequestConsentProjectionAdapter() {
    _pipeline =
        pipeline ??
        PlayLocalPipeline(
          capabilities: capabilities,
          quoteSummaryPort: quoteSummaryPort,
          revenueForecastPort: revenueForecastPort,
          moduleQueryPort: moduleQueryPort,
          agendaTools: agendaTools,
          agendaActions: agendaActions,
          agentCore: agentCore,
          generatedImageInbox: generatedImageInbox,
          aiConsentDestination: aiConsentDestination,
          modelOrchestrator: modelOrchestrator,
          clock: _clock,
        );
    _consentedRequestFacade =
        consentedRequestFacade ??
        LocalPlayConsentedRequestFacade(
          canPlayConsentedRequestEnvelope:
              capabilities.canPlayConsentedRequestEnvelope,
          clock: _clock,
        );
    _authorizedExecutionFacade =
        authorizedExecutionFacade ??
        LocalPlayAuthorizedLocalExecutionFacade(
          canPlayAuthorizedLocalModelExecution:
              capabilities.canPlayAuthorizedLocalModelExecution,
        );
    _authorizedExecutionPort =
        authorizedExecutionPort ?? LocalMockPlayAuthorizedExecutionAdapter();
    _authorizedConsentProjectionAdapter =
        authorizedConsentProjectionAdapter ??
        const PlayAuthorizedLocalExecutionConsentProjectionAdapter();
    _authorizedEnvelopeProjectionAdapter =
        authorizedEnvelopeProjectionAdapter ??
        const PlayAuthorizedLocalExecutionEnvelopeProjectionAdapter();
    _modelOutputIntegrityFacade =
        modelOutputIntegrityFacade ??
        LocalPlayModelOutputIntegrityFacade(
          canPlayModelOutputIntegrity: capabilities.canPlayModelOutputIntegrity,
          clock: _clock,
        );
    _modelOutputIntegrityProjectionAdapter =
        modelOutputIntegrityProjectionAdapter ??
        const PlayModelOutputIntegrityProjectionAdapter();
    _status = PlayConversationUiStatus.empty;
    _record(screenOpened: 1);
    if (_capabilities.canPlayLocalPhotoAttach &&
        _photoStore != null &&
        _photoIngest != null) {
      _bootstrapPhotoSession();
    }
    final speech = _speechPort;
    if (speech != null && _capabilities.canPlayLocalSpeechInput) {
      _speechEventSub = speech.events.listen(_onSpeechEvent);
    }
  }

  final AssistantCapabilities _capabilities;
  final DateTime Function() _clock;
  final PlayUiObserver _observer;
  final PlayLocalPhotoPickerPort? _photoPicker;
  final PlayLocalPhotoStorePort? _photoStore;
  final PlayLocalPhotoIngestService? _photoIngest;
  final PlayLocalPhotoIdGenerator _photoIdGenerator;
  final PlayLocalSpeechPort? _speechPort;

  /// Voz de resposta (TTS). Null = DJ PRO AI só escreve.
  final PlayVoiceOutput? _voiceOutput;

  /// Preferência de fala do turno corrente (default: fala).
  bool _voiceRepliesEnabled;
  StreamSubscription<PlayLocalSpeechEvent>? _speechEventSub;
  late final PlayLocalPipeline _pipeline;
  late final LocalPlayConsentedRequestFacade _consentedRequestFacade;
  final PlayConsentedRequestPackProjectionAdapter _packProjectionAdapter;
  final PlayConsentedRequestConsentProjectionAdapter _consentProjectionAdapter;

  final List<PlayMessageViewModel> _messages = [];
  PlayConversationUiStatus _status = PlayConversationUiStatus.initial;
  String? _errorMessage;
  bool _sending = false;
  int _msgSeq = 0;

  String? _photoSessionId;
  PlayLocalPhotoAttachment? _draftPhoto;
  String? _photoAttachError;
  bool _photoBusy = false;
  int _photoGeneration = 0;
  Future<void>? _photoCleanupFuture;

  int _speechGeneration = 0;
  int _speechSessionSeq = 0;
  String? _speechSessionId;
  PlayLocalSpeechComposerAnchor? _speechAnchor;
  PlayLocalSpeechUiStatus _speechStatus = PlayLocalSpeechUiStatus.idle;
  String? _speechPartial;
  String? _speechError;
  PlayLocalSpeechComposerEdit? _pendingSpeechEdit;
  String? _lastSpeechEditAppliedSessionId;
  bool _speechTerminalSeen = false;
  Timer? _speechListenTimer;
  Timer? _speechSilenceTimer;
  Timer? _speechFinishTimer;

  /// C5.7 — awaited by the composer send arrow while capturing: the terminal
  /// speech event (final/empty/cancel) resolves it with the transcript to
  /// send (null when there is nothing usable to send).
  Completer<String?>? _speechSendCompleter;

  PlayOperationalStateViewModel? operational;
  PlayCommercialSummaryViewModel? commercial;
  PlayMultimodalSummaryViewModel? multimodal;
  PlayProposalSummaryViewModel? proposal;
  PlayLifecycleSummaryViewModel? lifecycle;
  PlayDailyOperationsViewModel? daily;
  PlayPreparationViewModel? preparation;
  PlayEventBrainViewModel? brain;
  PlayOrchestratorDebugViewModel? orchestrator;
  PlayContextMemoryDebugViewModel? contextMemory;
  PlayExecutiveTimelineDebugViewModel? executiveTimeline;
  PlayCrossModuleInsightsDebugViewModel? crossModuleInsights;
  PlayResponseBuilderDebugViewModel? playResponseBuilder;
  List<PlayRecommendationViewModel> recommendations = const [];
  List<PlayInsightViewModel> insights = const [];

  int _screenOpened = 0;
  int _messagesSent = 0;
  int _responsesReceived = 0;
  int _errorsShown = 0;
  int _emptyStatesShown = 0;
  int _operationalOpened = 0;
  int _commercialOpened = 0;
  int _multimodalOpened = 0;
  int _proposalOpened = 0;
  int _lifecycleOpened = 0;
  int _dailyOpened = 0;
  int _preparationOpened = 0;
  int _readinessViewed = 0;
  int _issuesViewed = 0;
  int _prepRecsViewed = 0;
  int _executiveOpened = 0;
  int _summaryViewed = 0;
  int _prioritiesViewed = 0;
  int _risksViewed = 0;
  int _conflictsViewed = 0;
  int _opportunitiesViewed = 0;
  int _execRecsViewed = 0;
  int _sessionStarted = 0;
  int _planBuilt = 0;
  int _modulesExecuted = 0;
  int _contextMerged = 0;
  int _sessionCompleted = 0;
  int _contextCreated = 0;
  int _contextResolved = 0;
  int _contextExpired = 0;
  int _contextCleared = 0;
  int _timelineGenerated = 0;
  int _timelineSorted = 0;
  int _timelineMerged = 0;
  int _timelineViewed = 0;
  int _insightsGenerated = 0;
  int _insightsGrouped = 0;
  int _insightsRanked = 0;
  int _insightsViewed = 0;
  int _responsesComposed = 0;
  int _sectionsComposed = 0;
  int _itemsComposed = 0;
  int _evidenceRefsLinked = 0;
  int _duplicateItemsCollapsed = 0;
  int _limitedResponses = 0;
  int _emptyBlueprints = 0;
  int _compositionFallbacks = 0;
  int _evidenceBundlesBuilt = 0;
  int _evidenceGroupsBuilt = 0;
  int _evidenceItemsBuilt = 0;
  int _duplicateEvidenceCollapsed = 0;
  int _linkIntentsEmitted = 0;
  int _sourceLinksResolved = 0;
  int _unavailableSources = 0;
  int _evidenceFallbacks = 0;
  int _evidencePanelsViewed = 0;
  int _evidenceItemsExpanded = 0;
  int _linkCoverageBundlesBuilt = 0;
  int _toolReferencesSeen = 0;
  int _toolReferencesAccepted = 0;
  int _toolReferencesRejected = 0;
  int _duplicateLinksCollapsed = 0;
  int _exactEvidenceAssociations = 0;
  int _consultedSourceLinks = 0;
  int _linkCoverageEmpty = 0;
  int _linkCoverageFallbacks = 0;
  int _linkCoveragePanelsViewed = 0;
  int _linkCoverageSourcesOpened = 0;
  int _turnIntegrityReportsBuilt = 0;
  int _turnIntegrityConsistent = 0;
  int _turnIntegrityLimited = 0;
  int _turnIntegrityInconsistent = 0;
  int _turnIntegrityIssuesBuilt = 0;
  int _turnIntegrityErrors = 0;
  int _turnIntegrityWarnings = 0;
  int _turnIntegrityFallbacks = 0;
  int _turnIntegrityPanelsViewed = 0;
  int _groundedContextPacksBuilt = 0;
  int _groundedContextEntriesBuilt = 0;
  int _groundedContextScalarsTotal = 0;
  int _groundedContextTruncatedEntries = 0;
  int _groundedContextTruncatedByBudget = 0;
  int _groundedContextDuplicatesCollapsed = 0;
  int _groundedContextContinuityRejected = 0;
  int _groundedContextMaterialSanitizations = 0;
  int _groundedContextSourcesIncluded = 0;
  int _groundedContextSourcesExcludedByBudget = 0;
  int _groundedContextIntegrityBlocked = 0;
  int _groundedContextPrerequisitesBlocked = 0;
  int _groundedContextFallbacks = 0;
  int _aiDisclosuresPrepared = 0;
  int _aiDisclosurePrerequisiteFailures = 0;
  int _aiDestinationRequired = 0;
  int _aiDestinationIneligible = 0;
  int _aiConsentFallbacks = 0;
  int _aiDisclosuresViewed = 0;
  int _aiConsentGranted = 0;
  int _aiConsentDenied = 0;
  int _aiConsentRevoked = 0;
  int _aiConsentInvalidated = 0;
  int _consentGeneration = 0;
  PlayAiConsentReceipt? _activeGrantedReceipt;
  final Map<String, PlayAiConsentReceipt> _decisionHistoryByMessage =
      <String, PlayAiConsentReceipt>{};
  final Set<String> _aiDisclosureViewedKeys = <String>{};
  bool _aiConsentDisposed = false;

  PlayAiAuthorizationLease? _activeAuthorizationLease;
  PlayConsentedRequestEnvelope? _activeConsentedEnvelope;
  String? _preparedConsentedRequestMessageId;
  bool _preparingConsentedRequest = false;

  late final LocalPlayAuthorizedLocalExecutionFacade _authorizedExecutionFacade;
  late final PlayAuthorizedLocalExecutionPort _authorizedExecutionPort;
  late final PlayAuthorizedLocalExecutionConsentProjectionAdapter
  _authorizedConsentProjectionAdapter;
  late final PlayAuthorizedLocalExecutionEnvelopeProjectionAdapter
  _authorizedEnvelopeProjectionAdapter;

  late final LocalPlayModelOutputIntegrityFacade _modelOutputIntegrityFacade;
  late final PlayModelOutputIntegrityProjectionAdapter
  _modelOutputIntegrityProjectionAdapter;

  /// FEATURE-025 — monotonic association seq (024→025).
  int _integrityAssociationSeqCounter = 0;
  final Map<String, int> _activeIntegrityAssociationByMessage = {};
  final Map<int, _PlayModelOutputIntegrityAssociation>
  _integrityAssociationBySeq = {};
  final Map<int, PlayModelOutputIntegrityExpectedContext>
  _expectedContextByExecutionSeq = {};

  bool _executingAuthorizedLocal = false;
  int _localExecutionSeq = 0;
  int? _activeLocalExecutionSeq;
  bool _authorizeConsumedThisFlight = false;

  int _providerHealthChecks = 0;
  int _providerInvocations = 0;
  int _localExecutionConsentsConsumed = 0;
  int _localExecutionsCompleted = 0;
  int _localExecutionProviderFailures = 0;
  int _localExecutionTimeouts = 0;
  int _localExecutionStaleDiscarded = 0;
  int _localExecutionDoubleClicksBlocked = 0;
  int _localExecutionRequestBuildFailures = 0;
  int _localExecutionProviderUnavailable = 0;

  LocalPlayConsentedRequestFacade get consentedRequestFacade =>
      _consentedRequestFacade;

  LocalPlayAuthorizedLocalExecutionFacade get authorizedExecutionFacade =>
      _authorizedExecutionFacade;
  LocalPlayModelOutputIntegrityFacade get modelOutputIntegrityFacade =>
      _modelOutputIntegrityFacade;

  bool get isExecutingAuthorizedLocal => _executingAuthorizedLocal;

  int get providerHealthChecks => _providerHealthChecks;
  int get providerInvocations => _providerInvocations;
  int get localExecutionConsentsConsumed => _localExecutionConsentsConsumed;
  int get localExecutionsCompleted => _localExecutionsCompleted;
  int get localExecutionProviderFailures => _localExecutionProviderFailures;
  int get localExecutionTimeouts => _localExecutionTimeouts;
  int get localExecutionStaleDiscarded => _localExecutionStaleDiscarded;
  int get localExecutionDoubleClicksBlocked =>
      _localExecutionDoubleClicksBlocked;

  PlayConsentedRequestObservation get consentedRequestObservation =>
      _consentedRequestFacade.snapshotObservation();

  PlayAiAuthorizationLease? get activeAuthorizationLease =>
      _activeAuthorizationLease;

  PlayConsentedRequestEnvelope? get activeConsentedEnvelope =>
      _activeConsentedEnvelope;

  int _decisionBriefsBuilt = 0;
  int _decisionBriefSectionsBuilt = 0;
  int _decisionBriefItemsBuilt = 0;
  int _decisionBriefEvidenceRefsLinked = 0;
  int _decisionBriefDuplicatesCollapsed = 0;
  int _decisionBriefPartial = 0;
  int _decisionBriefFallbacks = 0;
  int _decisionBriefsViewed = 0;
  int _decisionBriefItemsExpanded = 0;
  int _guidedFollowUpSetsBuilt = 0;
  int _guidedFollowUpsBuilt = 0;
  int _guidedFollowUpDuplicatesCollapsed = 0;
  int _guidedFollowUpLimitedSets = 0;
  int _guidedFollowUpEmptySets = 0;
  int _guidedFollowUpFallbacks = 0;
  int _guidedFollowUpsViewed = 0;
  int _guidedFollowUpsSelected = 0;
  String? _lastGuidedFollowUpSelectedMessageId;
  String? _lastGuidedFollowUpSelectedId;
  PlayFollowUpAnchor? _pendingAnchor;
  PlayFollowUpAnchor? _inFlightAnchor;
  int _anchorGeneration = 0;
  bool _restoredAfterFailure = false;

  /// Monotonic send-flight identity (separate from [anchorGeneration]).
  int _flightSeq = 0;

  /// Active send flight; null when idle / cleared / disposed.
  int? _activeFlightId;
  int _followUpContinuitiesAttached = 0;
  int _followUpContinuityNoPending = 0;
  int _followUpContinuityStale = 0;
  int _followUpContinuityMismatched = 0;
  int _followUpContinuityFallbacks = 0;
  int _followUpAnchorsArmed = 0;
  int _followUpAnchorsReplaced = 0;
  int _followUpAnchorsCancelled = 0;
  int _followUpAnchorsConsumed = 0;
  int _followUpAnchorsRestored = 0;
  int _followUpAnchorsStaleDiscarded = 0;
  int _followUpAnchorsMismatchDiscarded = 0;
  final Set<String> _resolvedEvidenceLinkKeys = <String>{};
  final Set<String> _linkCoverageViewedKeys = <String>{};
  final Set<(String, String)> _linkCoverageOpenedKeys = <(String, String)>{};
  final Set<String> _turnIntegrityViewedKeys = <String>{};
  final Set<String> _guidedFollowUpsViewedKeys = <String>{};
  final PlayEvidenceRouteResolver _evidenceRouteResolver =
      const PlayEvidenceRouteResolver();
  int _recsViewed = 0;

  /// FEATURE-023 — opening line follows the local clock. Greets only here (the
  /// conversation itself never reintroduces the assistant).
  ///
  /// The window is owned by [PlaySocialReplyComposer] so the screen and the
  /// pipeline can never greet differently: 05:00–11:59 / 12:00–17:59 / 18:00–04:59.
  static String greetingFor(DateTime now) =>
      '${PlaySocialReplyComposer.greetingFor(now)}!';

  /// Abertura do estado vazio: saudação curta conforme o relógio, com o nome
  /// **quando ele existe**. Sem nome cadastrado, a saudação vai sozinha —
  /// nada é inventado.
  static String welcomeGreetingAt(DateTime now, {String? name}) {
    final greeting = PlaySocialReplyComposer.greetingFor(now);
    final short = name?.trim();
    return short == null || short.isEmpty ? '$greeting.' : '$greeting, $short.';
  }

  /// Segunda linha da abertura: convite curto, no tom de quem senta do lado.
  static const String welcomePrompt = 'O que vamos preparar hoje?';

  /// Sugestões de conversa. Frases que o DJ realmente entende e responde, no
  /// mesmo tom de quem senta do lado — nunca nomes de recursos internos.
  static const suggestions = <String>[
    'Como está minha agenda hoje?',
    'O que eu tenho amanhã?',
    'Tenho algum conflito de horário?',
    'Como estão meus orçamentos?',
    'Quem são meus clientes?',
    'Qual o próximo passo?',
    'Falta alguma coisa para o evento?',
    'O que precisa da minha atenção?',
  ];

  AssistantCapabilities get capabilities => _capabilities;
  PlayConversationUiStatus get status => _status;
  String? get errorMessage => _errorMessage;
  bool get isSending => _sending;
  List<PlayMessageViewModel> get messages => List.unmodifiable(_messages);
  PlayLocalPhotoAttachment? get draftPhotoAttachment => _draftPhoto;
  String? get photoSessionId => _photoSessionId;
  String? get photoAttachError => _photoAttachError;
  bool get isPhotoBusy => _photoBusy;
  bool get canAttachLocalPhoto =>
      _capabilities.canPlayLocalPhotoAttach &&
      !_photoBusy &&
      !_sending &&
      !isSpeechBusy &&
      !_aiConsentDisposed &&
      _photoSessionId != null &&
      _photoPicker != null &&
      _photoStore != null &&
      _photoIngest != null;
  int get photoGeneration => _photoGeneration;

  PlayLocalSpeechUiStatus get speechStatus => _speechStatus;
  String? get speechPartialText => _speechPartial;
  String? get speechErrorMessage => _speechError;
  String? get speechSessionId => _speechSessionId;
  int get speechGeneration => _speechGeneration;
  PlayLocalSpeechComposerEdit? get pendingSpeechComposerEdit =>
      _pendingSpeechEdit;
  PlayLocalSpeechComposerAnchor? get speechComposerAnchor => _speechAnchor;

  bool get isSpeechBusy =>
      _speechStatus == PlayLocalSpeechUiStatus.requestingPermission ||
      _speechStatus == PlayLocalSpeechUiStatus.listening ||
      _speechStatus == PlayLocalSpeechUiStatus.processingFinalResult;

  bool get canStartLocalSpeech =>
      _capabilities.canPlayLocalSpeechInput &&
      (_speechPort?.isPlatformSupported ?? false) &&
      !isSpeechBusy &&
      !_sending &&
      !_photoBusy &&
      !_aiConsentDisposed;

  /// Observable cleanup future (tests await after dispose/clear).
  Future<void>? get photoCleanupFuture => _photoCleanupFuture;
  int get guidedFollowUpsViewedCount => _guidedFollowUpsViewed;
  int get guidedFollowUpsSelectedCount => _guidedFollowUpsSelected;
  String? get lastGuidedFollowUpSelectedMessageId =>
      _lastGuidedFollowUpSelectedMessageId;
  String? get lastGuidedFollowUpSelectedId => _lastGuidedFollowUpSelectedId;

  PlayFollowUpAnchor? get pendingFollowUpAnchor => _pendingAnchor;
  PlayFollowUpAnchor? get inFlightFollowUpAnchor => _inFlightAnchor;
  int get anchorGeneration => _anchorGeneration;
  bool get followUpRestoredAfterFailure => _restoredAfterFailure;
  int get followUpAnchorsArmedCount => _followUpAnchorsArmed;
  int get followUpAnchorsReplacedCount => _followUpAnchorsReplaced;
  int get followUpAnchorsCancelledCount => _followUpAnchorsCancelled;
  int get followUpAnchorsConsumedCount => _followUpAnchorsConsumed;
  int get followUpAnchorsRestoredCount => _followUpAnchorsRestored;
  int get followUpAnchorsStaleDiscardedCount => _followUpAnchorsStaleDiscarded;
  int get followUpAnchorsMismatchDiscardedCount =>
      _followUpAnchorsMismatchDiscarded;

  PlayFollowUpAnchorPhase get followUpAnchorPhase {
    if (_inFlightAnchor != null) return PlayFollowUpAnchorPhase.inFlight;
    if (_pendingAnchor != null && _restoredAfterFailure) {
      return PlayFollowUpAnchorPhase.restoredAfterFailure;
    }
    if (_pendingAnchor != null) return PlayFollowUpAnchorPhase.armed;
    return PlayFollowUpAnchorPhase.none;
  }

  /// Banner source: in-flight first, else pending.
  PlayFollowUpAnchor? get continuityBannerAnchor =>
      _inFlightAnchor ?? _pendingAnchor;

  PlayConversationViewModel get conversationViewModel =>
      PlayConversationViewModel(
        messages: messages,
        status: _status,
        errorMessage: _errorMessage,
        suggestions: suggestions,
      );

  List<PlayUiObservation> get uiObservations {
    final obs = _observer;
    if (obs is CollectingPlayUiObserver) {
      return List.unmodifiable(obs.records);
    }
    return const [];
  }

  /// Voz de resposta habilitada (TTS). O controle do cabeçalho lê daqui.
  bool get voiceRepliesEnabled => _voiceRepliesEnabled;

  /// `true` quando existe sintetizador nesta plataforma.
  bool get canSpeakReplies => (_voiceOutput?.isSupported ?? false);

  /// Liga/desliga a fala. Desligar interrompe o que estiver sendo dito —
  /// silenciar precisa ser imediato, não no fim da frase.
  void setVoiceRepliesEnabled(bool enabled) {
    if (_voiceRepliesEnabled == enabled) return;
    _voiceRepliesEnabled = enabled;
    if (!enabled) {
      unawaited(_voiceOutput?.stop());
    }
    notifyListeners();
  }

  /// Fala a resposta recém-produzida, já limpa de marcação Markdown.
  ///
  /// Silenciosa por contrato: qualquer falha de áudio deixa a conversa intacta.
  void _speakReply(String reply) {
    final output = _voiceOutput;
    if (output == null || !_voiceRepliesEnabled || !output.isSupported) return;
    final speakable = playVoiceTextForSpeech(reply);
    if (speakable.isEmpty) return;
    unawaited(output.speak(speakable));
  }

  Future<void> send(String raw) async {
    final displayText = raw.trim();
    final draftPhoto = _draftPhoto;
    final hasPhoto =
        _capabilities.canPlayLocalPhotoAttach && draftPhoto != null;
    if (displayText.isEmpty && !hasPhoto) return;
    if (_sending || _photoBusy || isSpeechBusy || _aiConsentDisposed) return;

    // Turno novo do usuário interrompe a fala anterior — é intenção dele.
    unawaited(_voiceOutput?.stop());

    final pipelineText = hasPhoto
        ? (displayText.isEmpty
              ? PlayLocalPhotoLimits.pipelineMarker
              : '$displayText ${PlayLocalPhotoLimits.pipelineMarker}')
        : displayText;

    _invalidateActiveLocalExecution();
    _sending = true;
    _status = PlayConversationUiStatus.sending;
    _errorMessage = null;
    _photoAttachError = null;
    _msgSeq++;
    final userMessageId = 'u-$_msgSeq';
    final now = _clock().toUtc();
    final userIndex = _messages.length;
    final boundPhoto = draftPhoto?.boundToMessage(userMessageId);
    _draftPhoto = null;
    _messages.add(
      PlayMessageViewModel(
        id: userMessageId,
        role: PlayMessageRole.user,
        text: displayText,
        createdAt: now,
        originLabel: 'usuário',
        localPhotoAttachment: boundPhoto,
      ),
    );
    _messagesSent++;

    // Capture flight snapshot (R2): move pending → inFlight.
    final flightAnchor = _pendingAnchor;
    final flightGen = _anchorGeneration;
    final originState = flightAnchor == null
        ? null
        : _computeOriginState(flightAnchor);
    final flightId = ++_flightSeq;
    _activeFlightId = flightId;
    _inFlightAnchor = flightAnchor;
    _pendingAnchor = null;
    _restoredAfterFailure = false;
    _record();
    notifyListeners();

    try {
      _msgSeq++;
      final playMessageId = 'p-$_msgSeq';
      final result = await _pipeline.process(
        pipelineText,
        playMessageId: playMessageId,
        userMessageId: userMessageId,
        followUpAnchor: flightAnchor,
        originState: originState,
      );
      // Stale flight (clear / newer send / dispose) — zero mutations.
      if (_activeFlightId != flightId) return;

      final replyText = hasPhoto && displayText.isEmpty
          ? PlayLocalPhotoLimits.uninterpretedReplyPt
          : result.replyText;

      final continuityResult = result.followUpContinuation;
      PlayFollowUpContinuation? attachedContinuation;

      if (continuityResult != null) {
        final o = continuityResult.observation;
        _followUpContinuitiesAttached = o.followUpContinuitiesAttached;
        _followUpContinuityNoPending = o.followUpContinuityNoPending;
        _followUpContinuityStale = o.followUpContinuityStale;
        _followUpContinuityMismatched = o.followUpContinuityMismatched;
        _followUpContinuityFallbacks = o.followUpContinuityFallbacks;
        attachedContinuation = _concludeFlight(
          status: continuityResult.status,
          continuation: continuityResult.continuation,
          flightAnchor: flightAnchor,
          flightGen: flightGen,
        );
      } else {
        _inFlightAnchor = null;
      }

      if (_activeFlightId != flightId) return;

      if (attachedContinuation != null &&
          userIndex < _messages.length &&
          _messages[userIndex].id == userMessageId) {
        _messages[userIndex] = _messages[userIndex].copyWith(
          followUpContinuation: attachedContinuation,
        );
      }

      _messages.add(
        PlayMessageViewModel(
          id: playMessageId,
          role: PlayMessageRole.play,
          text: replyText,
          createdAt: _clock().toUtc(),
          originLabel: 'DJ PRO AI',
          toolLabel: result.toolId,
          confidenceLabel: result.confidenceLabel,
          limitation: result.limitation,
          correlationId: result.correlationId,
          evidenceExplorer: result.evidenceExplorer,
          evidenceLinkCoverage: result.evidenceLinkCoverage,
          decisionBrief: result.decisionBrief,
          guidedFollowUps: result.guidedFollowUps,
          followUpContinuation: attachedContinuation,
          turnIntegrity: result.turnIntegrity,
          groundedContextPack: result.groundedContextPack,
          aiConsent: result.aiConsent,
          generatedImages: result.generatedImages,
        ),
      );
      // Voz: só depois da mensagem existir na conversa — o texto falado é
      // exatamente o que está na tela, nunca um resumo paralelo.
      _speakReply(replyText);
      if (result.operational != null) operational = result.operational;
      if (result.commercial != null) commercial = result.commercial;
      if (result.multimodal != null) multimodal = result.multimodal;
      if (result.proposal != null) {
        proposal = result.proposal;
        _proposalOpened++;
      }
      if (result.lifecycle != null) {
        lifecycle = result.lifecycle;
        _lifecycleOpened++;
      }
      if (result.daily != null) {
        daily = result.daily;
        _dailyOpened++;
      }
      if (result.preparation != null) {
        preparation = result.preparation;
        _preparationOpened++;
        if (preparation!.enabled && !preparation!.empty) {
          _readinessViewed++;
          if (preparation!.issues.isNotEmpty) _issuesViewed++;
          if (preparation!.recommendations.isNotEmpty) _prepRecsViewed++;
        }
      }
      if (result.brain != null) {
        brain = result.brain;
        _executiveOpened++;
        if (brain!.enabled && !brain!.empty) {
          _summaryViewed++;
          if (brain!.priorities.isNotEmpty) _prioritiesViewed++;
          if (brain!.risks.isNotEmpty) _risksViewed++;
          if (brain!.conflicts.isNotEmpty) _conflictsViewed++;
          if (brain!.opportunities.isNotEmpty) _opportunitiesViewed++;
          if (brain!.recommendations.isNotEmpty) _execRecsViewed++;
        }
      }
      if (result.orchestrator != null) {
        orchestrator = result.orchestrator;
        _sessionStarted++;
        if (orchestrator!.enabled && !orchestrator!.empty) {
          _planBuilt++;
          _modulesExecuted += orchestrator!.modules.length;
          _contextMerged++;
          _sessionCompleted++;
        }
      }
      if (result.contextMemory != null) {
        contextMemory = result.contextMemory;
        if (contextMemory!.contextCreated) _contextCreated++;
        if (contextMemory!.contextResolved) _contextResolved++;
        if (contextMemory!.contextExpired) _contextExpired++;
        if (contextMemory!.contextCleared) _contextCleared++;
      }
      if (result.executiveTimeline != null) {
        executiveTimeline = result.executiveTimeline;
        if (executiveTimeline!.generated) _timelineGenerated++;
        if (executiveTimeline!.sorted) _timelineSorted++;
        if (executiveTimeline!.merged) _timelineMerged++;
        if (executiveTimeline!.viewed) _timelineViewed++;
      }
      if (result.crossModuleInsights != null) {
        crossModuleInsights = result.crossModuleInsights;
        if (crossModuleInsights!.generated) _insightsGenerated++;
        if (crossModuleInsights!.grouped) _insightsGrouped++;
        if (crossModuleInsights!.ranked) _insightsRanked++;
        if (crossModuleInsights!.viewed) _insightsViewed++;
      }
      if (result.playResponseBuilderMetrics != null) {
        final m = result.playResponseBuilderMetrics!;
        if (m.composed || m.insufficientContext) {
          _responsesComposed++;
          _sectionsComposed += m.sectionCount;
          _itemsComposed += m.itemCount;
          _evidenceRefsLinked += m.evidenceRefCount;
          _duplicateItemsCollapsed += m.duplicateItemsCollapsed;
          if (m.limitationCount > 0) _limitedResponses++;
          if (m.empty) _emptyBlueprints++;
        }
        if (m.internalFallback) _compositionFallbacks++;
      }
      if (result.playResponseBuilder != null) {
        playResponseBuilder = result.playResponseBuilder;
      }
      if (result.evidenceExplorer != null) {
        final o = result.evidenceExplorer!.observation;
        _evidenceBundlesBuilt = o.evidenceBundlesBuilt;
        _evidenceGroupsBuilt = o.evidenceGroupsBuilt;
        _evidenceItemsBuilt = o.evidenceItemsBuilt;
        _duplicateEvidenceCollapsed = o.duplicateEvidenceCollapsed;
        _linkIntentsEmitted = o.linkIntentsEmitted;
        _unavailableSources = o.unavailableSources;
        _evidenceFallbacks = o.evidenceFallbacks;
      }
      if (result.evidenceLinkCoverage != null) {
        final o = result.evidenceLinkCoverage!.observation;
        _linkCoverageBundlesBuilt = o.linkCoverageBundlesBuilt;
        _toolReferencesSeen = o.toolReferencesSeen;
        _toolReferencesAccepted = o.toolReferencesAccepted;
        _toolReferencesRejected = o.toolReferencesRejected;
        _duplicateLinksCollapsed = o.duplicateLinksCollapsed;
        _exactEvidenceAssociations = o.exactEvidenceAssociations;
        _consultedSourceLinks = o.consultedSourceLinks;
        _linkCoverageEmpty = o.linkCoverageEmpty;
        _linkCoverageFallbacks = o.linkCoverageFallbacks;
      }
      if (result.decisionBrief != null) {
        final o = result.decisionBrief!.observation;
        _decisionBriefsBuilt = o.decisionBriefsBuilt;
        _decisionBriefSectionsBuilt = o.decisionBriefSectionsBuilt;
        _decisionBriefItemsBuilt = o.decisionBriefItemsBuilt;
        _decisionBriefEvidenceRefsLinked = o.decisionBriefEvidenceRefsLinked;
        _decisionBriefDuplicatesCollapsed = o.decisionBriefDuplicatesCollapsed;
        _decisionBriefPartial = o.decisionBriefPartial;
        _decisionBriefFallbacks = o.decisionBriefFallbacks;
      }
      if (result.guidedFollowUps != null) {
        final o = result.guidedFollowUps!.observation;
        _guidedFollowUpSetsBuilt = o.guidedFollowUpSetsBuilt;
        _guidedFollowUpsBuilt = o.guidedFollowUpsBuilt;
        _guidedFollowUpDuplicatesCollapsed =
            o.guidedFollowUpDuplicatesCollapsed;
        _guidedFollowUpLimitedSets = o.guidedFollowUpLimitedSets;
        _guidedFollowUpEmptySets = o.guidedFollowUpEmptySets;
        _guidedFollowUpFallbacks = o.guidedFollowUpFallbacks;
      }
      if (result.turnIntegrity != null) {
        final o = result.turnIntegrity!.observation;
        _turnIntegrityReportsBuilt = o.turnIntegrityReportsBuilt;
        _turnIntegrityConsistent = o.turnIntegrityConsistent;
        _turnIntegrityLimited = o.turnIntegrityLimited;
        _turnIntegrityInconsistent = o.turnIntegrityInconsistent;
        _turnIntegrityIssuesBuilt = o.turnIntegrityIssuesBuilt;
        _turnIntegrityErrors = o.turnIntegrityErrors;
        _turnIntegrityWarnings = o.turnIntegrityWarnings;
        _turnIntegrityFallbacks = o.turnIntegrityFallbacks;
      }
      if (result.groundedContextPack != null) {
        final o = result.groundedContextPack!.observation;
        _groundedContextPacksBuilt = o.packsBuilt;
        _groundedContextEntriesBuilt = o.entriesBuilt;
        _groundedContextScalarsTotal = o.scalarsTotal;
        _groundedContextTruncatedEntries = o.truncatedEntries;
        _groundedContextTruncatedByBudget = o.truncatedByBudget;
        _groundedContextDuplicatesCollapsed = o.duplicatesCollapsed;
        _groundedContextContinuityRejected = o.continuityRejected;
        _groundedContextMaterialSanitizations = o.materialSanitizations;
        _groundedContextSourcesIncluded = o.sourcesIncluded;
        _groundedContextSourcesExcludedByBudget = o.sourcesExcludedByBudget;
        _groundedContextIntegrityBlocked = o.integrityBlocked;
        _groundedContextPrerequisitesBlocked = o.prerequisitesBlocked;
        _groundedContextFallbacks = o.fallbacks;
      }
      if (result.aiConsent != null) {
        final o = result.aiConsent!.observation;
        _aiDisclosuresPrepared = o.aiDisclosuresPrepared;
        _aiDisclosurePrerequisiteFailures = o.aiDisclosurePrerequisiteFailures;
        _aiDestinationRequired = o.aiDestinationRequired;
        _aiDestinationIneligible = o.aiDestinationIneligible;
        _aiConsentFallbacks = o.aiConsentFallbacks;
        _invalidateActiveGrantIfContextChanged(result.aiConsent!);
      }
      if (result.recommendations.isNotEmpty) {
        recommendations = result.recommendations;
        _recsViewed++;
      }
      if (result.insights.isNotEmpty) {
        insights = result.insights;
        _insightsViewed++;
      }
      _responsesReceived++;
      _status = PlayConversationUiStatus.loaded;
      _sending = false;
      if (_activeFlightId == flightId) _activeFlightId = null;
      _record();
      notifyListeners();
    } catch (e) {
      // Stale flight — zero mutations (no status/error/messages/metrics/notify).
      if (_activeFlightId != flightId) return;
      _sending = false;
      _activeFlightId = null;
      _status = PlayConversationUiStatus.error;
      _errorMessage = 'Não foi possível processar a mensagem. Tente novamente.';
      // Pipeline threw before/without 018 facade — restore by R2 rules.
      _restoreFlightAfterFailure(
        flightAnchor: flightAnchor,
        flightGen: flightGen,
      );
      _msgSeq++;
      _messages.add(
        PlayMessageViewModel(
          id: 'e-$_msgSeq',
          role: PlayMessageRole.error,
          text: _errorMessage!,
          createdAt: _clock().toUtc(),
          statusLabel: 'error',
        ),
      );
      _errorsShown++;
      _record();
      notifyListeners();
    }
  }

  void applySuggestion(String suggestion) {
    send(suggestion);
  }

  /// FEATURE-024 — invalidate in-flight local execution (clear / dispose / new turn).
  void _invalidateActiveLocalExecution() {
    if (_activeLocalExecutionSeq != null) {
      _localExecutionStaleDiscarded++;
    }
    _clearProviderInvocationMark();
    _activeLocalExecutionSeq = null;
    _executingAuthorizedLocal = false;
    _authorizeConsumedThisFlight = false;
    _expectedContextByExecutionSeq.clear();
    _activeIntegrityAssociationByMessage.clear();
    _integrityAssociationBySeq.clear();
  }

  void clearConversation() {
    unawaited(_cancelLocalSpeechInternal(reason: 'clear', notify: false));
    _invalidateActiveLocalExecution();
    _invalidateActiveGrantFully();
    final sessionId = _photoSessionId;
    final draft = _draftPhoto;
    final messagePhotos = <PlayLocalPhotoAttachment>[
      for (final m in _messages)
        if (m.localPhotoAttachment != null) m.localPhotoAttachment!,
    ];
    final clearGeneration = ++_photoGeneration;
    _photoSessionId = null;
    _photoBusy = false;
    _draftPhoto = null;
    _photoAttachError = null;
    _messages.clear();
    _resolvedEvidenceLinkKeys.clear();
    _linkCoverageViewedKeys.clear();
    _linkCoverageOpenedKeys.clear();
    _turnIntegrityViewedKeys.clear();
    _guidedFollowUpsViewedKeys.clear();
    _aiDisclosureViewedKeys.clear();
    _decisionHistoryByMessage.clear();
    _consentGeneration++;
    _lastGuidedFollowUpSelectedMessageId = null;
    _lastGuidedFollowUpSelectedId = null;
    // FEATURE-018 — invalidate in-flight send (flight token); no restore / attach.
    _pendingAnchor = null;
    _inFlightAnchor = null;
    _activeFlightId = null;
    _restoredAfterFailure = false;
    _anchorGeneration++;
    operational = null;
    commercial = null;
    multimodal = null;
    proposal = null;
    lifecycle = null;
    daily = null;
    preparation = null;
    brain = null;
    orchestrator = null;
    contextMemory = null;
    executiveTimeline = null;
    crossModuleInsights = null;
    playResponseBuilder = null;
    recommendations = const [];
    insights = const [];
    _pipeline.clearContextMemory();
    _enqueuePhotoCleanup(() async {
      await _cleanupPhotosAsync(
        sessionId: sessionId,
        draft: draft,
        messagePhotos: messagePhotos,
        purgeWholeSession: true,
      );
      if (clearGeneration != _photoGeneration || _aiConsentDisposed) {
        return;
      }
      if (!_capabilities.canPlayLocalPhotoAttach || _photoStore == null) {
        return;
      }
      try {
        final created = await _photoStore.createSession(
          sessionId: _photoIdGenerator.nextSessionId(),
        );
        if (clearGeneration != _photoGeneration || _aiConsentDisposed) {
          await _photoStore.purgeSession(created);
          return;
        }
        _photoSessionId = created;
        if (!_aiConsentDisposed) notifyListeners();
      } catch (_) {
        if (clearGeneration == _photoGeneration && !_aiConsentDisposed) {
          _photoSessionId = null;
        }
      }
    });
    _contextCleared++;
    _errorMessage = null;
    _sending = false;
    _status = PlayConversationUiStatus.empty;
    _emptyStatesShown++;
    _record();
    notifyListeners();
  }

  void markEvidencePanelViewed() {
    _evidencePanelsViewed++;
    _record();
  }

  void markEvidenceItemExpanded() {
    _evidenceItemsExpanded++;
    _record();
  }

  void markDecisionBriefViewed() {
    _decisionBriefsViewed++;
    _record();
  }

  void markDecisionBriefItemExpanded() {
    _decisionBriefItemsExpanded++;
    _record();
  }

  /// FEATURE-017 — idempotent by messageId; call only when chips are mounted
  /// (`hasChips == true`). Never call for empty sets.
  void markGuidedFollowUpsViewed(String messageId) {
    if (!_guidedFollowUpsViewedKeys.add(messageId)) return;
    _guidedFollowUpsViewed++;
    _record();
  }

  /// FEATURE-017 — interaction only; never owns composer / FocusNode / send.
  void markGuidedFollowUpSelected({
    required String messageId,
    required String followUpId,
  }) {
    _lastGuidedFollowUpSelectedMessageId = messageId;
    _lastGuidedFollowUpSelectedId = followUpId;
    _guidedFollowUpsSelected++;
    _record();
  }

  /// FEATURE-018 — validate item in messages and arm/replace pending anchor.
  /// Safe during inFlight: updates pending only; leaves inFlight untouched.
  /// Cap off: no-op (017 may still fill composer).
  bool armFollowUpAnchor({
    required String sourceMessageId,
    required String followUpId,
  }) {
    if (!_capabilities.canPlayFollowUpContinuity) return false;
    final item = _lookupGuidedFollowUp(
      sourceMessageId: sourceMessageId,
      followUpId: followUpId,
    );
    if (item == null) return false;
    String? sourceCorrelationId;
    for (final m in _messages) {
      if (m.id == sourceMessageId) {
        sourceCorrelationId = m.correlationId;
        break;
      }
    }
    final anchor = PlayFollowUpAnchor.fromGuidedFollowUp(
      followUpId: item.id,
      sourceMessageId: item.messageId,
      kind: item.kind,
      triggers: item.triggers,
      sourceCorrelationId: sourceCorrelationId,
    );
    final replacing = _pendingAnchor != null || _inFlightAnchor != null;
    _pendingAnchor = anchor;
    _restoredAfterFailure = false;
    _anchorGeneration++;
    if (replacing) {
      _followUpAnchorsReplaced++;
    } else {
      _followUpAnchorsArmed++;
    }
    _record();
    notifyListeners();
    return true;
  }

  /// FEATURE-018 — remove pending association; does not clear composer.
  /// During inFlight: clears pending only, bumps generation (blocks restore).
  void cancelFollowUpAnchor() {
    if (_pendingAnchor == null && _inFlightAnchor == null) return;
    _pendingAnchor = null;
    _restoredAfterFailure = false;
    _anchorGeneration++;
    _followUpAnchorsCancelled++;
    _record();
    notifyListeners();
  }

  /// Presentation-only: counts a valid route once per occurrence
  /// (`messageId + evidenceItemId + kind + entityId`). Rebuild-safe.
  String? resolveEvidenceLink({
    required String messageId,
    required String evidenceItemId,
    PlayEvidenceLinkIntent? intent,
  }) {
    final route = _evidenceRouteResolver.resolve(intent);
    if (route == null || intent == null) return null;
    final key =
        '$messageId\u0000$evidenceItemId\u0000${intent.kind.name}\u0000${intent.entityId}';
    if (_resolvedEvidenceLinkKeys.add(key)) {
      _sourceLinksResolved++;
      _record();
    }
    return route;
  }

  /// FEATURE-019 — idempotent by messageId when panel has content.
  void markLinkCoveragePanelViewed(String messageId) {
    if (!_linkCoverageViewedKeys.add(messageId)) return;
    _linkCoveragePanelsViewed++;
    _record();
  }

  /// FEATURE-019 — pure route peek (no counters / no side effects).
  String? peekLinkCoverageRoute(PlayEvidenceLinkIntent? intent) =>
      _evidenceRouteResolver.resolve(intent);

  /// FEATURE-019 — count opened once per (messageId, sourceLinkId).
  /// Call only from Abrir origem onPressed after a non-null route exists.
  void markLinkCoverageSourceOpened({
    required String messageId,
    required String sourceLinkId,
  }) {
    if (!_linkCoverageOpenedKeys.add((messageId, sourceLinkId))) return;
    _linkCoverageSourcesOpened++;
    _record();
  }

  /// FEATURE-020 — count expandable panel open once per messageId.
  /// Call only when a functional panel transitions closed → open.
  void markTurnIntegrityPanelViewed(String messageId) {
    if (!_turnIntegrityViewedKeys.add(messageId)) return;
    _turnIntegrityPanelsViewed++;
    _record();
  }

  void markPanelOpened(String panel) {
    switch (panel) {
      case 'operational':
        _operationalOpened++;
        break;
      case 'commercial':
        _commercialOpened++;
        break;
      case 'multimodal':
        _multimodalOpened++;
        break;
      case 'proposal':
        _proposalOpened++;
        break;
      case 'lifecycle':
        _lifecycleOpened++;
        break;
      case 'daily':
        _dailyOpened++;
        break;
      case 'preparation':
        _preparationOpened++;
        _readinessViewed++;
        break;
      case 'executive':
      case 'brain':
        _executiveOpened++;
        _summaryViewed++;
        break;
    }
    _record();
  }

  void _record({int screenOpened = 0}) {
    if (screenOpened > 0) _screenOpened += screenOpened;
    _observer.record(
      PlayUiObservation(
        timestamp: _clock().toUtc(),
        screenOpened: _screenOpened,
        messagesSent: _messagesSent,
        responsesReceived: _responsesReceived,
        errorsShown: _errorsShown,
        emptyStatesShown: _emptyStatesShown,
        operationalPanelOpened: _operationalOpened,
        commercialPanelOpened: _commercialOpened,
        multimodalPanelOpened: _multimodalOpened,
        proposalPanelOpened: _proposalOpened,
        lifecyclePanelOpened: _lifecycleOpened,
        dailyPanelOpened: _dailyOpened,
        preparationOpened: _preparationOpened,
        readinessViewed: _readinessViewed,
        issuesViewed: _issuesViewed,
        preparationRecommendationsViewed: _prepRecsViewed,
        executiveOpened: _executiveOpened,
        summaryViewed: _summaryViewed,
        prioritiesViewed: _prioritiesViewed,
        risksViewed: _risksViewed,
        conflictsViewed: _conflictsViewed,
        opportunitiesViewed: _opportunitiesViewed,
        executiveRecommendationsViewed: _execRecsViewed,
        sessionStarted: _sessionStarted,
        planBuilt: _planBuilt,
        modulesExecuted: _modulesExecuted,
        contextMerged: _contextMerged,
        sessionCompleted: _sessionCompleted,
        contextCreated: _contextCreated,
        contextResolved: _contextResolved,
        contextExpired: _contextExpired,
        contextCleared: _contextCleared,
        timelineGenerated: _timelineGenerated,
        timelineSorted: _timelineSorted,
        timelineMerged: _timelineMerged,
        timelineViewed: _timelineViewed,
        insightsGenerated: _insightsGenerated,
        insightsGrouped: _insightsGrouped,
        insightsRanked: _insightsRanked,
        insightsViewed: _insightsViewed,
        recommendationsViewed: _recsViewed,
        responsesComposed: _responsesComposed,
        sectionsComposed: _sectionsComposed,
        itemsComposed: _itemsComposed,
        evidenceRefsLinked: _evidenceRefsLinked,
        duplicateItemsCollapsed: _duplicateItemsCollapsed,
        limitedResponses: _limitedResponses,
        emptyBlueprints: _emptyBlueprints,
        compositionFallbacks: _compositionFallbacks,
        evidenceBundlesBuilt: _evidenceBundlesBuilt,
        evidenceGroupsBuilt: _evidenceGroupsBuilt,
        evidenceItemsBuilt: _evidenceItemsBuilt,
        duplicateEvidenceCollapsed: _duplicateEvidenceCollapsed,
        linkIntentsEmitted: _linkIntentsEmitted,
        sourceLinksResolved: _sourceLinksResolved,
        unavailableSources: _unavailableSources,
        evidenceFallbacks: _evidenceFallbacks,
        evidencePanelsViewed: _evidencePanelsViewed,
        evidenceItemsExpanded: _evidenceItemsExpanded,
        decisionBriefsBuilt: _decisionBriefsBuilt,
        decisionBriefSectionsBuilt: _decisionBriefSectionsBuilt,
        decisionBriefItemsBuilt: _decisionBriefItemsBuilt,
        decisionBriefEvidenceRefsLinked: _decisionBriefEvidenceRefsLinked,
        decisionBriefDuplicatesCollapsed: _decisionBriefDuplicatesCollapsed,
        decisionBriefPartial: _decisionBriefPartial,
        decisionBriefFallbacks: _decisionBriefFallbacks,
        decisionBriefsViewed: _decisionBriefsViewed,
        decisionBriefItemsExpanded: _decisionBriefItemsExpanded,
        guidedFollowUpSetsBuilt: _guidedFollowUpSetsBuilt,
        guidedFollowUpsBuilt: _guidedFollowUpsBuilt,
        guidedFollowUpDuplicatesCollapsed: _guidedFollowUpDuplicatesCollapsed,
        guidedFollowUpLimitedSets: _guidedFollowUpLimitedSets,
        guidedFollowUpEmptySets: _guidedFollowUpEmptySets,
        guidedFollowUpFallbacks: _guidedFollowUpFallbacks,
        guidedFollowUpsViewed: _guidedFollowUpsViewed,
        guidedFollowUpsSelected: _guidedFollowUpsSelected,
        followUpContinuitiesAttached: _followUpContinuitiesAttached,
        followUpContinuityNoPending: _followUpContinuityNoPending,
        followUpContinuityStale: _followUpContinuityStale,
        followUpContinuityMismatched: _followUpContinuityMismatched,
        followUpContinuityFallbacks: _followUpContinuityFallbacks,
        followUpAnchorsArmed: _followUpAnchorsArmed,
        followUpAnchorsReplaced: _followUpAnchorsReplaced,
        followUpAnchorsCancelled: _followUpAnchorsCancelled,
        followUpAnchorsConsumed: _followUpAnchorsConsumed,
        followUpAnchorsRestored: _followUpAnchorsRestored,
        followUpAnchorsStaleDiscarded: _followUpAnchorsStaleDiscarded,
        followUpAnchorsMismatchDiscarded: _followUpAnchorsMismatchDiscarded,
        linkCoverageBundlesBuilt: _linkCoverageBundlesBuilt,
        toolReferencesSeen: _toolReferencesSeen,
        toolReferencesAccepted: _toolReferencesAccepted,
        toolReferencesRejected: _toolReferencesRejected,
        duplicateLinksCollapsed: _duplicateLinksCollapsed,
        exactEvidenceAssociations: _exactEvidenceAssociations,
        consultedSourceLinks: _consultedSourceLinks,
        linkCoverageEmpty: _linkCoverageEmpty,
        linkCoverageFallbacks: _linkCoverageFallbacks,
        linkCoveragePanelsViewed: _linkCoveragePanelsViewed,
        linkCoverageSourcesOpened: _linkCoverageSourcesOpened,
        turnIntegrityReportsBuilt: _turnIntegrityReportsBuilt,
        turnIntegrityConsistent: _turnIntegrityConsistent,
        turnIntegrityLimited: _turnIntegrityLimited,
        turnIntegrityInconsistent: _turnIntegrityInconsistent,
        turnIntegrityIssuesBuilt: _turnIntegrityIssuesBuilt,
        turnIntegrityErrors: _turnIntegrityErrors,
        turnIntegrityWarnings: _turnIntegrityWarnings,
        turnIntegrityFallbacks: _turnIntegrityFallbacks,
        turnIntegrityPanelsViewed: _turnIntegrityPanelsViewed,
        groundedContextPacksBuilt: _groundedContextPacksBuilt,
        groundedContextEntriesBuilt: _groundedContextEntriesBuilt,
        groundedContextScalarsTotal: _groundedContextScalarsTotal,
        groundedContextTruncatedEntries: _groundedContextTruncatedEntries,
        groundedContextTruncatedByBudget: _groundedContextTruncatedByBudget,
        groundedContextDuplicatesCollapsed: _groundedContextDuplicatesCollapsed,
        groundedContextContinuityRejected: _groundedContextContinuityRejected,
        groundedContextMaterialSanitizations:
            _groundedContextMaterialSanitizations,
        groundedContextSourcesIncluded: _groundedContextSourcesIncluded,
        groundedContextSourcesExcludedByBudget:
            _groundedContextSourcesExcludedByBudget,
        groundedContextIntegrityBlocked: _groundedContextIntegrityBlocked,
        groundedContextPrerequisitesBlocked:
            _groundedContextPrerequisitesBlocked,
        groundedContextFallbacks: _groundedContextFallbacks,
        aiDisclosuresPrepared: _aiDisclosuresPrepared,
        aiDisclosurePrerequisiteFailures: _aiDisclosurePrerequisiteFailures,
        aiDestinationRequired: _aiDestinationRequired,
        aiDestinationIneligible: _aiDestinationIneligible,
        aiConsentFallbacks: _aiConsentFallbacks,
        aiDisclosuresViewed: _aiDisclosuresViewed,
        aiConsentGranted: _aiConsentGranted,
        aiConsentDenied: _aiConsentDenied,
        aiConsentRevoked: _aiConsentRevoked,
        aiConsentInvalidated: _aiConsentInvalidated,
        consentedRequestsPrepared:
            consentedRequestObservation.consentedRequestsPrepared,
        authorizationLeasesIssued:
            consentedRequestObservation.authorizationLeasesIssued,
        requestSegmentsPrepared:
            consentedRequestObservation.requestSegmentsPrepared,
        requestScalarsPrepared:
            consentedRequestObservation.requestScalarsPrepared,
        requestPreparationPrerequisiteFailures:
            consentedRequestObservation.requestPreparationPrerequisiteFailures,
        requestConsentRequired:
            consentedRequestObservation.requestConsentRequired,
        requestDestinationIneligible:
            consentedRequestObservation.requestDestinationIneligible,
        requestPreparationReused:
            consentedRequestObservation.requestPreparationReused,
        requestPreparationFallbacks:
            consentedRequestObservation.requestPreparationFallbacks,
        requestPreparationsInvalidated:
            consentedRequestObservation.requestPreparationsInvalidated,
        requestPreparationsConsumed:
            consentedRequestObservation.requestPreparationsConsumed,
        requestPreparationRequested:
            consentedRequestObservation.requestPreparationRequested,
        providerHealthChecks: _providerHealthChecks,
        providerInvocations: _providerInvocations,
        localExecutionConsentsConsumed: _localExecutionConsentsConsumed,
        localExecutionsCompleted: _localExecutionsCompleted,
        localExecutionProviderFailures: _localExecutionProviderFailures,
        localExecutionTimeouts: _localExecutionTimeouts,
        localExecutionStaleDiscarded: _localExecutionStaleDiscarded,
        localExecutionDoubleClicksBlocked: _localExecutionDoubleClicksBlocked,
      ),
    );
  }

  PlayGuidedFollowUp? _lookupGuidedFollowUp({
    required String sourceMessageId,
    required String followUpId,
  }) {
    PlayMessageViewModel? origin;
    for (final m in _messages) {
      if (m.id == sourceMessageId) {
        origin = m;
        break;
      }
    }
    if (origin == null || origin.role != PlayMessageRole.play) return null;
    final result = origin.guidedFollowUps;
    if (result == null || !result.hasChips) return null;
    final items = result.followUps!.items;
    PlayGuidedFollowUp? found;
    var count = 0;
    for (final item in items) {
      if (item.id == followUpId) {
        count++;
        found = item;
      }
    }
    if (count != 1 || found == null) return null;
    if (found.messageId != sourceMessageId) return null;
    return found;
  }

  PlayFollowUpOriginState _computeOriginState(PlayFollowUpAnchor anchor) {
    PlayMessageViewModel? origin;
    for (final m in _messages) {
      if (m.id == anchor.sourceMessageId) {
        origin = m;
        break;
      }
    }
    if (origin == null || origin.role != PlayMessageRole.play) {
      return PlayFollowUpOriginState.stale;
    }
    final result = origin.guidedFollowUps;
    if (result == null || !result.hasChips) {
      return PlayFollowUpOriginState.stale;
    }
    final items = result.followUps!.items;
    PlayGuidedFollowUp? found;
    var count = 0;
    for (final item in items) {
      if (item.id == anchor.followUpId) {
        count++;
        found = item;
      }
    }
    if (count != 1 || found == null) {
      return PlayFollowUpOriginState.mismatched;
    }
    if (found.messageId != anchor.sourceMessageId) {
      return PlayFollowUpOriginState.mismatched;
    }
    if (found.kind != anchor.kind) {
      return PlayFollowUpOriginState.mismatched;
    }
    if (found.triggers.length != anchor.triggers.length) {
      return PlayFollowUpOriginState.mismatched;
    }
    for (var i = 0; i < found.triggers.length; i++) {
      if (found.triggers[i] != anchor.triggers[i]) {
        return PlayFollowUpOriginState.mismatched;
      }
    }
    return PlayFollowUpOriginState.available;
  }

  PlayFollowUpContinuation? _concludeFlight({
    required PlayFollowUpContinuationStatus status,
    required PlayFollowUpContinuation? continuation,
    required PlayFollowUpAnchor? flightAnchor,
    required int flightGen,
  }) {
    switch (status) {
      case PlayFollowUpContinuationStatus.attached:
        if (continuation == null) {
          _inFlightAnchor = null;
          return null;
        }
        _inFlightAnchor = null;
        _followUpAnchorsConsumed++;
        return continuation;
      case PlayFollowUpContinuationStatus.noPendingAnchor:
        _inFlightAnchor = null;
        return null;
      case PlayFollowUpContinuationStatus.staleAnchor:
        _inFlightAnchor = null;
        if (flightAnchor != null) _followUpAnchorsStaleDiscarded++;
        return null;
      case PlayFollowUpContinuationStatus.mismatchedAnchor:
        _inFlightAnchor = null;
        if (flightAnchor != null) _followUpAnchorsMismatchDiscarded++;
        return null;
      case PlayFollowUpContinuationStatus.capabilityDisabled:
        _inFlightAnchor = null;
        // Fail-closed discard when a captured anchor was present.
        return null;
      case PlayFollowUpContinuationStatus.internalFallback:
        _restoreFlightAfterFailure(
          flightAnchor: flightAnchor,
          flightGen: flightGen,
        );
        return null;
    }
  }

  void _restoreFlightAfterFailure({
    required PlayFollowUpAnchor? flightAnchor,
    required int flightGen,
  }) {
    _inFlightAnchor = null;
    if (flightAnchor == null) return;
    // Preserve a newer pending armed during inFlight.
    if (_pendingAnchor != null) return;
    if (_anchorGeneration != flightGen) return;
    _pendingAnchor = flightAnchor;
    _restoredAfterFailure = true;
    _followUpAnchorsRestored++;
  }

  int get consentGeneration => _consentGeneration;

  PlayAiConsentReceipt? get activeGrantedReceipt => _activeGrantedReceipt;

  /// Fail-closed: only true when the active receipt is fully valid now.
  bool get hasActiveGrantedConsent => isActiveGrantValidForCurrent();

  /// Last PLAY message id (consent context), even without disclosure.
  String? get currentConsentMessageId => _currentConsentContext()?.id;

  bool isCurrentConsentContext(String messageId) =>
      currentConsentMessageId == messageId;

  /// Idempotent by messageId|disclosureId; only when dialog opens.
  void markAiDisclosureViewed({
    required String messageId,
    required String disclosureId,
  }) {
    if (_aiConsentDisposed) return;
    if (!_capabilities.canPlayAiConsent) return;
    final msg = _playMessageById(messageId);
    if (msg == null) return;
    if (msg.aiConsent?.disclosure?.id != disclosureId) return;
    final key = '$messageId|$disclosureId';
    if (!_aiDisclosureViewedKeys.add(key)) return;
    _aiDisclosuresViewed++;
    _record();
    notifyListeners();
  }

  void denyAiConsent({required String messageId}) {
    if (_aiConsentDisposed) return;
    if (!_capabilities.canPlayAiConsent) return;
    final current = _currentConsentContext();
    if (current == null || current.id != messageId) return;
    final prepared = current.aiConsent;
    if (prepared == null || prepared.disclosure == null) return;
    if (!_isReauthorizableStatus(prepared.status)) return;
    if (!prepared.disclosure!.destination.isEligible) return;
    if (prepared.disclosure!.id.isEmpty) return;

    final disclosure = prepared.disclosure!;
    final receipt = const LocalPlayAiConsentEngine().buildReceipt(
      messageId: messageId,
      correlationId: disclosure.correlationId,
      disclosure: disclosure,
      consentGeneration: _consentGeneration,
      decision: PlayAiConsentDecision.denied,
    );
    _decisionHistoryByMessage[messageId] = receipt;
    _patchMessageConsent(
      messageId,
      status: PlayAiConsentStatus.consentDenied,
      disclosure: disclosure,
      receipt: receipt,
    );
    _aiConsentDenied++;
    _record();
    notifyListeners();
  }

  void grantAiConsentOnce({required String messageId}) {
    if (_aiConsentDisposed) return;
    if (!_capabilities.canPlayAiConsent) return;
    final current = _currentConsentContext();
    if (current == null || current.id != messageId) return;
    final prepared = current.aiConsent;
    if (prepared == null || prepared.disclosure == null) return;
    if (!_isReauthorizableStatus(prepared.status)) return;
    final disclosure = prepared.disclosure!;
    if (!disclosure.destination.isEligible) return;

    _invalidateActiveGrantFully();
    // FEATURE-024: bump generation before issuing a fresh grant.
    _consentGeneration++;

    final receipt = const LocalPlayAiConsentEngine().buildReceipt(
      messageId: messageId,
      correlationId: disclosure.correlationId,
      disclosure: disclosure,
      consentGeneration: _consentGeneration,
      decision: PlayAiConsentDecision.grantedOnce,
    );
    _activeGrantedReceipt = receipt;
    _decisionHistoryByMessage[messageId] = receipt;
    _patchMessageConsent(
      messageId,
      status: PlayAiConsentStatus.consentGranted,
      disclosure: disclosure,
      receipt: receipt,
    );
    _aiConsentGranted++;
    _record();
    notifyListeners();
  }

  void revokeAiConsent({required String messageId}) {
    if (_aiConsentDisposed) return;
    if (!_capabilities.canPlayAiConsent) return;
    final active = _activeGrantedReceipt;
    if (active == null || !active.isGrantedActive) return;
    if (active.messageId != messageId) return;

    final current = _currentConsentContext();
    if (current == null || current.id != messageId) return;
    final disclosure = current.aiConsent?.disclosure;
    if (disclosure == null) return;
    if (disclosure.id != active.disclosureId) return;
    if (disclosure.destinationId != active.destinationId) return;
    if (!isActiveGrantValidForCurrent()) return;

    final receipt = const LocalPlayAiConsentEngine().buildReceipt(
      messageId: messageId,
      correlationId: disclosure.correlationId,
      disclosure: disclosure,
      consentGeneration: _consentGeneration,
      decision: PlayAiConsentDecision.revoked,
    );
    _invalidatePreparedConsentedRequest();
    _activeGrantedReceipt = null;
    _decisionHistoryByMessage[messageId] = receipt;
    _patchMessageConsent(
      messageId,
      status: PlayAiConsentStatus.consentRevoked,
      disclosure: disclosure,
      receipt: receipt,
    );
    _aiConsentRevoked++;
    _record();
    notifyListeners();
  }

  bool isActiveGrantValidForCurrent() {
    final receipt = _activeGrantedReceipt;
    final current = _currentConsentContext();
    final d = current?.aiConsent?.disclosure;
    if (receipt == null || current == null || d == null) return false;
    return const LocalPlayAiConsentEngine().isActiveGrantValid(
      receipt: receipt,
      currentGeneration: _consentGeneration,
      currentMessageId: current.id,
      currentPackId: d.packId,
      currentDisclosureId: d.id,
      currentDestinationId: d.destinationId,
      currentBudgetVersion: d.budgetVersion,
    );
  }

  void _invalidateActiveGrantIfContextChanged(PlayAiConsentResult next) {
    final active = _activeGrantedReceipt;
    if (active == null || !active.isGrantedActive) return;
    final d = next.disclosure;
    if (d == null ||
        active.packId != d.packId ||
        active.disclosureId != d.id ||
        active.destinationId != d.destinationId) {
      _invalidateActiveGrantFully();
    }
  }

  /// Creates invalidated receipt, updates history + prior message UI.
  void _invalidateActiveGrantFully() {
    _invalidatePreparedConsentedRequest();
    final active = _activeGrantedReceipt;
    if (active == null || !active.isGrantedActive) {
      _activeGrantedReceipt = null;
      return;
    }
    final disclosure = _disclosureForMessage(active.messageId);
    if (disclosure == null) {
      _activeGrantedReceipt = null;
      _aiConsentInvalidated++;
      return;
    }
    final receipt = const LocalPlayAiConsentEngine().buildReceipt(
      messageId: active.messageId,
      correlationId: disclosure.correlationId,
      disclosure: disclosure,
      consentGeneration: _consentGeneration,
      decision: PlayAiConsentDecision.invalidated,
    );
    _decisionHistoryByMessage[active.messageId] = receipt;
    _patchMessageConsent(
      active.messageId,
      status: PlayAiConsentStatus.consentInvalidated,
      disclosure: disclosure,
      receipt: receipt,
    );
    _activeGrantedReceipt = null;
    _aiConsentInvalidated++;
  }

  /// Last PLAY message in the conversation, even without disclosure.
  PlayMessageViewModel? _currentConsentContext() {
    for (var i = _messages.length - 1; i >= 0; i--) {
      final m = _messages[i];
      if (m.role == PlayMessageRole.play) return m;
    }
    return null;
  }

  PlayMessageViewModel? _playMessageById(String messageId) {
    for (final m in _messages) {
      if (m.id == messageId && m.role == PlayMessageRole.play) return m;
    }
    return null;
  }

  PlayAiDisclosure? _disclosureForMessage(String messageId) {
    return _playMessageById(messageId)?.aiConsent?.disclosure;
  }

  /// Current disclosure may re-offer authorize after deny/revoke.
  /// Historical [consentInvalidated] never reauthorizes.
  bool _isReauthorizableStatus(PlayAiConsentStatus status) =>
      status == PlayAiConsentStatus.disclosureReady ||
      status == PlayAiConsentStatus.consentDenied ||
      status == PlayAiConsentStatus.consentRevoked ||
      status == PlayAiConsentStatus.consentConsumed;

  void _patchMessageConsent(
    String messageId, {
    required PlayAiConsentStatus status,
    required PlayAiDisclosure disclosure,
    required PlayAiConsentReceipt receipt,
  }) {
    for (var i = 0; i < _messages.length; i++) {
      final m = _messages[i];
      if (m.id != messageId) continue;
      final prev = m.aiConsent;
      _messages[i] = m.copyWith(
        aiConsent: PlayAiConsentResult(
          status: status,
          disclosure: disclosure,
          receipt: receipt,
          observation:
              prev?.observation ??
              const PlayAiConsentObservation(
                aiDisclosuresPrepared: 0,
                aiDisclosurePrerequisiteFailures: 0,
                aiDestinationRequired: 0,
                aiDestinationIneligible: 0,
                aiConsentFallbacks: 0,
                aiDisclosuresViewed: 0,
                aiConsentGranted: 0,
                aiConsentDenied: 0,
                aiConsentRevoked: 0,
                aiConsentInvalidated: 0,
              ),
        ),
      );
      return;
    }
  }

  bool get isPreparingConsentedRequest => _preparingConsentedRequest;

  bool get hasPreparedConsentedRequest {
    final lease = _activeAuthorizationLease;
    final envelope = _activeConsentedEnvelope;
    if (lease == null || envelope == null) return false;
    if (!hasActiveGrantedConsent) return false;
    final receipt = _activeGrantedReceipt!;
    return lease.isValidFor(
      receiptId: receipt.id,
      messageId: receipt.messageId,
      packId: receipt.packId,
      disclosureId: receipt.disclosureId,
      destinationId: receipt.destinationId,
      consentGeneration: receipt.consentGeneration,
      requestPolicyVersion: PlayConsentedRequestPolicy.requestPolicyVersion,
      instructionCatalogVersion:
          PlayConsentedRequestPolicy.instructionCatalogVersion,
      envelope: envelope,
    );
  }

  PlayConsentedRequestResult? consentedRequestForMessage(String messageId) =>
      _playMessageById(messageId)?.consentedRequest;

  /// Explicit UI gesture only — never called from the pipeline.
  void prepareConsentedAiRequest({required String messageId}) {
    if (_aiConsentDisposed) return;
    if (!_capabilities.canPlayConsentedRequestEnvelope) return;
    if (_sending || _preparingConsentedRequest) return;
    final current = _currentConsentContext();
    if (current == null || current.id != messageId) return;
    if (!hasActiveGrantedConsent) return;

    _preparingConsentedRequest = true;
    notifyListeners();
    try {
      PlayConsentedRequestResult result;
      try {
        final packResult = current.groundedContextPack;
        final packProj = packResult == null
            ? null
            : _packProjectionAdapter.project(
                packResult,
                playMessageId: messageId,
                correlationId: current.correlationId,
              );
        final disclosure = current.aiConsent?.disclosure;
        final consentProj = _consentProjectionAdapter.project(
          receipt: _activeGrantedReceipt,
          destinationKind: disclosure?.destination.kind,
          correlationId: disclosure?.correlationId,
        );

        result = _consentedRequestFacade.prepare(
          PlayConsentedRequestInput(
            playMessageId: messageId,
            activeConsentGeneration: _consentGeneration,
            packProjection: packProj,
            consentProjection: consentProj,
            existingLease: _activeAuthorizationLease,
            existingEnvelope: _activeConsentedEnvelope,
            correlationId: current.correlationId,
          ),
        );
      } catch (e) {
        // Adapters/input must never surface to UI — fallback + retry allowed.
        result = _consentedRequestFacade.captureFallback(e);
      }

      switch (result.status) {
        case PlayConsentedRequestStatus.prepared:
        case PlayConsentedRequestStatus.alreadyPrepared:
          _activeAuthorizationLease = result.lease;
          _activeConsentedEnvelope = result.envelope;
          _preparedConsentedRequestMessageId = messageId;
          _patchMessageConsentedRequest(messageId, result);
        case PlayConsentedRequestStatus.prerequisitesUnavailable:
          if (_activeAuthorizationLease != null ||
              _activeConsentedEnvelope != null) {
            _invalidatePreparedConsentedRequest();
          }
        case PlayConsentedRequestStatus.internalFallback:
          // No partial lease/envelope; surface status for observability/retry.
          _patchMessageConsentedRequest(messageId, result);
        case PlayConsentedRequestStatus.consentRequired:
        case PlayConsentedRequestStatus.destinationIneligible:
        case PlayConsentedRequestStatus.capabilityDisabled:
        case PlayConsentedRequestStatus.preparationInvalidated:
        case PlayConsentedRequestStatus.preparationConsumed:
          // Grant kept if still valid; no partial lease/envelope stored.
          break;
      }
      _record();
    } finally {
      _preparingConsentedRequest = false;
      notifyListeners();
    }
  }

  void _invalidatePreparedConsentedRequest() {
    if (_activeAuthorizationLease == null &&
        _activeConsentedEnvelope == null &&
        _preparedConsentedRequestMessageId == null) {
      return;
    }
    final msgId = _preparedConsentedRequestMessageId;
    _activeAuthorizationLease = null;
    _activeConsentedEnvelope = null;
    _preparedConsentedRequestMessageId = null;
    final invalidated = _consentedRequestFacade.markInvalidated();
    if (msgId != null) {
      _patchMessageConsentedRequest(msgId, invalidated);
    }
  }

  void _patchMessageConsentedRequest(
    String messageId,
    PlayConsentedRequestResult result,
  ) {
    for (var i = 0; i < _messages.length; i++) {
      final m = _messages[i];
      if (m.id != messageId) continue;
      _messages[i] = m.copyWith(consentedRequest: result);
      return;
    }
  }

  /// Explicit UI gesture only — never called from the pipeline.
  Future<void> executeAuthorizedLocalModel({required String messageId}) async {
    if (_aiConsentDisposed) return;
    if (!_capabilities.canPlayAuthorizedLocalModelExecution) return;
    if (_sending || _preparingConsentedRequest) return;
    if (_photoBusy || isSpeechBusy) return;
    if (_executingAuthorizedLocal) {
      _localExecutionDoubleClicksBlocked++;
      _record();
      notifyListeners();
      return;
    }
    final current = _currentConsentContext();
    if (current == null || current.id != messageId) return;
    if (!hasPreparedConsentedRequest) return;
    if (!hasActiveGrantedConsent) return;

    final disclosure = current.aiConsent?.disclosure;
    if (disclosure == null) return;

    final integrityAssociationSeq = _beginIntegrityAssociation(messageId);
    final integrityCorrelationId = current.correlationId;

    // Pre-build immutable consumption candidates (may throw → abort, no mutate).
    late final PlayAiConsentReceipt consumedReceipt;
    late final String consumedReceiptKey;
    late final PlayAuthorizedLocalInvocationAuthorization authToken;
    late final PlayAiConsentResult nextAiConsentResult;
    late final PlayConsentedRequestResult nextConsentedRequestResult;
    late final PlayMessageViewModel nextMessageCandidate;
    late final int messageIndex;
    try {
      messageIndex = _messages.indexWhere((m) => m.id == messageId);
      if (messageIndex < 0) return;
      consumedReceipt = const LocalPlayAiConsentEngine().buildReceipt(
        messageId: messageId,
        correlationId: disclosure.correlationId,
        disclosure: disclosure,
        consentGeneration: _consentGeneration,
        decision: PlayAiConsentDecision.consumed,
      );
      consumedReceiptKey = playAuthorizedLocalConsumedReceiptKey(
        consumedReceipt.id,
      );
      authToken = PlayAuthorizedLocalInvocationAuthorization(
        consumedReceiptKey: consumedReceiptKey,
      );
      nextAiConsentResult = PlayAiConsentResult(
        status: PlayAiConsentStatus.consentConsumed,
        disclosure: disclosure,
        receipt: consumedReceipt,
        observation:
            current.aiConsent?.observation ??
            const PlayAiConsentObservation(
              aiDisclosuresPrepared: 0,
              aiDisclosurePrerequisiteFailures: 0,
              aiDestinationRequired: 0,
              aiDestinationIneligible: 0,
              aiConsentFallbacks: 0,
              aiDisclosuresViewed: 0,
              aiConsentGranted: 0,
              aiConsentDenied: 0,
              aiConsentRevoked: 0,
              aiConsentInvalidated: 0,
            ),
      );
      nextConsentedRequestResult = PlayConsentedRequestResult(
        status: PlayConsentedRequestStatus.preparationConsumed,
        observation: _consentedRequestFacade
            .previewPreparationConsumedObservation(),
      );
      nextMessageCandidate = _messages[messageIndex].copyWith(
        aiConsent: nextAiConsentResult,
        consentedRequest: nextConsentedRequestResult,
      );
    } catch (e) {
      final fallback = _authorizedExecutionFacade.captureFallback(e);
      _patchMessageAuthorizedExecution(
        messageId,
        fallback,
        integrityAssociationSeq: integrityAssociationSeq,
        correlationId: integrityCorrelationId,
      );
      _record();
      notifyListeners();
      return;
    }

    final consentProj = _authorizedConsentProjectionAdapter.project(
      receipt: _activeGrantedReceipt,
      destinationKind: disclosure.destination.kind,
      correlationId: disclosure.correlationId,
    );
    final envelopeProj = _authorizedEnvelopeProjectionAdapter.project(
      envelope: _activeConsentedEnvelope,
      lease: _activeAuthorizationLease,
    );

    final build = _authorizedExecutionFacade.prepare(
      PlayAuthorizedLocalExecutionInput(
        playMessageId: messageId,
        activeConsentGeneration: _consentGeneration,
        consentProjection: consentProj,
        envelopeProjection: envelopeProj,
        correlationId: current.correlationId,
      ),
    );
    if (!build.isReadyToExecute) {
      final status =
          build.status ??
          PlayAuthorizedLocalExecutionStatus.prerequisitesUnavailable;
      final result = _authorizedExecutionFacade.terminalFromStatus(
        status: status,
        providerHealthChecks: _providerHealthChecks,
        providerInvocations: _providerInvocations,
        localExecutionConsentsConsumed: _localExecutionConsentsConsumed,
        localExecutionsCompleted: _localExecutionsCompleted,
        localExecutionProviderFailures: _localExecutionProviderFailures,
        localExecutionTimeouts: _localExecutionTimeouts,
        localExecutionStaleDiscarded: _localExecutionStaleDiscarded,
        localExecutionDoubleClicksBlocked: _localExecutionDoubleClicksBlocked,
        localExecutionRequestBuildFailures: _localExecutionRequestBuildFailures,
        localExecutionProviderUnavailable: _localExecutionProviderUnavailable,
      );
      _patchMessageAuthorizedExecution(
        messageId,
        result,
        integrityAssociationSeq: integrityAssociationSeq,
        correlationId: integrityCorrelationId,
      );
      _record();
      notifyListeners();
      return;
    }

    final payload = build.payload!;
    final integrityExpectedContext = PlayModelOutputIntegrityExpectedContext(
      planId: payload.plan.id,
      messageId: messageId,
      requestContentDigest: payload.requestContentDigest,
      promptScalarCount: payload.promptScalarCount,
      consumedReceiptKey: consumedReceiptKey,
    );
    final seq = ++_localExecutionSeq;
    _activeLocalExecutionSeq = seq;
    // Capture after payload closed, before provider — never rebuild later.
    _expectedContextByExecutionSeq[seq] = integrityExpectedContext;
    _bindIntegrityExecutionSeq(
      integrityAssociationSeq: integrityAssociationSeq,
      executionSeq: seq,
    );
    _authorizeConsumedThisFlight = false;
    _executingAuthorizedLocal = true;
    notifyListeners();

    try {
      _providerHealthChecks++;
      final health = await _authorizedExecutionPort.health();
      if (_activeLocalExecutionSeq != seq || _aiConsentDisposed) {
        // Flight already invalidated (clear/dispose/new turn) — no double-count.
        return;
      }
      if (health != PlayAuthorizedLocalProviderHealth.ready) {
        _localExecutionProviderUnavailable++;
        final result = _authorizedExecutionFacade.terminalFromStatus(
          status: PlayAuthorizedLocalExecutionStatus.providerUnavailable,
          providerHealthChecks: _providerHealthChecks,
          providerInvocations: _providerInvocations,
          localExecutionConsentsConsumed: _localExecutionConsentsConsumed,
          localExecutionsCompleted: _localExecutionsCompleted,
          localExecutionProviderFailures: _localExecutionProviderFailures,
          localExecutionTimeouts: _localExecutionTimeouts,
          localExecutionStaleDiscarded: _localExecutionStaleDiscarded,
          localExecutionDoubleClicksBlocked: _localExecutionDoubleClicksBlocked,
          localExecutionRequestBuildFailures:
              _localExecutionRequestBuildFailures,
          localExecutionProviderUnavailable: _localExecutionProviderUnavailable,
        );
        _patchMessageAuthorizedExecution(
          messageId,
          result,
          integrityAssociationSeq: integrityAssociationSeq,
          executionSeq: seq,
          expectedContext: integrityExpectedContext,
          correlationId: integrityCorrelationId,
        );
        return;
      }

      // Revalidate before execute.
      if (!hasPreparedConsentedRequest || !hasActiveGrantedConsent) {
        final result = _authorizedExecutionFacade.terminalFromStatus(
          status: PlayAuthorizedLocalExecutionStatus.staleDiscarded,
          providerHealthChecks: _providerHealthChecks,
          providerInvocations: _providerInvocations,
          localExecutionConsentsConsumed: _localExecutionConsentsConsumed,
          localExecutionsCompleted: _localExecutionsCompleted,
          localExecutionProviderFailures: _localExecutionProviderFailures,
          localExecutionTimeouts: _localExecutionTimeouts,
          localExecutionStaleDiscarded: ++_localExecutionStaleDiscarded,
          localExecutionDoubleClicksBlocked: _localExecutionDoubleClicksBlocked,
          localExecutionRequestBuildFailures:
              _localExecutionRequestBuildFailures,
          localExecutionProviderUnavailable: _localExecutionProviderUnavailable,
        );
        _patchMessageAuthorizedExecution(
          messageId,
          result,
          integrityAssociationSeq: integrityAssociationSeq,
          executionSeq: seq,
          expectedContext: integrityExpectedContext,
          correlationId: integrityCorrelationId,
        );
        return;
      }

      final outcomeRaw = await _authorizedExecutionPort.execute(
        payload: payload,
        executionSeq: seq,
        authorizeInvocation: (ctx) {
          // 1. Validate flight / message / grant / lease / envelope.
          if (_activeLocalExecutionSeq != seq) return null;
          if (_aiConsentDisposed) return null;
          if (ctx.executionSeq != seq) return null;
          if (ctx.messageId != messageId) return null;
          if (!hasPreparedConsentedRequest) return null;
          if (!hasActiveGrantedConsent) return null;
          final active = _activeGrantedReceipt;
          if (active == null || active.messageId != messageId) return null;
          if (messageIndex < 0 ||
              messageIndex >= _messages.length ||
              _messages[messageIndex].id != messageId) {
            return null;
          }

          // 2–3. One-shot check then mark BEFORE any mutation.
          if (_authorizeConsumedThisFlight) return null;
          _authorizeConsumedThisFlight = true;

          // 4. Apply pre-built full message candidate (no copyWith/digest/factory).
          _messages[messageIndex] = nextMessageCandidate;

          // 5. Clear active refs.
          _decisionHistoryByMessage[messageId] = consumedReceipt;
          _activeGrantedReceipt = null;
          _activeAuthorizationLease = null;
          _activeConsentedEnvelope = null;
          _preparedConsentedRequestMessageId = null;

          // 6. Metrics (no-throw).
          _consentedRequestFacade.notePreparationConsumed();
          _localExecutionConsentsConsumed++;

          // 7. Return pre-built typed token.
          return authToken;
        },
        onProviderInvocationStarted: () {
          if (_activeLocalExecutionSeq != seq) return;
          if (_providerInvocationsFlightMarked(seq)) return;
          _providerInvocations++;
          _markProviderInvocationsFlight(seq);
        },
      );

      if (_activeLocalExecutionSeq != seq || _aiConsentDisposed) {
        // Flight already invalidated (clear/dispose/new turn) — no double-count.
        return;
      }

      final outcome = _coerceOutcomeAgainstToken(
        outcome: outcomeRaw,
        consumed: _authorizeConsumedThisFlight,
        authToken: authToken,
        planId: payload.plan.id,
        messageId: messageId,
        requestContentDigest: payload.requestContentDigest,
        promptScalarCount: payload.promptScalarCount,
        providerInvocationStarted: _providerInvocationsFlightMarked(seq),
      );

      PlayAuthorizedLocalExecutionObservation
      obs() => _authorizedExecutionFacade.snapshotObservation(
        providerHealthChecks: _providerHealthChecks,
        providerInvocations: _providerInvocations,
        localExecutionConsentsConsumed: _localExecutionConsentsConsumed,
        localExecutionsCompleted: _localExecutionsCompleted,
        localExecutionProviderFailures: _localExecutionProviderFailures,
        localExecutionTimeouts: _localExecutionTimeouts,
        localExecutionStaleDiscarded: _localExecutionStaleDiscarded,
        localExecutionDoubleClicksBlocked: _localExecutionDoubleClicksBlocked,
        localExecutionRequestBuildFailures: _localExecutionRequestBuildFailures,
        localExecutionProviderUnavailable: _localExecutionProviderUnavailable,
      );

      switch (outcome.kind) {
        case PlayAuthorizedLocalPortOutcomeKind.completed:
          _localExecutionsCompleted++;
          _snapshotIntegrityExpectedFromValidatedOutcome(
            integrityAssociationSeq: integrityAssociationSeq,
            expectedContext: integrityExpectedContext,
            record: outcome.record,
            output: outcome.output,
          );
          _patchMessageAuthorizedExecution(
            messageId,
            PlayAuthorizedLocalExecutionResult(
              status: PlayAuthorizedLocalExecutionStatus.completed,
              record: outcome.record,
              output: outcome.output,
              observation: obs(),
            ),
            integrityAssociationSeq: integrityAssociationSeq,
            executionSeq: seq,
            expectedContext: integrityExpectedContext,
            correlationId: integrityCorrelationId,
          );
        case PlayAuthorizedLocalPortOutcomeKind.providerFailure:
          _localExecutionProviderFailures++;
          _snapshotIntegrityExpectedFromValidatedOutcome(
            integrityAssociationSeq: integrityAssociationSeq,
            expectedContext: integrityExpectedContext,
            record: outcome.record,
            output: null,
          );
          _patchMessageAuthorizedExecution(
            messageId,
            PlayAuthorizedLocalExecutionResult(
              status: PlayAuthorizedLocalExecutionStatus.providerFailure,
              record: outcome.record,
              observation: obs(),
              errorLabel: outcome.errorLabel,
            ),
            integrityAssociationSeq: integrityAssociationSeq,
            executionSeq: seq,
            expectedContext: integrityExpectedContext,
            correlationId: integrityCorrelationId,
          );
        case PlayAuthorizedLocalPortOutcomeKind.timedOut:
          _localExecutionTimeouts++;
          _snapshotIntegrityExpectedFromValidatedOutcome(
            integrityAssociationSeq: integrityAssociationSeq,
            expectedContext: integrityExpectedContext,
            record: outcome.record,
            output: null,
          );
          _patchMessageAuthorizedExecution(
            messageId,
            PlayAuthorizedLocalExecutionResult(
              status: PlayAuthorizedLocalExecutionStatus.timedOut,
              record: outcome.record,
              observation: obs(),
            ),
            integrityAssociationSeq: integrityAssociationSeq,
            executionSeq: seq,
            expectedContext: integrityExpectedContext,
            correlationId: integrityCorrelationId,
          );
        case PlayAuthorizedLocalPortOutcomeKind.authorizationDenied:
          _localExecutionStaleDiscarded++;
          _snapshotIntegrityExpectedFromValidatedOutcome(
            integrityAssociationSeq: integrityAssociationSeq,
            expectedContext: integrityExpectedContext,
            record: null,
            output: null,
          );
          _patchMessageAuthorizedExecution(
            messageId,
            PlayAuthorizedLocalExecutionResult(
              status: PlayAuthorizedLocalExecutionStatus.staleDiscarded,
              observation: obs(),
            ),
            integrityAssociationSeq: integrityAssociationSeq,
            executionSeq: seq,
            expectedContext: integrityExpectedContext,
            correlationId: integrityCorrelationId,
          );
        case PlayAuthorizedLocalPortOutcomeKind.promptBudgetExceeded:
          _snapshotIntegrityExpectedFromValidatedOutcome(
            integrityAssociationSeq: integrityAssociationSeq,
            expectedContext: integrityExpectedContext,
            record: null,
            output: null,
          );
          _patchMessageAuthorizedExecution(
            messageId,
            PlayAuthorizedLocalExecutionResult(
              status: PlayAuthorizedLocalExecutionStatus.promptBudgetExceeded,
              observation: obs(),
            ),
            integrityAssociationSeq: integrityAssociationSeq,
            executionSeq: seq,
            expectedContext: integrityExpectedContext,
            correlationId: integrityCorrelationId,
          );
        case PlayAuthorizedLocalPortOutcomeKind.requestBuildFailed:
          _localExecutionRequestBuildFailures++;
          _snapshotIntegrityExpectedFromValidatedOutcome(
            integrityAssociationSeq: integrityAssociationSeq,
            expectedContext: integrityExpectedContext,
            record: null,
            output: null,
          );
          _patchMessageAuthorizedExecution(
            messageId,
            PlayAuthorizedLocalExecutionResult(
              status: PlayAuthorizedLocalExecutionStatus.requestBuildFailed,
              observation: obs(),
              errorLabel: outcome.errorLabel,
            ),
            integrityAssociationSeq: integrityAssociationSeq,
            executionSeq: seq,
            expectedContext: integrityExpectedContext,
            correlationId: integrityCorrelationId,
          );
      }
    } catch (e) {
      if (_activeLocalExecutionSeq == seq && !_aiConsentDisposed) {
        final fallback = _authorizedExecutionFacade.captureFallback(e);
        // Fallback Result is built inside 024 facade — keep expected ''/''.
        _snapshotIntegrityExpectedFromValidatedOutcome(
          integrityAssociationSeq: integrityAssociationSeq,
          expectedContext: null,
          record: null,
          output: null,
        );
        _patchMessageAuthorizedExecution(
          messageId,
          fallback,
          integrityAssociationSeq: integrityAssociationSeq,
          executionSeq: seq,
          expectedContext: integrityExpectedContext,
          correlationId: integrityCorrelationId,
        );
      }
    } finally {
      // Ownership by executionSeq: clear/dispose may have invalidated this flight.
      // Never notify after dispose.
      _expectedContextByExecutionSeq.remove(seq);
      if (!_aiConsentDisposed && _activeLocalExecutionSeq == seq) {
        _clearProviderInvocationMark(seq);
        _activeLocalExecutionSeq = null;
        _executingAuthorizedLocal = false;
        _record();
        notifyListeners();
      }
    }
  }

  /// Fail-closed: after consume, outcome must match the typed token / plan.
  PlayAuthorizedLocalExecutionPortOutcome _coerceOutcomeAgainstToken({
    required PlayAuthorizedLocalExecutionPortOutcome outcome,
    required bool consumed,
    required PlayAuthorizedLocalInvocationAuthorization authToken,
    required String planId,
    required String messageId,
    required String requestContentDigest,
    required int promptScalarCount,
    required bool providerInvocationStarted,
  }) {
    if (!consumed) return outcome;
    if (_outcomeMatchesToken(
      outcome: outcome,
      authToken: authToken,
      planId: planId,
    )) {
      return outcome;
    }
    // Consent stays consumed; never attach untrusted output as completed.
    return PlayAuthorizedLocalExecutionPortOutcome(
      kind: PlayAuthorizedLocalPortOutcomeKind.providerFailure,
      record: PlayAuthorizedLocalExecutionRecord(
        planId: planId,
        messageId: messageId,
        requestContentDigest: requestContentDigest,
        promptScalarCount: promptScalarCount,
        outcomeKind: PlayAuthorizedLocalPortOutcomeKind.providerFailure,
        consentConsumed: true,
        providerInvoked: providerInvocationStarted,
        timeout: false,
        consumedReceiptKey: authToken.consumedReceiptKey,
      ),
      errorLabel: 'outcomeTokenMismatch',
    );
  }

  bool _outcomeMatchesToken({
    required PlayAuthorizedLocalExecutionPortOutcome outcome,
    required PlayAuthorizedLocalInvocationAuthorization authToken,
    required String planId,
  }) {
    final record = outcome.record;
    final output = outcome.output;
    switch (outcome.kind) {
      case PlayAuthorizedLocalPortOutcomeKind.completed:
        if (record == null || output == null) return false;
        if (record.outcomeKind != outcome.kind) return false;
        if (record.planId != planId) return false;
        if (record.consumedReceiptKey != authToken.consumedReceiptKey) {
          return false;
        }
        if (record.outputId != output.id) return false;
        if (!record.providerInvoked) return false;
        return true;
      case PlayAuthorizedLocalPortOutcomeKind.providerFailure:
        if (record == null || output != null) return false;
        if (record.outcomeKind != outcome.kind) return false;
        if (record.planId != planId) return false;
        if (record.consumedReceiptKey != authToken.consumedReceiptKey) {
          return false;
        }
        return true;
      case PlayAuthorizedLocalPortOutcomeKind.timedOut:
        if (record == null || output != null) return false;
        if (record.outcomeKind != outcome.kind) return false;
        if (record.planId != planId) return false;
        if (record.consumedReceiptKey != authToken.consumedReceiptKey) {
          return false;
        }
        if (!record.providerInvoked) return false;
        return true;
      case PlayAuthorizedLocalPortOutcomeKind.authorizationDenied:
      case PlayAuthorizedLocalPortOutcomeKind.promptBudgetExceeded:
      case PlayAuthorizedLocalPortOutcomeKind.requestBuildFailed:
        // After consume these kinds are unexpected → fail-closed.
        return false;
    }
  }

  /// Single active-flight mark (no unbounded growth).
  int? _providerInvocationMarkedSeq;

  bool _providerInvocationsFlightMarked(int seq) =>
      _providerInvocationMarkedSeq == seq;

  void _markProviderInvocationsFlight(int seq) {
    _providerInvocationMarkedSeq = seq;
  }

  void _clearProviderInvocationMark([int? seq]) {
    if (seq == null || _providerInvocationMarkedSeq == seq) {
      _providerInvocationMarkedSeq = null;
    }
  }

  int _beginIntegrityAssociation(String messageId) {
    final seq = ++_integrityAssociationSeqCounter;
    // Pre-execução: expected artifact IDs are empty until an execution bind.
    final association = _PlayModelOutputIntegrityAssociation(
      integrityAssociationSeq: seq,
      messageId: messageId,
      executionSeq: null,
      expectedRecordId: '',
      expectedOutputId: '',
    );
    _integrityAssociationBySeq[seq] = association;
    _activeIntegrityAssociationByMessage[messageId] = seq;
    // Bound: prune associations not referenced by active message map.
    if (_integrityAssociationBySeq.length > 32) {
      final live = _activeIntegrityAssociationByMessage.values.toSet();
      _integrityAssociationBySeq.removeWhere((k, _) => !live.contains(k));
    }
    return seq;
  }

  void _bindIntegrityExecutionSeq({
    required int integrityAssociationSeq,
    required int executionSeq,
  }) {
    final current = _integrityAssociationBySeq[integrityAssociationSeq];
    if (current == null) return;
    _integrityAssociationBySeq[integrityAssociationSeq] = current.copyWith(
      executionSeq: executionSeq,
    );
  }

  /// Snapshot expected artifact IDs from the validated port outcome / context
  /// *before* wrapping a [PlayAuthorizedLocalExecutionResult]. Never reads a Result.
  /// Missing ExpectedContext or absent artifacts → ''/'' (fail-closed ownership).
  void _snapshotIntegrityExpectedFromValidatedOutcome({
    required int integrityAssociationSeq,
    required PlayModelOutputIntegrityExpectedContext? expectedContext,
    required PlayAuthorizedLocalExecutionRecord? record,
    required PlayAuthorizedLocalExecutionOutput? output,
  }) {
    final current = _integrityAssociationBySeq[integrityAssociationSeq];
    if (current == null) return;
    if (expectedContext == null) {
      _integrityAssociationBySeq[integrityAssociationSeq] = current.copyWith(
        expectedRecordId: '',
        expectedOutputId: '',
      );
      return;
    }
    _integrityAssociationBySeq[integrityAssociationSeq] = current.copyWith(
      expectedRecordId: record?.id ?? '',
      expectedOutputId: output?.id ?? '',
    );
  }

  bool _isIntegrityAssociationCurrent({
    required int integrityAssociationSeq,
    required String messageId,
  }) {
    if (_aiConsentDisposed) return false;
    return _activeIntegrityAssociationByMessage[messageId] ==
        integrityAssociationSeq;
  }

  bool _validateIntegrityOwnership({
    required _PlayModelOutputIntegrityAssociation ownership,
    required PlayAuthorizedLocalExecutionResult result,
  }) {
    if (_aiConsentDisposed) return false;
    if (!_isIntegrityAssociationCurrent(
      integrityAssociationSeq: ownership.integrityAssociationSeq,
      messageId: ownership.messageId,
    )) {
      return false;
    }
    if (ownership.executionSeq != null &&
        _activeLocalExecutionSeq != ownership.executionSeq) {
      return false;
    }
    if ((result.record?.id ?? '') != ownership.expectedRecordId) {
      return false;
    }
    if ((result.output?.id ?? '') != ownership.expectedOutputId) {
      return false;
    }
    return _messages.any((m) => m.id == ownership.messageId);
  }

  void _patchMessageAuthorizedExecution(
    String messageId,
    PlayAuthorizedLocalExecutionResult result, {
    required int integrityAssociationSeq,
    int? executionSeq,
    PlayModelOutputIntegrityExpectedContext? expectedContext,
    String? correlationId,
  }) {
    _commitMessageAuthorizedExecution(
      messageId,
      result,
      integrityAssociationSeq: integrityAssociationSeq,
      executionSeq: executionSeq,
      expectedContext: expectedContext,
      correlationId: correlationId,
    );
  }

  void _commitMessageAuthorizedExecution(
    String messageId,
    PlayAuthorizedLocalExecutionResult result, {
    required int integrityAssociationSeq,
    int? executionSeq,
    PlayModelOutputIntegrityExpectedContext? expectedContext,
    String? correlationId,
  }) {
    final stored = _integrityAssociationBySeq[integrityAssociationSeq];
    if (stored == null || stored.messageId != messageId) return;

    final boundExecutionSeq = executionSeq ?? stored.executionSeq;
    // Expected IDs must already be snapshotted independently (never from result).
    final ownership = stored.copyWith(executionSeq: boundExecutionSeq);
    _integrityAssociationBySeq[integrityAssociationSeq] = ownership;

    bool ownershipOk() =>
        _validateIntegrityOwnership(ownership: ownership, result: result);

    // Cap off → legacy 024 only; facade 0×.
    if (!_capabilities.canPlayModelOutputIntegrity) {
      if (!ownershipOk()) return;
      for (var i = 0; i < _messages.length; i++) {
        if (_messages[i].id != messageId) continue;
        if (!ownershipOk()) return;
        _messages[i] = _messages[i].copyWith(
          authorizedLocalExecution: result,
          clearModelOutputIntegrity: true,
        );
        return;
      }
      return;
    }

    // Gate 1 — before adapter.
    if (!ownershipOk()) return;

    final projectionOutcome = _modelOutputIntegrityProjectionAdapter.adapt(
      messageId: messageId,
      execution: result,
      context: expectedContext,
    );

    // Gate 2 — before facade.
    if (!ownershipOk()) return;

    final messageKey = playModelOutputIntegrityMessageKey(messageId);
    final correlationKey = (correlationId == null || correlationId.isEmpty)
        ? ''
        : playModelOutputIntegrityCorrelationKey(correlationId);

    final integrity = _modelOutputIntegrityFacade.review(
      PlayModelOutputIntegrityInput(
        messageKey: messageKey,
        correlationKey: correlationKey,
        executionStatus: result.status,
        hasRecord: result.record != null,
        hasOutput: result.output != null,
        projectionOutcome: projectionOutcome,
      ),
    );

    // Gate 3 — after facade.
    if (!ownershipOk()) return;

    // Gate 4 — immediately before atomic patch.
    if (!ownershipOk()) return;

    for (var i = 0; i < _messages.length; i++) {
      if (_messages[i].id != messageId) continue;
      if (!ownershipOk()) return;
      _messages[i] = _messages[i].copyWith(
        authorizedLocalExecution: result,
        modelOutputIntegrity: integrity,
      );
      return;
    }
  }

  @override
  void dispose() {
    _aiConsentDisposed = true;
    _sending = false;
    _activeFlightId = null;
    unawaited(_cancelLocalSpeechInternal(reason: 'dispose', notify: false));
    unawaited(_voiceOutput?.stop());
    unawaited(_speechEventSub?.cancel());
    _speechEventSub = null;
    final speechPort = _speechPort;
    if (speechPort != null) {
      unawaited(speechPort.disposeSession());
    }
    _invalidateActiveLocalExecution();
    _invalidateActiveGrantFully();
    _decisionHistoryByMessage.clear();
    _consentGeneration++;
    _photoGeneration++;
    final sessionId = _photoSessionId;
    final draft = _draftPhoto;
    final messagePhotos = <PlayLocalPhotoAttachment>[
      for (final m in _messages)
        if (m.localPhotoAttachment != null) m.localPhotoAttachment!,
    ];
    _draftPhoto = null;
    _photoAttachError = null;
    _photoBusy = false;
    _photoSessionId = null;
    _enqueuePhotoCleanup(() async {
      await _cleanupPhotosAsync(
        sessionId: sessionId,
        draft: draft,
        messagePhotos: messagePhotos,
        purgeWholeSession: true,
      );
    });
    super.dispose();
  }

  void _bootstrapPhotoSession() {
    final bootstrapGeneration = _photoGeneration;
    _enqueuePhotoCleanup(() async {
      final store = _photoStore;
      if (store == null) return;
      String? created;
      try {
        created = await store.createSession(
          sessionId: _photoIdGenerator.nextSessionId(),
        );
        if (bootstrapGeneration != _photoGeneration || _aiConsentDisposed) {
          await store.purgeSession(created);
          return;
        }
        _photoSessionId = created;
        await store.purgeOrphans(
          currentSessionId: created,
          now: _clock().toUtc(),
        );
        if (bootstrapGeneration != _photoGeneration || _aiConsentDisposed) {
          final orphan = _photoSessionId;
          _photoSessionId = null;
          if (orphan != null) await store.purgeSession(orphan);
          return;
        }
        if (!_aiConsentDisposed) notifyListeners();
      } catch (_) {
        if (created != null &&
            (bootstrapGeneration != _photoGeneration || _aiConsentDisposed)) {
          await store.purgeSession(created);
          return;
        }
        if (bootstrapGeneration == _photoGeneration && !_aiConsentDisposed) {
          _photoAttachError = PlayLocalPhotoLimits.genericAttachFailurePt;
          notifyListeners();
        }
      }
    });
  }

  bool _isPhotoFlightCurrent({
    required int generation,
    required String sessionId,
    required int msgSeq,
  }) {
    return !_aiConsentDisposed &&
        generation == _photoGeneration &&
        sessionId == _photoSessionId &&
        msgSeq == _msgSeq;
  }

  void _enqueuePhotoCleanup(Future<void> Function() work) {
    final previous = _photoCleanupFuture;
    _photoCleanupFuture = () async {
      if (previous != null) {
        try {
          await previous;
        } catch (_) {}
      }
      await work();
    }();
  }

  Future<void> startLocalSpeech({
    required String composerText,
    required int selectionBase,
    required int selectionExtent,
  }) async {
    if (!canStartLocalSpeech) return;
    // Ouvir o usuário exige silêncio: o microfone não pode captar a própria
    // resposta que o DJ PRO AI estava falando.
    unawaited(_voiceOutput?.stop());
    final port = _speechPort!;
    final generation = ++_speechGeneration;
    final sessionId =
        'plss|${_speechSessionSeq++}|${_clock().toUtc().microsecondsSinceEpoch.toRadixString(16)}';
    final anchor = PlayLocalSpeechComposerAnchor.capture(
      sessionId: sessionId,
      text: composerText,
      baseOffset: selectionBase,
      extentOffset: selectionExtent,
    );

    _speechTerminalSeen = false;
    _speechSessionId = sessionId;
    _speechAnchor = anchor;
    _speechPartial = null;
    _speechError = null;
    _pendingSpeechEdit = null;
    _speechSendCompleter = null;
    _speechStatus = PlayLocalSpeechUiStatus.requestingPermission;
    notifyListeners();

    try {
      await port.start(sessionId: sessionId);
      if (!_isSpeechFlightCurrent(
        generation: generation,
        sessionId: sessionId,
      )) {
        unawaited(port.cancel(sessionId: sessionId));
        return;
      }
      _speechStatus = PlayLocalSpeechUiStatus.listening;
      _armSpeechListenTimers(generation: generation, sessionId: sessionId);
      notifyListeners();
    } on PlayLocalSpeechPermissionDeniedException catch (e) {
      if (!_isSpeechFlightCurrent(
        generation: generation,
        sessionId: sessionId,
      )) {
        return;
      }
      _resetSpeechSession(
        status: PlayLocalSpeechUiStatus.permissionDenied,
        error: e.message.isEmpty
            ? PlayLocalSpeechLimits.permissionDeniedPt
            : e.message,
      );
    } on PlayLocalSpeechOnDeviceUnavailableException catch (e) {
      if (!_isSpeechFlightCurrent(
        generation: generation,
        sessionId: sessionId,
      )) {
        return;
      }
      _resetSpeechSession(
        status: PlayLocalSpeechUiStatus.onDeviceUnavailable,
        error: e.message.isEmpty
            ? PlayLocalSpeechLimits.onDeviceUnavailablePt
            : e.message,
      );
    } on PlayLocalSpeechUnsupportedPlatformException catch (e) {
      if (!_isSpeechFlightCurrent(
        generation: generation,
        sessionId: sessionId,
      )) {
        return;
      }
      _resetSpeechSession(
        status: PlayLocalSpeechUiStatus.internalFallback,
        error: e.message.isEmpty
            ? PlayLocalSpeechLimits.unsupportedPlatformPt
            : e.message,
      );
    } on PlayLocalSpeechBusyException catch (e) {
      if (!_isSpeechFlightCurrent(
        generation: generation,
        sessionId: sessionId,
      )) {
        return;
      }
      _resetSpeechSession(
        status: PlayLocalSpeechUiStatus.internalFallback,
        error: e.message.isEmpty ? PlayLocalSpeechLimits.busyPt : e.message,
      );
    } on PlayLocalSpeechEngineException catch (e) {
      if (!_isSpeechFlightCurrent(
        generation: generation,
        sessionId: sessionId,
      )) {
        return;
      }
      _resetSpeechSession(
        status: PlayLocalSpeechUiStatus.internalFallback,
        error: e.message.isEmpty
            ? PlayLocalSpeechLimits.engineFailedPt
            : e.message,
      );
    } catch (_) {
      if (!_isSpeechFlightCurrent(
        generation: generation,
        sessionId: sessionId,
      )) {
        return;
      }
      _resetSpeechSession(
        status: PlayLocalSpeechUiStatus.internalFallback,
        error: PlayLocalSpeechLimits.genericFailedPt,
      );
    }
  }

  Future<void> finishLocalSpeech() async {
    final sessionId = _speechSessionId;
    final port = _speechPort;
    if (sessionId == null ||
        port == null ||
        _speechStatus != PlayLocalSpeechUiStatus.listening) {
      return;
    }
    final generation = _speechGeneration;
    _speechSilenceTimer?.cancel();
    _speechListenTimer?.cancel();
    _speechStatus = PlayLocalSpeechUiStatus.processingFinalResult;
    notifyListeners();
    try {
      await port.finish(sessionId: sessionId);
    } catch (_) {
      // Dart finish-wait still owns terminalization.
    }
    if (!_isSpeechFlightCurrent(generation: generation, sessionId: sessionId)) {
      return;
    }
    _speechFinishTimer?.cancel();
    _speechFinishTimer = Timer(PlayLocalSpeechLimits.finishWait, () {
      if (!_isSpeechFlightCurrent(
        generation: generation,
        sessionId: sessionId,
      )) {
        return;
      }
      if (_speechTerminalSeen) return;
      unawaited(port.cancel(sessionId: sessionId));
      _resetSpeechSession(
        status: PlayLocalSpeechUiStatus.timedOut,
        error: PlayLocalSpeechLimits.timedOutPt,
      );
    });
  }

  /// C5.7 — send-arrow conclusion for the integrated composer.
  ///
  /// Ends the active capture and resolves with the sanitized transcript when
  /// there is usable speech, or `null` for an empty recording / cancel /
  /// failure (the UI then shows the elegant "Nenhuma fala detectada." message
  /// and stays ready for a new attempt). The composer stays a single piece —
  /// no separate "Finalizar fala" control exists anymore.
  Future<String?> finishLocalSpeechForSend() async {
    final sessionId = _speechSessionId;
    final port = _speechPort;
    if (sessionId == null ||
        port == null ||
        _speechStatus != PlayLocalSpeechUiStatus.listening) {
      return null;
    }
    final generation = _speechGeneration;
    final completer = Completer<String?>();
    _speechSendCompleter = completer;
    _speechSilenceTimer?.cancel();
    _speechListenTimer?.cancel();
    _speechStatus = PlayLocalSpeechUiStatus.processingFinalResult;
    notifyListeners();
    try {
      await port.finish(sessionId: sessionId);
    } catch (_) {
      // Terminalization (final event or timeout) owns the completion.
    }
    if (!_isSpeechFlightCurrent(generation: generation, sessionId: sessionId)) {
      return completer.future;
    }
    _speechFinishTimer?.cancel();
    _speechFinishTimer = Timer(PlayLocalSpeechLimits.finishWait, () {
      if (!_isSpeechFlightCurrent(
        generation: generation,
        sessionId: sessionId,
      )) {
        return;
      }
      if (_speechTerminalSeen) return;
      unawaited(port.cancel(sessionId: sessionId));
      _resetSpeechSession(
        status: PlayLocalSpeechUiStatus.timedOut,
        error: PlayLocalSpeechLimits.timedOutPt,
      );
      if (!completer.isCompleted) completer.complete(null);
    });
    return completer.future;
  }

  Future<void> cancelLocalSpeech() async {
    await _cancelLocalSpeechInternal(reason: 'user', notify: true);
  }

  /// Safe cancel for app lifecycle (inactive / paused) and tests.
  Future<void> cancelLocalSpeechForLifecycle() async {
    await _cancelLocalSpeechInternal(reason: 'lifecycle', notify: true);
  }

  /// Presentation consumes the typed edit at most once.
  PlayLocalSpeechComposerEdit? consumePendingSpeechComposerEdit() {
    final edit = _pendingSpeechEdit;
    if (edit == null) return null;
    if (_lastSpeechEditAppliedSessionId == edit.sessionId) {
      _pendingSpeechEdit = null;
      _speechAnchor = null;
      return null;
    }
    _lastSpeechEditAppliedSessionId = edit.sessionId;
    _pendingSpeechEdit = null;
    _speechAnchor = null;
    return edit;
  }

  void _onSpeechEvent(PlayLocalSpeechEvent event) {
    if (_aiConsentDisposed) return;
    final sessionId = _speechSessionId;
    if (sessionId == null || event.sessionId != sessionId) return;
    if (_speechTerminalSeen && event.isTerminal) return;

    switch (event.type) {
      case PlayLocalSpeechEventType.started:
        if (_speechStatus == PlayLocalSpeechUiStatus.requestingPermission) {
          _speechStatus = PlayLocalSpeechUiStatus.listening;
          notifyListeners();
        }
      case PlayLocalSpeechEventType.partial:
        if (_speechStatus != PlayLocalSpeechUiStatus.listening &&
            _speechStatus != PlayLocalSpeechUiStatus.processingFinalResult) {
          return;
        }
        final sanitized = sanitizeSpeechText(event.text ?? '');
        if (sanitized.text.isEmpty) {
          // Empty sanitized partial must not cancel the initial silence timer.
          notifyListeners();
          return;
        }
        _speechPartial = sanitized.text;
        _speechSilenceTimer?.cancel();
        notifyListeners();
      case PlayLocalSpeechEventType.finalResult:
        _acceptSpeechTerminal(event);
      case PlayLocalSpeechEventType.noSpeech:
        _acceptSpeechTerminal(event);
      case PlayLocalSpeechEventType.cancelled:
        _acceptSpeechTerminal(event);
      case PlayLocalSpeechEventType.failed:
        _acceptSpeechTerminal(event);
    }
  }

  void _acceptSpeechTerminal(PlayLocalSpeechEvent event) {
    if (_speechTerminalSeen) return;
    _speechTerminalSeen = true;
    _clearSpeechTimers();
    final sessionId = event.sessionId;
    final generation = _speechGeneration;

    // C5.7 — the composer send arrow awaits the terminal transcript. When a
    // send-conclusion is pending, the terminal resolves it and no composer
    // edit is produced (the transcript is sent straight away).
    Completer<String?>? sendPending;
    if (_speechSendCompleter != null) {
      sendPending = _speechSendCompleter;
      _speechSendCompleter = null;
    }

    switch (event.type) {
      case PlayLocalSpeechEventType.finalResult:
        final raw = event.text ?? '';
        final sanitized = sanitizeSpeechText(raw);
        final truncated = sanitized.truncated || event.truncated;
        if (sanitized.text.isEmpty) {
          _speechAnchor = null;
          if (!sendPending!.isCompleted) sendPending.complete(null);
          _resetSpeechSession(
            status: PlayLocalSpeechUiStatus.noSpeechDetected,
            error: PlayLocalSpeechLimits.noSpeechDetectedPt,
          );
          return;
        }
        if (sendPending != null) {
          _speechPartial = null;
          _speechError = null;
          _speechSessionId = null;
          _speechStatus = PlayLocalSpeechUiStatus.ready;
          if (!sendPending.isCompleted) {
            sendPending.complete(sanitized.text);
          }
          if (!_aiConsentDisposed && generation == _speechGeneration) {
            notifyListeners();
          }
          return;
        }
        if (_lastSpeechEditAppliedSessionId != sessionId &&
            _pendingSpeechEdit == null) {
          final anchor = _speechAnchor;
          final offset = anchor == null
              ? 0
              : (anchor.hasExpandedSelection
                    ? anchor.extentOffset
                    : anchor.cursorOffset);
          _pendingSpeechEdit = PlayLocalSpeechComposerEdit(
            sessionId: sessionId,
            insertText: sanitized.text,
            insertionOffset: offset,
            truncated: truncated,
          );
        }
        _speechPartial = null;
        _speechError = null;
        _speechSessionId = null;
        _speechStatus = PlayLocalSpeechUiStatus.ready;
        if (!_aiConsentDisposed && generation == _speechGeneration) {
          notifyListeners();
        }
      case PlayLocalSpeechEventType.noSpeech:
        if (sendPending != null && !sendPending.isCompleted) {
          sendPending.complete(null);
        }
        _resetSpeechSession(
          status: PlayLocalSpeechUiStatus.noSpeechDetected,
          error: PlayLocalSpeechLimits.noSpeechDetectedPt,
        );
      case PlayLocalSpeechEventType.cancelled:
        if (sendPending != null && !sendPending.isCompleted) {
          sendPending.complete(null);
        }
        _resetSpeechSession(status: PlayLocalSpeechUiStatus.cancelled);
      case PlayLocalSpeechEventType.failed:
        if (sendPending != null && !sendPending.isCompleted) {
          sendPending.complete(null);
        }
        final code = event.code ?? '';
        if (code == 'permissionDenied') {
          _resetSpeechSession(
            status: PlayLocalSpeechUiStatus.permissionDenied,
            error: event.message?.isNotEmpty == true
                ? event.message
                : PlayLocalSpeechLimits.permissionDeniedPt,
          );
        } else if (code == 'onDeviceUnavailable') {
          _resetSpeechSession(
            status: PlayLocalSpeechUiStatus.onDeviceUnavailable,
            error: event.message?.isNotEmpty == true
                ? event.message
                : PlayLocalSpeechLimits.onDeviceUnavailablePt,
          );
        } else if (code == 'timedOut') {
          _resetSpeechSession(
            status: PlayLocalSpeechUiStatus.timedOut,
            error: PlayLocalSpeechLimits.timedOutPt,
          );
        } else {
          _resetSpeechSession(
            status: PlayLocalSpeechUiStatus.internalFallback,
            error: event.message?.isNotEmpty == true
                ? event.message
                : PlayLocalSpeechLimits.genericFailedPt,
          );
        }
      case PlayLocalSpeechEventType.started:
      case PlayLocalSpeechEventType.partial:
        break;
    }
  }

  Future<void> _cancelLocalSpeechInternal({
    required String reason,
    required bool notify,
  }) async {
    final sessionId = _speechSessionId;
    final port = _speechPort;
    final wasBusy = isSpeechBusy;
    _speechGeneration++;
    _clearSpeechTimers();
    if (sessionId != null && port != null && wasBusy) {
      try {
        await port.cancel(sessionId: sessionId);
      } catch (_) {}
    }
    _speechTerminalSeen = true;
    _speechSessionId = null;
    _speechAnchor = null;
    _speechPartial = null;
    final sendPending = _speechSendCompleter;
    _speechSendCompleter = null;
    if (sendPending != null && !sendPending.isCompleted) {
      sendPending.complete(null);
    }
    _pendingSpeechEdit = null;
    _lastSpeechEditAppliedSessionId = null;
    if (wasBusy || _speechStatus != PlayLocalSpeechUiStatus.idle) {
      _speechStatus = PlayLocalSpeechUiStatus.cancelled;
      _speechError = null;
    }
    // reason retained for flight invalidation only — never log transcript.
    assert(() {
      // ignore: unnecessary_statements
      reason;
      return true;
    }());
    if (notify && !_aiConsentDisposed) notifyListeners();
  }

  void _armSpeechListenTimers({
    required int generation,
    required String sessionId,
  }) {
    _clearSpeechTimers();
    _speechListenTimer = Timer(PlayLocalSpeechLimits.maxListen, () {
      if (!_isSpeechFlightCurrent(
        generation: generation,
        sessionId: sessionId,
      )) {
        return;
      }
      if (_speechStatus == PlayLocalSpeechUiStatus.listening) {
        unawaited(finishLocalSpeech());
      }
    });
    _speechSilenceTimer = Timer(PlayLocalSpeechLimits.initialSilence, () {
      if (!_isSpeechFlightCurrent(
        generation: generation,
        sessionId: sessionId,
      )) {
        return;
      }
      if (_speechStatus != PlayLocalSpeechUiStatus.listening) return;
      if (_speechPartial != null && _speechPartial!.isNotEmpty) return;
      // Invalidate session before native cancel so a late `cancelled` event
      // cannot overwrite noSpeechDetected.
      final port = _speechPort;
      _speechTerminalSeen = true;
      _speechGeneration++;
      _clearSpeechTimers();
      _speechSessionId = null;
      _speechAnchor = null;
      _speechPartial = null;
      _pendingSpeechEdit = null;
      if (port != null) {
        unawaited(port.cancel(sessionId: sessionId));
      }
      _speechStatus = PlayLocalSpeechUiStatus.noSpeechDetected;
      _speechError = PlayLocalSpeechLimits.noSpeechDetectedPt;
      if (!_aiConsentDisposed) notifyListeners();
    });
  }

  void _clearSpeechTimers() {
    _speechListenTimer?.cancel();
    _speechSilenceTimer?.cancel();
    _speechFinishTimer?.cancel();
    _speechListenTimer = null;
    _speechSilenceTimer = null;
    _speechFinishTimer = null;
  }

  bool _isSpeechFlightCurrent({
    required int generation,
    required String sessionId,
  }) {
    return !_aiConsentDisposed &&
        generation == _speechGeneration &&
        _speechSessionId == sessionId;
  }

  void _resetSpeechSession({
    required PlayLocalSpeechUiStatus status,
    String? error,
  }) {
    _clearSpeechTimers();
    _speechSessionId = null;
    _speechAnchor = null;
    _speechPartial = null;
    _speechStatus = status;
    _speechError = error;
    if (!_aiConsentDisposed) notifyListeners();
  }

  Future<void> attachLocalPhoto() async {
    if (!canAttachLocalPhoto) return;
    final picker = _photoPicker!;
    final ingest = _photoIngest!;
    final store = _photoStore!;
    final sessionId = _photoSessionId!;
    final generation = _photoGeneration;
    final msgSeq = _msgSeq;

    _photoBusy = true;
    _photoAttachError = null;
    notifyListeners();
    try {
      final pick = await picker.pick();
      if (!_isPhotoFlightCurrent(
        generation: generation,
        sessionId: sessionId,
        msgSeq: msgSeq,
      )) {
        return;
      }
      if (pick == null) {
        return;
      }
      final draftId = 'draft-${_clock().toUtc().microsecondsSinceEpoch}';
      final staged = await ingest.ingest(
        sessionId: sessionId,
        draftId: draftId,
        pick: pick,
      );
      if (!_isPhotoFlightCurrent(
        generation: generation,
        sessionId: sessionId,
        msgSeq: msgSeq,
      )) {
        await store.deleteAttachment(
          sessionId: sessionId,
          attachmentId: staged.attachmentId,
        );
        return;
      }
      final previous = _draftPhoto;
      _draftPhoto = staged;
      _photoAttachError = null;
      notifyListeners();
      if (previous != null) {
        await store.deleteAttachment(
          sessionId: sessionId,
          attachmentId: previous.attachmentId,
        );
      }
    } on PlayLocalPhotoException catch (e) {
      if (!_isPhotoFlightCurrent(
        generation: generation,
        sessionId: sessionId,
        msgSeq: msgSeq,
      )) {
        return;
      }
      _photoAttachError = e.messagePt;
    } catch (_) {
      if (!_isPhotoFlightCurrent(
        generation: generation,
        sessionId: sessionId,
        msgSeq: msgSeq,
      )) {
        return;
      }
      _photoAttachError = PlayLocalPhotoLimits.genericAttachFailurePt;
    } finally {
      if (!_aiConsentDisposed && generation == _photoGeneration) {
        _photoBusy = false;
        notifyListeners();
      }
    }
  }

  Future<void> removeDraftPhoto() async {
    if (_aiConsentDisposed || _photoBusy) return;
    final draft = _draftPhoto;
    final sessionId = _photoSessionId;
    final store = _photoStore;
    _draftPhoto = null;
    _photoAttachError = null;
    notifyListeners();
    if (draft != null && sessionId != null && store != null) {
      await store.deleteAttachment(
        sessionId: sessionId,
        attachmentId: draft.attachmentId,
      );
    }
  }

  /// Preview fail-closed for draft thumbnail read/decode failures.
  Future<void> discardBrokenDraftPhoto() async {
    if (_aiConsentDisposed) return;
    final draft = _draftPhoto;
    final sessionId = _photoSessionId;
    final store = _photoStore;
    if (draft == null) return;
    _draftPhoto = null;
    _photoAttachError = PlayLocalPhotoLimits.corruptImagePt;
    notifyListeners();
    if (sessionId != null && store != null) {
      await store.deleteAttachment(
        sessionId: sessionId,
        attachmentId: draft.attachmentId,
      );
    }
  }

  /// Preview fail-closed for a sent message thumbnail.
  Future<void> discardBrokenMessagePhoto(String messageId) async {
    if (_aiConsentDisposed) return;
    final store = _photoStore;
    final sessionId = _photoSessionId;
    PlayLocalPhotoAttachment? removed;
    for (var i = 0; i < _messages.length; i++) {
      final m = _messages[i];
      if (m.id != messageId) continue;
      removed = m.localPhotoAttachment;
      if (removed == null) return;
      _messages[i] = m.copyWith(clearLocalPhotoAttachment: true);
      break;
    }
    if (removed == null) return;
    _photoAttachError = PlayLocalPhotoLimits.corruptImagePt;
    notifyListeners();
    if (sessionId != null && store != null) {
      await store.deleteAttachment(
        sessionId: sessionId,
        attachmentId: removed.attachmentId,
      );
    }
  }

  Future<Uint8List?> readDraftThumbnailBytes() async {
    final draft = _draftPhoto;
    final sessionId = _photoSessionId;
    final store = _photoStore;
    if (draft == null || sessionId == null || store == null) return null;
    try {
      return await store.readThumbnailBytes(
        sessionId: sessionId,
        attachmentId: draft.attachmentId,
      );
    } catch (_) {
      return null;
    }
  }

  Future<Uint8List?> readMessageThumbnailBytes(String messageId) async {
    final store = _photoStore;
    final sessionId = _photoSessionId;
    if (store == null || sessionId == null) return null;
    for (final m in _messages) {
      final photo = m.localPhotoAttachment;
      if (m.id == messageId && photo != null) {
        try {
          return await store.readThumbnailBytes(
            sessionId: sessionId,
            attachmentId: photo.attachmentId,
          );
        } catch (_) {
          return null;
        }
      }
    }
    return null;
  }

  Future<void> _cleanupPhotosAsync({
    required String? sessionId,
    required PlayLocalPhotoAttachment? draft,
    required List<PlayLocalPhotoAttachment> messagePhotos,
    required bool purgeWholeSession,
  }) async {
    final store = _photoStore;
    if (store == null || sessionId == null) return;
    try {
      if (draft != null) {
        await store.deleteAttachment(
          sessionId: sessionId,
          attachmentId: draft.attachmentId,
        );
      }
      for (final photo in messagePhotos) {
        await store.deleteAttachment(
          sessionId: sessionId,
          attachmentId: photo.attachmentId,
        );
      }
      if (purgeWholeSession) {
        await store.purgeSession(sessionId);
      }
    } catch (_) {
      // Absorbed — orphan purge recovers leftovers.
    }
  }
}

/// FEATURE-025 — typed association ownership (raw IDs only in controller).
class _PlayModelOutputIntegrityAssociation {
  const _PlayModelOutputIntegrityAssociation({
    required this.integrityAssociationSeq,
    required this.messageId,
    required this.executionSeq,
    required this.expectedRecordId,
    required this.expectedOutputId,
  });

  final int integrityAssociationSeq;
  final String messageId;
  final int? executionSeq;
  final String expectedRecordId;
  final String expectedOutputId;

  _PlayModelOutputIntegrityAssociation copyWith({
    int? executionSeq,
    String? expectedRecordId,
    String? expectedOutputId,
  }) => _PlayModelOutputIntegrityAssociation(
    integrityAssociationSeq: integrityAssociationSeq,
    messageId: messageId,
    executionSeq: executionSeq ?? this.executionSeq,
    expectedRecordId: expectedRecordId ?? this.expectedRecordId,
    expectedOutputId: expectedOutputId ?? this.expectedOutputId,
  );
}
