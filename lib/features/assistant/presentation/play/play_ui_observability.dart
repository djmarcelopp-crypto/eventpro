/// FEATURE-003 — UI observability counters (never logs message content).
class PlayUiObservation {
  const PlayUiObservation({
    required this.timestamp,
    required this.screenOpened,
    required this.messagesSent,
    required this.responsesReceived,
    required this.errorsShown,
    required this.emptyStatesShown,
    required this.operationalPanelOpened,
    required this.commercialPanelOpened,
    required this.multimodalPanelOpened,
    required this.proposalPanelOpened,
    required this.lifecyclePanelOpened,
    required this.dailyPanelOpened,
    required this.preparationOpened,
    required this.readinessViewed,
    required this.issuesViewed,
    required this.preparationRecommendationsViewed,
    required this.executiveOpened,
    required this.summaryViewed,
    required this.prioritiesViewed,
    required this.risksViewed,
    required this.conflictsViewed,
    required this.opportunitiesViewed,
    required this.executiveRecommendationsViewed,
    required this.sessionStarted,
    required this.planBuilt,
    required this.modulesExecuted,
    required this.contextMerged,
    required this.sessionCompleted,
    required this.contextCreated,
    required this.contextResolved,
    required this.contextExpired,
    required this.contextCleared,
    required this.timelineGenerated,
    required this.timelineSorted,
    required this.timelineMerged,
    required this.timelineViewed,
    required this.insightsGenerated,
    required this.insightsGrouped,
    required this.insightsRanked,
    required this.insightsViewed,
    required this.recommendationsViewed,
    required this.responsesComposed,
    required this.sectionsComposed,
    required this.itemsComposed,
    required this.evidenceRefsLinked,
    required this.duplicateItemsCollapsed,
    required this.limitedResponses,
    required this.emptyBlueprints,
    required this.compositionFallbacks,
    required this.evidenceBundlesBuilt,
    required this.evidenceGroupsBuilt,
    required this.evidenceItemsBuilt,
    required this.duplicateEvidenceCollapsed,
    required this.linkIntentsEmitted,
    required this.sourceLinksResolved,
    required this.unavailableSources,
    required this.evidenceFallbacks,
    required this.evidencePanelsViewed,
    required this.evidenceItemsExpanded,
    required this.decisionBriefsBuilt,
    required this.decisionBriefSectionsBuilt,
    required this.decisionBriefItemsBuilt,
    required this.decisionBriefEvidenceRefsLinked,
    required this.decisionBriefDuplicatesCollapsed,
    required this.decisionBriefPartial,
    required this.decisionBriefFallbacks,
    required this.decisionBriefsViewed,
    required this.decisionBriefItemsExpanded,
    required this.guidedFollowUpSetsBuilt,
    required this.guidedFollowUpsBuilt,
    required this.guidedFollowUpDuplicatesCollapsed,
    required this.guidedFollowUpLimitedSets,
    required this.guidedFollowUpEmptySets,
    required this.guidedFollowUpFallbacks,
    required this.guidedFollowUpsViewed,
    required this.guidedFollowUpsSelected,
    required this.followUpContinuitiesAttached,
    required this.followUpContinuityNoPending,
    required this.followUpContinuityStale,
    required this.followUpContinuityMismatched,
    required this.followUpContinuityFallbacks,
    required this.followUpAnchorsArmed,
    required this.followUpAnchorsReplaced,
    required this.followUpAnchorsCancelled,
    required this.followUpAnchorsConsumed,
    required this.followUpAnchorsRestored,
    required this.followUpAnchorsStaleDiscarded,
    required this.followUpAnchorsMismatchDiscarded,
    required this.linkCoverageBundlesBuilt,
    required this.toolReferencesSeen,
    required this.toolReferencesAccepted,
    required this.toolReferencesRejected,
    required this.duplicateLinksCollapsed,
    required this.exactEvidenceAssociations,
    required this.consultedSourceLinks,
    required this.linkCoverageEmpty,
    required this.linkCoverageFallbacks,
    required this.linkCoveragePanelsViewed,
    required this.linkCoverageSourcesOpened,
    required this.turnIntegrityReportsBuilt,
    required this.turnIntegrityConsistent,
    required this.turnIntegrityLimited,
    required this.turnIntegrityInconsistent,
    required this.turnIntegrityIssuesBuilt,
    required this.turnIntegrityErrors,
    required this.turnIntegrityWarnings,
    required this.turnIntegrityFallbacks,
    required this.turnIntegrityPanelsViewed,
    required this.groundedContextPacksBuilt,
    required this.groundedContextEntriesBuilt,
    required this.groundedContextScalarsTotal,
    required this.groundedContextTruncatedEntries,
    required this.groundedContextTruncatedByBudget,
    required this.groundedContextDuplicatesCollapsed,
    required this.groundedContextContinuityRejected,
    required this.groundedContextMaterialSanitizations,
    required this.groundedContextSourcesIncluded,
    required this.groundedContextSourcesExcludedByBudget,
    required this.groundedContextIntegrityBlocked,
    required this.groundedContextPrerequisitesBlocked,
    required this.groundedContextFallbacks,
    required this.aiDisclosuresPrepared,
    required this.aiDisclosurePrerequisiteFailures,
    required this.aiDestinationRequired,
    required this.aiDestinationIneligible,
    required this.aiConsentFallbacks,
    required this.aiDisclosuresViewed,
    required this.aiConsentGranted,
    required this.aiConsentDenied,
    required this.aiConsentRevoked,
    required this.aiConsentInvalidated,
    required this.consentedRequestsPrepared,
    required this.authorizationLeasesIssued,
    required this.requestSegmentsPrepared,
    required this.requestScalarsPrepared,
    required this.requestPreparationPrerequisiteFailures,
    required this.requestConsentRequired,
    required this.requestDestinationIneligible,
    required this.requestPreparationReused,
    required this.requestPreparationFallbacks,
    required this.requestPreparationsInvalidated,
    required this.requestPreparationsConsumed,
    required this.requestPreparationRequested,
    required this.providerHealthChecks,
    required this.providerInvocations,
    required this.localExecutionConsentsConsumed,
    required this.localExecutionsCompleted,
    required this.localExecutionProviderFailures,
    required this.localExecutionTimeouts,
    required this.localExecutionStaleDiscarded,
    required this.localExecutionDoubleClicksBlocked,
    this.durationMs,
  });

  final DateTime timestamp;
  final int screenOpened;
  final int messagesSent;
  final int responsesReceived;
  final int errorsShown;
  final int emptyStatesShown;
  final int operationalPanelOpened;
  final int commercialPanelOpened;
  final int multimodalPanelOpened;
  final int proposalPanelOpened;
  final int lifecyclePanelOpened;
  final int dailyPanelOpened;
  final int preparationOpened;
  final int readinessViewed;
  final int issuesViewed;
  final int preparationRecommendationsViewed;
  final int executiveOpened;
  final int summaryViewed;
  final int prioritiesViewed;
  final int risksViewed;
  final int conflictsViewed;
  final int opportunitiesViewed;
  final int executiveRecommendationsViewed;

  /// FEATURE-010 — PSO-008 counters (integrated PLAY path).
  final int sessionStarted;
  final int planBuilt;
  final int modulesExecuted;
  final int contextMerged;
  final int sessionCompleted;

  /// FEATURE-011 — CML-007 counters (integrated PLAY path).
  final int contextCreated;
  final int contextResolved;
  final int contextExpired;
  final int contextCleared;

  /// FEATURE-012 — ETL-007 counters (integrated PLAY path).
  final int timelineGenerated;
  final int timelineSorted;
  final int timelineMerged;
  final int timelineViewed;

  /// FEATURE-013 — CMI-008 counters (integrated PLAY path).
  final int insightsGenerated;
  final int insightsGrouped;
  final int insightsRanked;

  /// Commercial insights (FEATURE-003) + Cross Module Insights viewed.
  final int insightsViewed;
  final int recommendationsViewed;

  /// FEATURE-014 — PRB counters (integrated PLAY path).
  final int responsesComposed;
  final int sectionsComposed;
  final int itemsComposed;
  final int evidenceRefsLinked;
  final int duplicateItemsCollapsed;
  final int limitedResponses;
  final int emptyBlueprints;
  final int compositionFallbacks;

  /// FEATURE-015 — construction metrics (from facade; not interaction).
  final int evidenceBundlesBuilt;
  final int evidenceGroupsBuilt;
  final int evidenceItemsBuilt;
  final int duplicateEvidenceCollapsed;

  /// FEATURE-015 — construction (facade): intents emitted, not routes.
  final int linkIntentsEmitted;

  /// FEATURE-015 — presentation: valid routes resolved (idempotent).
  final int sourceLinksResolved;
  final int unavailableSources;
  final int evidenceFallbacks;

  /// FEATURE-015 — interaction metrics (UI only).
  final int evidencePanelsViewed;
  final int evidenceItemsExpanded;

  /// FEATURE-016 — construction metrics (from facade; not interaction).
  final int decisionBriefsBuilt;
  final int decisionBriefSectionsBuilt;
  final int decisionBriefItemsBuilt;
  final int decisionBriefEvidenceRefsLinked;
  final int decisionBriefDuplicatesCollapsed;
  final int decisionBriefPartial;
  final int decisionBriefFallbacks;

  /// FEATURE-016 — interaction metrics (UI only).
  final int decisionBriefsViewed;
  final int decisionBriefItemsExpanded;
  final int guidedFollowUpSetsBuilt;
  final int guidedFollowUpsBuilt;
  final int guidedFollowUpDuplicatesCollapsed;
  final int guidedFollowUpLimitedSets;
  final int guidedFollowUpEmptySets;
  final int guidedFollowUpFallbacks;
  final int guidedFollowUpsViewed;
  final int guidedFollowUpsSelected;
  final int followUpContinuitiesAttached;
  final int followUpContinuityNoPending;
  final int followUpContinuityStale;
  final int followUpContinuityMismatched;
  final int followUpContinuityFallbacks;
  final int followUpAnchorsArmed;
  final int followUpAnchorsReplaced;
  final int followUpAnchorsCancelled;
  final int followUpAnchorsConsumed;
  final int followUpAnchorsRestored;
  final int followUpAnchorsStaleDiscarded;
  final int followUpAnchorsMismatchDiscarded;

  /// FEATURE-019 — Evidence Link Coverage construction + interaction.
  final int linkCoverageBundlesBuilt;
  final int toolReferencesSeen;
  final int toolReferencesAccepted;
  final int toolReferencesRejected;
  final int duplicateLinksCollapsed;
  final int exactEvidenceAssociations;
  final int consultedSourceLinks;
  final int linkCoverageEmpty;
  final int linkCoverageFallbacks;
  final int linkCoveragePanelsViewed;
  final int linkCoverageSourcesOpened;

  /// FEATURE-020 — construction metrics (from facade).
  final int turnIntegrityReportsBuilt;
  final int turnIntegrityConsistent;
  final int turnIntegrityLimited;
  final int turnIntegrityInconsistent;
  final int turnIntegrityIssuesBuilt;
  final int turnIntegrityErrors;
  final int turnIntegrityWarnings;
  final int turnIntegrityFallbacks;

  /// FEATURE-020 — presentation: expandable panel viewed (idempotent).
  final int turnIntegrityPanelsViewed;

  /// FEATURE-021 — construction metrics only (no viewed / no transmission).
  final int groundedContextPacksBuilt;
  final int groundedContextEntriesBuilt;
  final int groundedContextScalarsTotal;
  final int groundedContextTruncatedEntries;
  final int groundedContextTruncatedByBudget;
  final int groundedContextDuplicatesCollapsed;
  final int groundedContextContinuityRejected;
  final int groundedContextMaterialSanitizations;
  final int groundedContextSourcesIncluded;
  final int groundedContextSourcesExcludedByBudget;
  final int groundedContextIntegrityBlocked;
  final int groundedContextPrerequisitesBlocked;
  final int groundedContextFallbacks;
  final int aiDisclosuresPrepared;
  final int aiDisclosurePrerequisiteFailures;
  final int aiDestinationRequired;
  final int aiDestinationIneligible;
  final int aiConsentFallbacks;
  final int aiDisclosuresViewed;
  final int aiConsentGranted;
  final int aiConsentDenied;
  final int aiConsentRevoked;
  final int aiConsentInvalidated;
  final int consentedRequestsPrepared;
  final int authorizationLeasesIssued;
  final int requestSegmentsPrepared;
  final int requestScalarsPrepared;
  final int requestPreparationPrerequisiteFailures;
  final int requestConsentRequired;
  final int requestDestinationIneligible;
  final int requestPreparationReused;
  final int requestPreparationFallbacks;
  final int requestPreparationsInvalidated;
  final int requestPreparationsConsumed;
  final int requestPreparationRequested;
  final int providerHealthChecks;
  final int providerInvocations;
  final int localExecutionConsentsConsumed;
  final int localExecutionsCompleted;
  final int localExecutionProviderFailures;
  final int localExecutionTimeouts;
  final int localExecutionStaleDiscarded;
  final int localExecutionDoubleClicksBlocked;
  final int? durationMs;

  Map<String, Object?> toDeterministicMap() => {
    'screenOpened': screenOpened,
    'messagesSent': messagesSent,
    'responsesReceived': responsesReceived,
    'errorsShown': errorsShown,
    'emptyStatesShown': emptyStatesShown,
    'operationalPanelOpened': operationalPanelOpened,
    'commercialPanelOpened': commercialPanelOpened,
    'multimodalPanelOpened': multimodalPanelOpened,
    'proposalPanelOpened': proposalPanelOpened,
    'lifecyclePanelOpened': lifecyclePanelOpened,
    'dailyPanelOpened': dailyPanelOpened,
    'preparationOpened': preparationOpened,
    'readinessViewed': readinessViewed,
    'issuesViewed': issuesViewed,
    'recommendationsViewed': preparationRecommendationsViewed,
    'executiveOpened': executiveOpened,
    'summaryViewed': summaryViewed,
    'prioritiesViewed': prioritiesViewed,
    'risksViewed': risksViewed,
    'conflictsViewed': conflictsViewed,
    'opportunitiesViewed': opportunitiesViewed,
    'executiveRecommendationsViewed': executiveRecommendationsViewed,
    'sessionStarted': sessionStarted,
    'planBuilt': planBuilt,
    'modulesExecuted': modulesExecuted,
    'contextMerged': contextMerged,
    'sessionCompleted': sessionCompleted,
    'contextCreated': contextCreated,
    'contextResolved': contextResolved,
    'contextExpired': contextExpired,
    'contextCleared': contextCleared,
    'timelineGenerated': timelineGenerated,
    'timelineSorted': timelineSorted,
    'timelineMerged': timelineMerged,
    'timelineViewed': timelineViewed,
    'insightsGenerated': insightsGenerated,
    'insightsGrouped': insightsGrouped,
    'insightsRanked': insightsRanked,
    'insightsViewed': insightsViewed,
    'recommendationsViewedPanel': recommendationsViewed,
    'responsesComposed': responsesComposed,
    'sectionsComposed': sectionsComposed,
    'itemsComposed': itemsComposed,
    'evidenceRefsLinked': evidenceRefsLinked,
    'duplicateItemsCollapsed': duplicateItemsCollapsed,
    'limitedResponses': limitedResponses,
    'emptyBlueprints': emptyBlueprints,
    'compositionFallbacks': compositionFallbacks,
    'evidenceBundlesBuilt': evidenceBundlesBuilt,
    'evidenceGroupsBuilt': evidenceGroupsBuilt,
    'evidenceItemsBuilt': evidenceItemsBuilt,
    'duplicateEvidenceCollapsed': duplicateEvidenceCollapsed,
    'linkIntentsEmitted': linkIntentsEmitted,
    'sourceLinksResolved': sourceLinksResolved,
    'unavailableSources': unavailableSources,
    'evidenceFallbacks': evidenceFallbacks,
    'evidencePanelsViewed': evidencePanelsViewed,
    'evidenceItemsExpanded': evidenceItemsExpanded,
    'decisionBriefsBuilt': decisionBriefsBuilt,
    'decisionBriefSectionsBuilt': decisionBriefSectionsBuilt,
    'decisionBriefItemsBuilt': decisionBriefItemsBuilt,
    'decisionBriefEvidenceRefsLinked': decisionBriefEvidenceRefsLinked,
    'decisionBriefDuplicatesCollapsed': decisionBriefDuplicatesCollapsed,
    'decisionBriefPartial': decisionBriefPartial,
    'decisionBriefFallbacks': decisionBriefFallbacks,
    'decisionBriefsViewed': decisionBriefsViewed,
    'decisionBriefItemsExpanded': decisionBriefItemsExpanded,
    'guidedFollowUpSetsBuilt': guidedFollowUpSetsBuilt,
    'guidedFollowUpsBuilt': guidedFollowUpsBuilt,
    'guidedFollowUpDuplicatesCollapsed': guidedFollowUpDuplicatesCollapsed,
    'guidedFollowUpLimitedSets': guidedFollowUpLimitedSets,
    'guidedFollowUpEmptySets': guidedFollowUpEmptySets,
    'guidedFollowUpFallbacks': guidedFollowUpFallbacks,
    'guidedFollowUpsViewed': guidedFollowUpsViewed,
    'guidedFollowUpsSelected': guidedFollowUpsSelected,
    'followUpContinuitiesAttached': followUpContinuitiesAttached,
    'followUpContinuityNoPending': followUpContinuityNoPending,
    'followUpContinuityStale': followUpContinuityStale,
    'followUpContinuityMismatched': followUpContinuityMismatched,
    'followUpContinuityFallbacks': followUpContinuityFallbacks,
    'followUpAnchorsArmed': followUpAnchorsArmed,
    'followUpAnchorsReplaced': followUpAnchorsReplaced,
    'followUpAnchorsCancelled': followUpAnchorsCancelled,
    'followUpAnchorsConsumed': followUpAnchorsConsumed,
    'followUpAnchorsRestored': followUpAnchorsRestored,
    'followUpAnchorsStaleDiscarded': followUpAnchorsStaleDiscarded,
    'followUpAnchorsMismatchDiscarded': followUpAnchorsMismatchDiscarded,
    'linkCoverageBundlesBuilt': linkCoverageBundlesBuilt,
    'toolReferencesSeen': toolReferencesSeen,
    'toolReferencesAccepted': toolReferencesAccepted,
    'toolReferencesRejected': toolReferencesRejected,
    'duplicateLinksCollapsed': duplicateLinksCollapsed,
    'exactEvidenceAssociations': exactEvidenceAssociations,
    'consultedSourceLinks': consultedSourceLinks,
    'linkCoverageEmpty': linkCoverageEmpty,
    'linkCoverageFallbacks': linkCoverageFallbacks,
    'linkCoveragePanelsViewed': linkCoveragePanelsViewed,
    'linkCoverageSourcesOpened': linkCoverageSourcesOpened,
    'turnIntegrityReportsBuilt': turnIntegrityReportsBuilt,
    'turnIntegrityConsistent': turnIntegrityConsistent,
    'turnIntegrityLimited': turnIntegrityLimited,
    'turnIntegrityInconsistent': turnIntegrityInconsistent,
    'turnIntegrityIssuesBuilt': turnIntegrityIssuesBuilt,
    'turnIntegrityErrors': turnIntegrityErrors,
    'turnIntegrityWarnings': turnIntegrityWarnings,
    'turnIntegrityFallbacks': turnIntegrityFallbacks,
    'turnIntegrityPanelsViewed': turnIntegrityPanelsViewed,
    'groundedContextPacksBuilt': groundedContextPacksBuilt,
    'groundedContextEntriesBuilt': groundedContextEntriesBuilt,
    'groundedContextScalarsTotal': groundedContextScalarsTotal,
    'groundedContextTruncatedEntries': groundedContextTruncatedEntries,
    'groundedContextTruncatedByBudget': groundedContextTruncatedByBudget,
    'groundedContextDuplicatesCollapsed': groundedContextDuplicatesCollapsed,
    'groundedContextContinuityRejected': groundedContextContinuityRejected,
    'groundedContextMaterialSanitizations':
        groundedContextMaterialSanitizations,
    'groundedContextSourcesIncluded': groundedContextSourcesIncluded,
    'groundedContextSourcesExcludedByBudget':
        groundedContextSourcesExcludedByBudget,
    'groundedContextIntegrityBlocked': groundedContextIntegrityBlocked,
    'groundedContextPrerequisitesBlocked': groundedContextPrerequisitesBlocked,
    'groundedContextFallbacks': groundedContextFallbacks,
    'aiDisclosuresPrepared': aiDisclosuresPrepared,
    'aiDisclosurePrerequisiteFailures': aiDisclosurePrerequisiteFailures,
    'aiDestinationRequired': aiDestinationRequired,
    'aiDestinationIneligible': aiDestinationIneligible,
    'aiConsentFallbacks': aiConsentFallbacks,
    'aiDisclosuresViewed': aiDisclosuresViewed,
    'aiConsentGranted': aiConsentGranted,
    'aiConsentDenied': aiConsentDenied,
    'aiConsentRevoked': aiConsentRevoked,
    'aiConsentInvalidated': aiConsentInvalidated,
    'consentedRequestsPrepared': consentedRequestsPrepared,
    'authorizationLeasesIssued': authorizationLeasesIssued,
    'requestSegmentsPrepared': requestSegmentsPrepared,
    'requestScalarsPrepared': requestScalarsPrepared,
    'requestPreparationPrerequisiteFailures':
        requestPreparationPrerequisiteFailures,
    'requestConsentRequired': requestConsentRequired,
    'requestDestinationIneligible': requestDestinationIneligible,
    'requestPreparationReused': requestPreparationReused,
    'requestPreparationFallbacks': requestPreparationFallbacks,
    'requestPreparationsInvalidated': requestPreparationsInvalidated,
    'requestPreparationsConsumed': requestPreparationsConsumed,
    'requestPreparationRequested': requestPreparationRequested,
    'providerHealthChecks': providerHealthChecks,
    'providerInvocations': providerInvocations,
    'localExecutionConsentsConsumed': localExecutionConsentsConsumed,
    'localExecutionsCompleted': localExecutionsCompleted,
    'localExecutionProviderFailures': localExecutionProviderFailures,
    'localExecutionTimeouts': localExecutionTimeouts,
    'localExecutionStaleDiscarded': localExecutionStaleDiscarded,
    'localExecutionDoubleClicksBlocked': localExecutionDoubleClicksBlocked,
    'causesTransmission': false,
    'invokesProvider': false,
    'duration': durationMs,
    'logsMessageContent': false,
    'timestamp': timestamp.toUtc().toIso8601String(),
  };
}

abstract class PlayUiObserver {
  void record(PlayUiObservation observation);
}

class NoopPlayUiObserver implements PlayUiObserver {
  const NoopPlayUiObserver();

  @override
  void record(PlayUiObservation observation) {}
}

class CollectingPlayUiObserver implements PlayUiObserver {
  CollectingPlayUiObserver();

  final List<PlayUiObservation> records = [];

  @override
  void record(PlayUiObservation observation) {
    records.add(observation);
  }
}
