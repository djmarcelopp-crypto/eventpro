import 'package:flutter/foundation.dart';

import '../../domain/play_evidence_explorer/play_evidence_explorer.dart';
import '../../services/assistant_capabilities.dart';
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
    PlayUiObserver? observer,
    DateTime Function()? clock,
  }) : _capabilities = capabilities,
       _clock = clock ?? DateTime.now,
       _observer = observer ?? const NoopPlayUiObserver() {
    _pipeline =
        pipeline ??
        PlayLocalPipeline(capabilities: capabilities, clock: _clock);
    _status = PlayConversationUiStatus.empty;
    _record(screenOpened: 1);
  }

  final AssistantCapabilities _capabilities;
  final DateTime Function() _clock;
  final PlayUiObserver _observer;
  late final PlayLocalPipeline _pipeline;

  final List<PlayMessageViewModel> _messages = [];
  PlayConversationUiStatus _status = PlayConversationUiStatus.initial;
  String? _errorMessage;
  bool _sending = false;
  int _msgSeq = 0;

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
  final Set<String> _resolvedEvidenceLinkKeys = <String>{};
  final Set<String> _guidedFollowUpsViewedKeys = <String>{};
  final PlayEvidenceRouteResolver _evidenceRouteResolver =
      const PlayEvidenceRouteResolver();
  int _recsViewed = 0;

  static const emptyGreeting =
      'Olá, eu sou o PLAY. Posso ajudar a organizar informações do evento, '
      'identificar pendências, riscos e oportunidades comerciais.';

  static const suggestions = <String>[
    'Resumir situação do evento',
    'Mostrar pendências',
    'Analisar riscos comerciais',
    'Mostrar oportunidades',
    'Consultar estado operacional',
    'Analisar uma descrição de foto ou áudio',
    'Falta alguma informação para a proposta?',
    'Posso enviar a proposta?',
    'Como está meu evento?',
    'Qual o próximo passo?',
    'Existe algum bloqueio?',
    'Como está meu dia?',
    'O que precisa da minha atenção?',
    'Qual evento é prioridade?',
    'Meu evento está pronto?',
    'Falta alguma coisa?',
    'Posso iniciar a montagem?',
    'Qual é a situação geral?',
    'O que mais preocupa hoje?',
    'Existe alguma inconsistência?',
    'Qual decisão devo tomar agora?',
    'Posso começar a montagem?',
    'Consulta múltipla do evento',
    'Consulta paralela comercial',
  ];

  AssistantCapabilities get capabilities => _capabilities;
  PlayConversationUiStatus get status => _status;
  String? get errorMessage => _errorMessage;
  bool get isSending => _sending;
  List<PlayMessageViewModel> get messages => List.unmodifiable(_messages);
  int get guidedFollowUpsViewedCount => _guidedFollowUpsViewed;
  int get guidedFollowUpsSelectedCount => _guidedFollowUpsSelected;
  String? get lastGuidedFollowUpSelectedMessageId =>
      _lastGuidedFollowUpSelectedMessageId;
  String? get lastGuidedFollowUpSelectedId => _lastGuidedFollowUpSelectedId;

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

  Future<void> send(String raw) async {
    final text = raw.trim();
    if (text.isEmpty) return;
    if (_sending) return;

    _sending = true;
    _status = PlayConversationUiStatus.sending;
    _errorMessage = null;
    _msgSeq++;
    final now = _clock().toUtc();
    _messages.add(
      PlayMessageViewModel(
        id: 'u-$_msgSeq',
        role: PlayMessageRole.user,
        text: text,
        createdAt: now,
        originLabel: 'usuário',
      ),
    );
    _messagesSent++;
    _record();
    notifyListeners();

    try {
      _msgSeq++;
      final playMessageId = 'p-$_msgSeq';
      final result = await _pipeline.process(
        text,
        playMessageId: playMessageId,
      );
      if (!_sending) return; // disposed mid-flight
      _messages.add(
        PlayMessageViewModel(
          id: playMessageId,
          role: PlayMessageRole.play,
          text: result.replyText,
          createdAt: _clock().toUtc(),
          originLabel: 'PLAY',
          toolLabel: result.toolId,
          confidenceLabel: result.confidenceLabel,
          limitation: result.limitation,
          correlationId: result.correlationId,
          evidenceExplorer: result.evidenceExplorer,
          decisionBrief: result.decisionBrief,
          guidedFollowUps: result.guidedFollowUps,
        ),
      );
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
        _guidedFollowUpDuplicatesCollapsed = o.guidedFollowUpDuplicatesCollapsed;
        _guidedFollowUpLimitedSets = o.guidedFollowUpLimitedSets;
        _guidedFollowUpEmptySets = o.guidedFollowUpEmptySets;
        _guidedFollowUpFallbacks = o.guidedFollowUpFallbacks;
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
      _record();
      notifyListeners();
    } catch (e) {
      _sending = false;
      _status = PlayConversationUiStatus.error;
      _errorMessage = 'Não foi possível processar a mensagem. Tente novamente.';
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

  void clearConversation() {
    _messages.clear();
    _resolvedEvidenceLinkKeys.clear();
    _guidedFollowUpsViewedKeys.clear();
    _lastGuidedFollowUpSelectedMessageId = null;
    _lastGuidedFollowUpSelectedId = null;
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
      ),
    );
  }

  @override
  void dispose() {
    _sending = false;
    super.dispose();
  }
}
