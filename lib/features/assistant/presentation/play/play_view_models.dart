import '../../domain/commercial/commercial.dart';
import '../../domain/context_memory/context_memory.dart';
import '../../domain/operational_memory/operational_memory.dart';
import '../../domain/cross_module_insights/cross_module_insights.dart';
import '../../domain/play_response_builder/play_response_builder.dart';
import '../../domain/executive_timeline/executive_timeline.dart';
import '../../domain/insights/insights.dart';
import '../../domain/intelligence/intelligence.dart';
import '../../domain/daily_operations/daily_operations.dart';
import '../../domain/event_brain/event_brain.dart';
import '../../domain/event_preparation/event_preparation.dart';
import '../../domain/lifecycle/lifecycle.dart';
import '../../domain/multimodal/multimodal.dart';
import '../../domain/play_orchestrator/play_orchestrator.dart';
import '../../domain/proposal/proposal.dart';
import '../../domain/recommendations/recommendations.dart';
import '../../domain/play_evidence_explorer/play_evidence_explorer.dart';
import '../../domain/play_evidence_link_coverage/play_evidence_link_coverage.dart';
import '../../domain/play_decision_brief/play_decision_brief.dart';
import '../../domain/play_guided_follow_ups/play_guided_follow_ups.dart';
import '../../domain/play_follow_up_continuity/play_follow_up_continuity.dart';
import '../../domain/play_turn_integrity/play_turn_integrity.dart';
import '../../domain/play_grounded_context_pack/play_grounded_context_pack.dart';
import '../../domain/play_ai_disclosure_consent/play_ai_disclosure_consent.dart';
import '../../domain/play_consented_request_envelope/play_consented_request_envelope.dart';
import '../../domain/play_authorized_local_model_execution/play_authorized_local_model_execution.dart';
import '../../domain/play_model_output_integrity/play_model_output_integrity.dart';
import '../../domain/play_local_photo/play_local_photo.dart';
import '../../domain/play_date_resolution/play_date_resolution.dart';
import '../../domain/play_module_query/play_module_query.dart';
import '../../domain/play_generated_image/play_generated_image.dart';
import '../../domain/play_query_planner/play_query_planner.dart';
import '../../domain/play_synthesis/play_synthesis.dart';
import 'play_conversation_types.dart';

/// FEATURE-003 — presentation models (do not mutate domain types).

class PlayMessageViewModel {
  const PlayMessageViewModel({
    required this.id,
    required this.role,
    required this.text,
    required this.createdAt,
    this.statusLabel = 'ok',
    this.originLabel,
    this.toolLabel,
    this.confidenceLabel,
    this.limitation,
    this.correlationId,
    this.evidenceExplorer,
    this.evidenceLinkCoverage,
    this.decisionBrief,
    this.guidedFollowUps,
    this.followUpContinuation,
    this.turnIntegrity,
    this.groundedContextPack,
    this.aiConsent,
    this.consentedRequest,
    this.authorizedLocalExecution,
    this.modelOutputIntegrity,
    this.localPhotoAttachment,
    this.generatedImages = const [],
  });

  final String id;
  final PlayMessageRole role;
  final String text;
  final DateTime createdAt;
  final String statusLabel;
  final String? originLabel;
  final String? toolLabel;
  final String? confidenceLabel;
  final String? limitation;
  final String? correlationId;

  /// FEATURE-015 — evidence bundle for this PLAY message only (never shared).
  final PlayEvidenceExplorerResult? evidenceExplorer;

  /// FEATURE-019 — tool-reference source links for this PLAY message only.
  final PlayEvidenceLinkCoverageResult? evidenceLinkCoverage;

  /// FEATURE-016 — decision brief for this PLAY message only (never shared).
  final PlayDecisionBriefResult? decisionBrief;

  /// FEATURE-017 — guided follow-ups for this PLAY message only (never shared).
  final PlayGuidedFollowUpsResult? guidedFollowUps;

  /// FEATURE-018 — causal continuity for this message (attached only).
  final PlayFollowUpContinuation? followUpContinuation;

  /// FEATURE-020 — structural turn integrity for this PLAY message only.
  final PlayTurnIntegrityResult? turnIntegrity;

  /// FEATURE-021 — grounded context pack (debug/local only; no transmission).
  final PlayGroundedContextPackResult? groundedContextPack;

  /// FEATURE-022 — AI disclosure & consent (local; no transmission).
  final PlayAiConsentResult? aiConsent;

  /// FEATURE-023 — consented request envelope (local; no transmission).
  final PlayConsentedRequestResult? consentedRequest;

  /// FEATURE-024 — authorized local model execution (untrusted output).
  final PlayAuthorizedLocalExecutionResult? authorizedLocalExecution;

  /// FEATURE-025 — model output integrity gate result.
  final PlayModelOutputIntegrityResult? modelOutputIntegrity;

  /// RC-MM-PHOTO-001 — local photo metadata only (no bytes/path).
  final PlayLocalPhotoAttachment? localPhotoAttachment;

  /// IMG-1 — imagens realmente geradas por um provedor neste turno.
  ///
  /// Carregam os **bytes** (não o caminho): a imagem precisa aparecer na hora,
  /// e o arquivo em disco só existe se o usuário pedir para salvar. Uma lista
  /// vazia — e não `null` — significa "este turno não gerou imagem", o que
  /// torna o widget incapaz de renderizar um artefato inexistente.
  final List<PlayGeneratedImage> generatedImages;

  bool get hasGeneratedImages => generatedImages.isNotEmpty;

  bool get isUser => role == PlayMessageRole.user;

  bool get hasEvidencePanel =>
      evidenceExplorer != null && evidenceExplorer!.hasPanelContent;

  bool get hasEvidenceLinkCoveragePanel =>
      evidenceLinkCoverage != null && evidenceLinkCoverage!.hasPanelContent;

  bool get hasDecisionBriefPanel =>
      decisionBrief != null && decisionBrief!.hasPanelContent;

  bool get hasGuidedFollowUpsChips =>
      guidedFollowUps != null && guidedFollowUps!.hasChips;

  bool get hasFollowUpContinuationMarker =>
      followUpContinuation != null &&
      followUpContinuation!.status == PlayFollowUpContinuationStatus.attached;

  bool get hasTurnIntegrityIndicator =>
      turnIntegrity != null && turnIntegrity!.hasIndicator;

  bool get hasTurnIntegrityExpandablePanel =>
      turnIntegrity != null && turnIntegrity!.hasExpandablePanel;

  PlayMessageViewModel copyWith({
    String? id,
    PlayMessageRole? role,
    String? text,
    DateTime? createdAt,
    String? statusLabel,
    String? originLabel,
    String? toolLabel,
    String? confidenceLabel,
    String? limitation,
    String? correlationId,
    PlayEvidenceExplorerResult? evidenceExplorer,
    PlayEvidenceLinkCoverageResult? evidenceLinkCoverage,
    PlayDecisionBriefResult? decisionBrief,
    PlayGuidedFollowUpsResult? guidedFollowUps,
    PlayFollowUpContinuation? followUpContinuation,
    PlayTurnIntegrityResult? turnIntegrity,
    PlayGroundedContextPackResult? groundedContextPack,
    PlayAiConsentResult? aiConsent,
    Object? consentedRequest = _retainConsentedRequest,
    bool clearConsentedRequest = false,
    Object? authorizedLocalExecution = _retainAuthorizedLocalExecution,
    bool clearAuthorizedLocalExecution = false,
    Object? modelOutputIntegrity = _retainModelOutputIntegrity,
    bool clearModelOutputIntegrity = false,
    Object? localPhotoAttachment = _retainLocalPhotoAttachment,
    bool clearLocalPhotoAttachment = false,
    List<PlayGeneratedImage>? generatedImages,
  }) => PlayMessageViewModel(
    id: id ?? this.id,
    role: role ?? this.role,
    text: text ?? this.text,
    createdAt: createdAt ?? this.createdAt,
    statusLabel: statusLabel ?? this.statusLabel,
    originLabel: originLabel ?? this.originLabel,
    toolLabel: toolLabel ?? this.toolLabel,
    confidenceLabel: confidenceLabel ?? this.confidenceLabel,
    limitation: limitation ?? this.limitation,
    correlationId: correlationId ?? this.correlationId,
    evidenceExplorer: evidenceExplorer ?? this.evidenceExplorer,
    evidenceLinkCoverage: evidenceLinkCoverage ?? this.evidenceLinkCoverage,
    decisionBrief: decisionBrief ?? this.decisionBrief,
    guidedFollowUps: guidedFollowUps ?? this.guidedFollowUps,
    followUpContinuation: followUpContinuation ?? this.followUpContinuation,
    turnIntegrity: turnIntegrity ?? this.turnIntegrity,
    groundedContextPack: groundedContextPack ?? this.groundedContextPack,
    aiConsent: aiConsent ?? this.aiConsent,
    consentedRequest: clearConsentedRequest
        ? null
        : identical(consentedRequest, _retainConsentedRequest)
        ? this.consentedRequest
        : consentedRequest as PlayConsentedRequestResult?,
    authorizedLocalExecution: clearAuthorizedLocalExecution
        ? null
        : identical(authorizedLocalExecution, _retainAuthorizedLocalExecution)
        ? this.authorizedLocalExecution
        : authorizedLocalExecution as PlayAuthorizedLocalExecutionResult?,
    modelOutputIntegrity: clearModelOutputIntegrity
        ? null
        : identical(modelOutputIntegrity, _retainModelOutputIntegrity)
        ? this.modelOutputIntegrity
        : modelOutputIntegrity as PlayModelOutputIntegrityResult?,
    localPhotoAttachment: clearLocalPhotoAttachment
        ? null
        : identical(localPhotoAttachment, _retainLocalPhotoAttachment)
        ? this.localPhotoAttachment
        : localPhotoAttachment as PlayLocalPhotoAttachment?,
    generatedImages: generatedImages ?? this.generatedImages,
  );
}

const Object _retainConsentedRequest = Object();
const Object _retainAuthorizedLocalExecution = Object();
const Object _retainModelOutputIntegrity = Object();
const Object _retainLocalPhotoAttachment = Object();

class PlayConversationViewModel {
  const PlayConversationViewModel({
    required this.messages,
    required this.status,
    this.errorMessage,
    this.suggestions = const [],
  });

  final List<PlayMessageViewModel> messages;
  final PlayConversationUiStatus status;
  final String? errorMessage;
  final List<String> suggestions;
}

class PlayOperationalStateViewModel {
  const PlayOperationalStateViewModel({
    required this.enabled,
    this.overallStatus,
    this.workflowHealth,
    this.sessionHealth,
    this.riskLevel,
    this.pendingActions,
    this.criticalItems,
    this.nextSuggestedStep,
    this.confidenceLabel,
    this.generatedAtLabel,
    this.headline,
    this.empty = false,
  });

  final bool enabled;
  final String? overallStatus;
  final String? workflowHealth;
  final String? sessionHealth;
  final String? riskLevel;
  final int? pendingActions;
  final int? criticalItems;
  final String? nextSuggestedStep;
  final String? confidenceLabel;
  final String? generatedAtLabel;
  final String? headline;
  final bool empty;

  factory PlayOperationalStateViewModel.fromDomain(
    OperationalIntelligence? intelligence, {
    required bool enabled,
  }) {
    if (!enabled) {
      return const PlayOperationalStateViewModel(enabled: false, empty: true);
    }
    if (intelligence == null) {
      return const PlayOperationalStateViewModel(enabled: true, empty: true);
    }
    final s = intelligence.state;
    return PlayOperationalStateViewModel(
      enabled: true,
      overallStatus: s.overallStatus.labelPt,
      workflowHealth: s.workflowHealth.labelPt,
      sessionHealth: s.sessionHealth.labelPt,
      riskLevel: s.riskLevel.labelPt,
      pendingActions: s.pendingActions,
      criticalItems: s.criticalItems,
      nextSuggestedStep: s.nextSuggestedStep,
      confidenceLabel: translateConfidence(s.confidence),
      generatedAtLabel: s.generatedAt.toUtc().toIso8601String(),
      headline: s.headline,
    );
  }
}

class PlayCommercialSummaryViewModel {
  const PlayCommercialSummaryViewModel({
    required this.enabled,
    this.overallSituation,
    this.client,
    this.event,
    this.pending,
    this.risks,
    this.opportunities,
    this.nextAction,
    this.nextContact,
    this.opportunityLevel,
    this.signals = const [],
    this.riskDetails = const [],
    this.opportunityDetails = const [],
    this.empty = false,
  });

  final bool enabled;
  final String? overallSituation;
  final String? client;
  final String? event;
  final int? pending;
  final int? risks;
  final int? opportunities;
  final String? nextAction;
  final String? nextContact;
  final String? opportunityLevel;
  final List<String> signals;
  final List<String> riskDetails;
  final List<String> opportunityDetails;
  final bool empty;

  factory PlayCommercialSummaryViewModel.fromSnapshot(
    CommercialSnapshot? snapshot, {
    required bool enabled,
  }) {
    if (!enabled) {
      return const PlayCommercialSummaryViewModel(enabled: false, empty: true);
    }
    if (snapshot == null) {
      return const PlayCommercialSummaryViewModel(enabled: true, empty: true);
    }
    final s = snapshot.summary;
    return PlayCommercialSummaryViewModel(
      enabled: true,
      overallSituation: s.overallSituation,
      client: s.clientLabel,
      event: s.eventLabel,
      pending: s.pendingCount,
      risks: s.riskCount,
      opportunities: s.opportunityCount,
      nextAction: s.nextAction,
      nextContact: s.nextContact,
      opportunityLevel: s.opportunityLevel.labelPt,
      signals: snapshot.signals.map((x) => x.description).toList(),
      riskDetails: snapshot.risks.map((x) => x.description).toList(),
      opportunityDetails: snapshot.opportunities
          .map((x) => '${x.type.labelPt}: ${x.recommendation}')
          .toList(),
    );
  }
}

class PlayMultimodalSummaryViewModel {
  const PlayMultimodalSummaryViewModel({
    required this.enabled,
    this.overallStatus,
    this.observationCount,
    this.requirementCount,
    this.riskCount,
    this.pendingConfirmations = const [],
    this.limitations = const [],
    this.mainFindings = const [],
    this.nextStep,
    this.confidenceLabel,
    this.empty = false,
  });

  final bool enabled;
  final String? overallStatus;
  final int? observationCount;
  final int? requirementCount;
  final int? riskCount;
  final List<String> pendingConfirmations;
  final List<String> limitations;
  final List<String> mainFindings;
  final String? nextStep;
  final String? confidenceLabel;
  final bool empty;

  factory PlayMultimodalSummaryViewModel.fromSnapshot(
    MultimodalSnapshot? snapshot, {
    required bool enabled,
  }) {
    if (!enabled) {
      return const PlayMultimodalSummaryViewModel(enabled: false, empty: true);
    }
    if (snapshot == null) {
      return const PlayMultimodalSummaryViewModel(enabled: true, empty: true);
    }
    final s = snapshot.summary;
    return PlayMultimodalSummaryViewModel(
      enabled: true,
      overallStatus: s.overallStatus,
      observationCount: s.observationCount,
      requirementCount: s.requirementCount,
      riskCount: s.riskCount,
      pendingConfirmations: snapshot.pendingConfirmations,
      limitations: snapshot.limitations,
      mainFindings: s.mainFindings,
      nextStep: s.nextSuggestedStep,
      confidenceLabel: translateConfidence(s.confidence.score),
    );
  }
}

class PlayRecommendationViewModel {
  const PlayRecommendationViewModel({
    required this.title,
    required this.typeLabel,
    required this.priorityLabel,
    required this.reason,
    required this.confidenceLabel,
    required this.statusLabel,
    this.recommendationId,
  });

  final String title;
  final String typeLabel;
  final String priorityLabel;
  final String reason;
  final String confidenceLabel;
  final String statusLabel;
  final String? recommendationId;

  factory PlayRecommendationViewModel.fromDomain(Recommendation r) {
    return PlayRecommendationViewModel(
      title: r.title,
      typeLabel: r.type.labelPt,
      priorityLabel: r.priority.labelPt,
      reason: r.reason.origin,
      confidenceLabel: translateConfidence(r.reason.confidence),
      statusLabel: r.dismissed
          ? 'DESCARTADA'
          : (r.accepted ? 'ACEITA' : 'PENDENTE'),
      recommendationId: r.recommendationId,
    );
  }
}

class PlayInsightViewModel {
  const PlayInsightViewModel({
    required this.title,
    required this.typeLabel,
    required this.severityLabel,
    required this.description,
    required this.sourcesLabel,
    required this.confidenceLabel,
    this.insightId,
  });

  final String title;
  final String typeLabel;
  final String severityLabel;
  final String description;
  final String sourcesLabel;
  final String confidenceLabel;
  final String? insightId;

  factory PlayInsightViewModel.fromDomain(Insight i) {
    return PlayInsightViewModel(
      title: i.title,
      typeLabel: i.type.labelPt,
      severityLabel: i.severity.labelPt,
      description: i.description,
      sourcesLabel: i.sources.map((s) => s.kind.labelPt).join(', '),
      confidenceLabel: translateConfidence(i.confidence),
      insightId: i.insightId,
    );
  }
}

class PlayProposalSummaryViewModel {
  const PlayProposalSummaryViewModel({
    required this.enabled,
    this.readinessScore,
    this.stageLabel,
    this.headline,
    this.client,
    this.event,
    this.readyForProposal = false,
    this.checklist = const [],
    this.pending = const [],
    this.risks = const [],
    this.opportunities = const [],
    this.suggestions = const [],
    this.nextFocus,
    this.empty = false,
  });

  final bool enabled;
  final int? readinessScore;
  final String? stageLabel;
  final String? headline;
  final String? client;
  final String? event;
  final bool readyForProposal;
  final List<String> checklist;
  final List<String> pending;
  final List<String> risks;
  final List<String> opportunities;
  final List<String> suggestions;
  final String? nextFocus;
  final bool empty;

  factory PlayProposalSummaryViewModel.fromSnapshot(
    ProposalSnapshot? snapshot, {
    required bool enabled,
  }) {
    if (!enabled) {
      return const PlayProposalSummaryViewModel(enabled: false, empty: true);
    }
    if (snapshot == null) {
      return const PlayProposalSummaryViewModel(enabled: true, empty: true);
    }
    final s = snapshot.summary;
    return PlayProposalSummaryViewModel(
      enabled: true,
      readinessScore: snapshot.readiness.score,
      stageLabel: snapshot.context.stage.labelPt,
      headline: s.headline,
      client: s.client,
      event: s.event,
      readyForProposal: s.readyForProposal,
      checklist: snapshot.checklist.items
          .map((i) => '${i.status.labelPt} · ${i.label}')
          .toList(),
      pending: snapshot.pendingItems.map((p) => p.message).toList(),
      risks: snapshot.risks
          .map((r) => '${r.type.titlePt}: ${r.reason}')
          .toList(),
      opportunities: snapshot.opportunities
          .map((o) => '${o.type.titlePt}: ${o.justification}')
          .toList(),
      suggestions: snapshot.suggestions.map((q) => q.question).toList(),
      nextFocus: s.nextFocus,
    );
  }
}

class PlayLifecycleSummaryViewModel {
  const PlayLifecycleSummaryViewModel({
    required this.enabled,
    this.currentPhase,
    this.healthLabel,
    this.overallProgress,
    this.planningPercent,
    this.checklistPercent,
    this.commercialPercent,
    this.operationalPercent,
    this.proposalPercent,
    this.headline,
    this.nextAction,
    this.timeline = const [],
    this.blockers = const [],
    this.dependencies = const [],
    this.milestones = const [],
    this.criticalRisks = const [],
    this.pendingItems = const [],
    this.empty = false,
  });

  final bool enabled;
  final String? currentPhase;
  final String? healthLabel;
  final int? overallProgress;
  final int? planningPercent;
  final int? checklistPercent;
  final int? commercialPercent;
  final int? operationalPercent;
  final int? proposalPercent;
  final String? headline;
  final String? nextAction;
  final List<String> timeline;
  final List<String> blockers;
  final List<String> dependencies;
  final List<String> milestones;
  final List<String> criticalRisks;
  final List<String> pendingItems;
  final bool empty;

  factory PlayLifecycleSummaryViewModel.fromSnapshot(
    LifecycleSnapshot? snapshot, {
    required bool enabled,
  }) {
    if (!enabled) {
      return const PlayLifecycleSummaryViewModel(enabled: false, empty: true);
    }
    if (snapshot == null) {
      return const PlayLifecycleSummaryViewModel(enabled: true, empty: true);
    }
    return PlayLifecycleSummaryViewModel(
      enabled: true,
      currentPhase: snapshot.lifecycle.currentPhase.titlePt,
      healthLabel: snapshot.health.level.labelPt,
      overallProgress: snapshot.progress.overallPercent,
      planningPercent: snapshot.progress.planningPercent,
      checklistPercent: snapshot.progress.checklistPercent,
      commercialPercent: snapshot.progress.commercialPercent,
      operationalPercent: snapshot.progress.operationalPercent,
      proposalPercent: snapshot.progress.proposalPercent,
      headline: snapshot.summary.headline,
      nextAction: snapshot.nextAction.label,
      timeline: snapshot.timeline.items
          .map(
            (i) =>
                '${i.isCurrent ? '●' : '○'} ${i.title} (${i.status.labelPt})',
          )
          .toList(),
      blockers: snapshot.blockers
          .map((b) => '${b.title}: ${b.reason}')
          .toList(),
      dependencies: snapshot.dependencies
          .map((d) => '${d.from} → ${d.to}: ${d.reason}')
          .toList(),
      milestones: snapshot.milestones
          .map((m) => '${m.status.labelPt} · ${m.title}')
          .toList(),
      criticalRisks: snapshot.risks
          .where((r) => r.severity == 'WARNING' || r.severity == 'CRITICAL')
          .map((r) => '${r.title}: ${r.reason}')
          .toList(),
      pendingItems: snapshot.pendingItems,
    );
  }
}

class PlayDailyOperationsViewModel {
  const PlayDailyOperationsViewModel({
    required this.enabled,
    this.dateLabel,
    this.executiveSummary,
    this.priorities = const [],
    this.eventsToday = const [],
    this.eventsThisWeek = const [],
    this.alerts = const [],
    this.nextSteps = const [],
    this.blockers = const [],
    this.risks = const [],
    this.empty = false,
  });

  final bool enabled;
  final String? dateLabel;
  final String? executiveSummary;
  final List<String> priorities;
  final List<String> eventsToday;
  final List<String> eventsThisWeek;
  final List<String> alerts;
  final List<String> nextSteps;
  final List<String> blockers;
  final List<String> risks;
  final bool empty;

  factory PlayDailyOperationsViewModel.fromSnapshot(
    DailyOperationSnapshot? snapshot, {
    required bool enabled,
  }) {
    if (!enabled) {
      return const PlayDailyOperationsViewModel(enabled: false, empty: true);
    }
    if (snapshot == null) {
      return const PlayDailyOperationsViewModel(enabled: true, empty: true);
    }
    return PlayDailyOperationsViewModel(
      enabled: true,
      dateLabel: snapshot.date.toUtc().toIso8601String().substring(0, 10),
      executiveSummary: snapshot.executiveSummary.text,
      priorities: snapshot.priorities
          .map((p) => '${p.level.labelPt} · ${p.title}: ${p.justification}')
          .toList(),
      eventsToday: snapshot.eventsToday
          .map((e) => '${e.title}${e.needsAttention ? ' (atenção)' : ''}')
          .toList(),
      eventsThisWeek: snapshot.eventsThisWeek.map((e) => e.title).toList(),
      alerts: snapshot.alerts.map((a) => '${a.title}: ${a.reason}').toList(),
      nextSteps: snapshot.nextSteps.map((n) => n.label).toList(),
      blockers: snapshot.blockers,
      risks: snapshot.risks,
    );
  }
}

class PlayPreparationViewModel {
  const PlayPreparationViewModel({
    required this.enabled,
    this.eventLabel,
    this.readinessPercent,
    this.readinessLabel,
    this.summary,
    this.checklist = const [],
    this.categories = const [],
    this.issues = const [],
    this.recommendations = const [],
    this.empty = false,
  });

  final bool enabled;
  final String? eventLabel;
  final int? readinessPercent;
  final String? readinessLabel;
  final String? summary;
  final List<String> checklist;
  final List<String> categories;
  final List<String> issues;
  final List<String> recommendations;
  final bool empty;

  factory PlayPreparationViewModel.fromSnapshot(
    PreparationSnapshot? snapshot, {
    required bool enabled,
  }) {
    if (!enabled) {
      return const PlayPreparationViewModel(enabled: false, empty: true);
    }
    if (snapshot == null) {
      return const PlayPreparationViewModel(enabled: true, empty: true);
    }
    return PlayPreparationViewModel(
      enabled: true,
      eventLabel: snapshot.eventLabel,
      readinessPercent: snapshot.readiness.scorePercent,
      readinessLabel: snapshot.readiness.label,
      summary: snapshot.summary.text,
      checklist: snapshot.checklist.items
          .map((i) => '${i.status.labelPt} · ${i.title}: ${i.reason}')
          .toList(),
      categories: snapshot.checklist.items
          .map((i) => '${i.category.labelPt}: ${i.status.labelPt}')
          .toList(),
      issues: snapshot.issues.map((i) => '${i.title}: ${i.reason}').toList(),
      recommendations: snapshot.recommendations
          .map((r) => '${r.priority}. ${r.label}')
          .toList(),
    );
  }
}

class PlayEventBrainViewModel {
  const PlayEventBrainViewModel({
    required this.enabled,
    this.summary,
    this.priorities = const [],
    this.risks = const [],
    this.conflicts = const [],
    this.opportunities = const [],
    this.recommendations = const [],
    this.empty = false,
  });

  final bool enabled;
  final String? summary;
  final List<String> priorities;
  final List<String> risks;
  final List<String> conflicts;
  final List<String> opportunities;
  final List<String> recommendations;
  final bool empty;

  factory PlayEventBrainViewModel.fromSnapshot(
    EventBrainSnapshot? snapshot, {
    required bool enabled,
  }) {
    if (!enabled) {
      return const PlayEventBrainViewModel(enabled: false, empty: true);
    }
    if (snapshot == null) {
      return const PlayEventBrainViewModel(enabled: true, empty: true);
    }
    return PlayEventBrainViewModel(
      enabled: true,
      summary: snapshot.summary.text,
      priorities: snapshot.priorities
          .map(
            (p) =>
                '${p.impact.labelPt} · ${p.title} (${p.origin}): ${p.justification}',
          )
          .toList(),
      risks: snapshot.risks
          .map(
            (r) =>
                '${r.category}: ${r.title} [${r.origins.join(", ")}] — ${r.reason}',
          )
          .toList(),
      conflicts: snapshot.conflicts
          .map(
            (c) =>
                '${c.title}: ${c.leftOrigin}=${c.leftClaim} vs '
                '${c.rightOrigin}=${c.rightClaim}',
          )
          .toList(),
      opportunities: snapshot.opportunities
          .map((o) => '${o.title} (${o.origin}): ${o.reason}')
          .toList(),
      recommendations: snapshot.recommendations
          .map((r) => '${r.priority}. ${r.label}')
          .toList(),
    );
  }
}

class PlayOrchestratorDebugViewModel {
  const PlayOrchestratorDebugViewModel({
    required this.enabled,
    this.sessionId,
    this.planKind,
    this.planReason,
    this.modules = const [],
    this.results = const [],
    this.totalDurationMs,
    this.contextSummaryLines = const [],
    this.empty = false,
  });

  final bool enabled;
  final String? sessionId;
  final String? planKind;
  final String? planReason;
  final List<String> modules;
  final List<String> results;
  final int? totalDurationMs;
  final List<String> contextSummaryLines;
  final bool empty;

  factory PlayOrchestratorDebugViewModel.fromHandoff(
    PlayOrchestratorHandoff? handoff, {
    required bool enabled,
  }) {
    if (!enabled) {
      return const PlayOrchestratorDebugViewModel(enabled: false, empty: true);
    }
    if (handoff == null) {
      return const PlayOrchestratorDebugViewModel(enabled: true, empty: true);
    }
    return PlayOrchestratorDebugViewModel(
      enabled: true,
      sessionId: handoff.session.id,
      planKind: handoff.plan.kind.labelPt,
      planReason: handoff.plan.reason,
      modules: handoff.plan.moduleIds,
      results: handoff.execution.results
          .map(
            (r) =>
                '${r.module.labelPt}: ${r.ok ? "ok" : "fail"} (${r.durationMs}ms)',
          )
          .toList(),
      totalDurationMs: handoff.execution.totalDurationMs,
      contextSummaryLines: [
        ...handoff.context.summaries.take(3),
        if (handoff.context.modulesConsulted.isNotEmpty)
          'Módulos: ${handoff.context.modulesConsulted.join(", ")}',
      ],
    );
  }
}

class PlayContextMemoryDebugViewModel {
  const PlayContextMemoryDebugViewModel({
    required this.enabled,
    this.sessionId,
    this.mainSubject,
    this.entities = const [],
    this.recentIntents = const [],
    this.recentModules = const [],
    this.resolutionStatus,
    this.resolutionReason,
    this.enrichedPhrase,
    this.contextCreated = false,
    this.contextResolved = false,
    this.contextExpired = false,
    this.contextCleared = false,
    this.observation,
    this.empty = false,
  });

  final bool enabled;
  final String? sessionId;
  final String? mainSubject;
  final List<String> entities;
  final List<String> recentIntents;
  final List<String> recentModules;
  final String? resolutionStatus;
  final String? resolutionReason;
  final String? enrichedPhrase;
  final bool contextCreated;
  final bool contextResolved;
  final bool contextExpired;
  final bool contextCleared;
  final ContextObservation? observation;
  final bool empty;

  factory PlayContextMemoryDebugViewModel.fromHandoff(
    ContextMemoryHandoff? handoff, {
    required bool enabled,
  }) {
    if (!enabled) {
      return const PlayContextMemoryDebugViewModel(enabled: false, empty: true);
    }
    if (handoff == null) {
      return const PlayContextMemoryDebugViewModel(enabled: true, empty: true);
    }
    final session = handoff.conversation.session;
    return PlayContextMemoryDebugViewModel(
      enabled: true,
      sessionId: session.sessionId,
      mainSubject: session.mainSubject,
      entities: [
        for (final e in handoff.conversation.entities)
          '${e.kind.labelPt}: ${e.label}',
      ],
      recentIntents: handoff.conversation.history.recentIntents,
      recentModules: handoff.conversation.history.recentModules,
      resolutionStatus: handoff.resolution.status.labelPt,
      resolutionReason: handoff.resolution.reason,
      enrichedPhrase: handoff.resolution.enrichedPhrase,
      contextCreated: handoff.contextCreated,
      contextResolved: handoff.contextResolved,
      contextExpired: handoff.contextExpired,
      contextCleared: handoff.contextCleared,
      observation: handoff.observation,
      empty: !session.active && handoff.conversation.entities.isEmpty,
    );
  }
}

/// C5.10 — operational conversation memory debug panel (read-only, audit).
class PlayOperationalMemoryDebugViewModel {
  const PlayOperationalMemoryDebugViewModel({
    required this.enabled,
    this.currentTopic,
    this.currentModule,
    this.currentIntentTypeName,
    this.currentEntityKind,
    this.currentEntityLabel,
    this.currentDateLabel,
    this.pendingAuthorization = false,
    this.pendingActionLabel,
    this.pendingModule,
    this.pendingQuestion,
    this.lastQueryResultKind,
    this.empty = false,
  });

  final bool enabled;
  final String? currentTopic;
  final String? currentModule;
  final String? currentIntentTypeName;
  final String? currentEntityKind;
  final String? currentEntityLabel;
  final String? currentDateLabel;
  final bool pendingAuthorization;
  final String? pendingActionLabel;
  final String? pendingModule;
  final String? pendingQuestion;
  final String? lastQueryResultKind;
  final bool empty;

  factory PlayOperationalMemoryDebugViewModel.fromState(
    LocalOperationalConversationMemory memory, {
    required bool enabled,
  }) {
    if (!enabled) {
      return const PlayOperationalMemoryDebugViewModel(
        enabled: false,
        empty: true,
      );
    }
    final state = memory.state;
    return PlayOperationalMemoryDebugViewModel(
      enabled: true,
      currentTopic: state.currentTopic,
      currentModule: state.currentModule?.labelPt,
      currentIntentTypeName: state.currentIntentTypeName,
      currentEntityKind: state.currentEntityKind,
      currentEntityLabel: state.currentEntityLabel,
      currentDateLabel: state.currentDateLabel,
      pendingAuthorization: state.pendingAuthorization,
      pendingActionLabel: state.pendingActionLabel,
      pendingModule: state.pendingModule?.labelPt,
      pendingQuestion: state.pendingQuestion,
      lastQueryResultKind: state.lastQueryResultKind,
      empty:
          !state.pendingAuthorization &&
          state.currentTopic == null &&
          state.currentModule == null,
    );
  }
}

/// AI Orchestrator C1 — date resolution debug panel (read-only).
class PlayDateResolutionDebugViewModel {
  const PlayDateResolutionDebugViewModel({
    required this.enabled,
    this.kind,
    this.dateFrom,
    this.dateTo,
    this.label,
    this.originalPhrase,
    this.issues = const [],
    this.resolved = false,
    this.empty = false,
  });

  final bool enabled;
  final String? kind;
  final String? dateFrom;
  final String? dateTo;
  final String? label;
  final String? originalPhrase;
  final List<String> issues;
  final bool resolved;
  final bool empty;

  factory PlayDateResolutionDebugViewModel.fromResolution(
    PlayDateResolution? resolution, {
    required bool enabled,
  }) {
    if (!enabled) {
      return const PlayDateResolutionDebugViewModel(
        enabled: false,
        empty: true,
      );
    }
    if (resolution == null) {
      return const PlayDateResolutionDebugViewModel(enabled: true, empty: true);
    }
    return PlayDateResolutionDebugViewModel(
      enabled: true,
      kind: resolution.kind.name,
      dateFrom: resolution.dateFrom?.toIso8601String().substring(0, 10),
      dateTo: resolution.dateTo?.toIso8601String().substring(0, 10),
      label: resolution.label,
      originalPhrase: resolution.originalPhrase,
      issues: resolution.issues,
      resolved: resolution.resolved,
      empty: !resolution.resolved,
    );
  }

  Map<String, Object?> toDeterministicMap() => {
    'enabled': enabled,
    'kind': kind,
    'dateFrom': dateFrom,
    'dateTo': dateTo,
    'label': label,
    'originalPhrase': originalPhrase,
    'issues': issues,
    'resolved': resolved,
    'empty': empty,
  };
}

/// AI Orchestrator C3 — query planner debug panel (read-only).
class PlayQueryPlannerDebugViewModel {
  const PlayQueryPlannerDebugViewModel({
    required this.enabled,
    this.kind,
    this.moduleIds = const [],
    this.disabledCapabilities = const [],
    this.dateFrom,
    this.dateTo,
    this.dateLabel,
    this.clarificationReason,
    this.reason,
    this.resultSummaries = const [],
    this.totalFoundRecords = 0,
    this.needsClarification = false,
    this.empty = false,
  });

  final bool enabled;
  final String? kind;
  final List<String> moduleIds;
  final List<String> disabledCapabilities;
  final String? dateFrom;
  final String? dateTo;
  final String? dateLabel;
  final String? clarificationReason;
  final String? reason;
  final List<String> resultSummaries;
  final int totalFoundRecords;
  final bool needsClarification;
  final bool empty;

  factory PlayQueryPlannerDebugViewModel.fromExecution(
    PlayQueryPlannerExecutionResult execution, {
    required bool enabled,
  }) {
    if (!enabled) {
      return const PlayQueryPlannerDebugViewModel(enabled: false, empty: true);
    }
    final plan = execution.plan;
    final summaries = <String>[
      for (final module in execution.sequence)
        '$module:${_summaryOf(execution.results[module])}',
    ];
    return PlayQueryPlannerDebugViewModel(
      enabled: true,
      kind: plan.kind.name,
      moduleIds: plan.steps.map((s) => s.module.name).toList(growable: false),
      disabledCapabilities: plan.disabledCapabilities,
      dateFrom: plan.dateFrom?.toIso8601String().substring(0, 10),
      dateTo: plan.dateTo?.toIso8601String().substring(0, 10),
      dateLabel: plan.dateLabel,
      clarificationReason: plan.clarificationReason,
      reason: plan.reason,
      resultSummaries: summaries,
      totalFoundRecords: execution.totalFoundRecords,
      needsClarification: plan.needsClarification,
      empty: !plan.isQuery && plan.steps.isEmpty,
    );
  }

  static String _summaryOf(PlayModuleQueryResult? result) {
    if (result == null) return 'não-executado';
    return '${result.kind.name}(${result.totalMatched})';
  }

  Map<String, Object?> toDeterministicMap() => {
    'enabled': enabled,
    'kind': kind,
    'moduleIds': moduleIds,
    'disabledCapabilities': disabledCapabilities,
    'dateFrom': dateFrom,
    'dateTo': dateTo,
    'dateLabel': dateLabel,
    'clarificationReason': clarificationReason,
    'reason': reason,
    'resultSummaries': resultSummaries,
    'totalFoundRecords': totalFoundRecords,
    'needsClarification': needsClarification,
    'empty': empty,
  };
}

/// C4 — synthesis debug view model (internal only; never part of replyText).
class PlaySynthesisDebugViewModel {
  const PlaySynthesisDebugViewModel({
    required this.enabled,
    this.kind,
    this.replyTextLength = 0,
    this.summaryLength = 0,
    this.sectionCount = 0,
    this.itemCount = 0,
    this.alertCount = 0,
    this.recommendationCount = 0,
    this.hasFollowUp = false,
    this.empty = false,
  });

  final bool enabled;
  final String? kind;
  final int replyTextLength;
  final int summaryLength;
  final int sectionCount;
  final int itemCount;
  final int alertCount;
  final int recommendationCount;
  final bool hasFollowUp;
  final bool empty;

  factory PlaySynthesisDebugViewModel.fromHandoff(
    PlaySynthesisHandoff handoff, {
    required bool enabled,
  }) {
    if (!enabled) {
      return const PlaySynthesisDebugViewModel(enabled: false, empty: true);
    }
    final response = handoff.response;
    return PlaySynthesisDebugViewModel(
      enabled: true,
      kind: response.kind.name,
      replyTextLength: handoff.replyText.length,
      summaryLength: response.summary.length,
      sectionCount: response.sections.length,
      itemCount: response.sections.fold(
        response.items.length,
        (n, s) => n + s.items.length,
      ),
      alertCount: response.alerts.length,
      recommendationCount: response.recommendations.length,
      hasFollowUp: response.followUp != null,
      empty: !response.hasSubstance,
    );
  }

  Map<String, Object?> toDeterministicMap() => {
    'enabled': enabled,
    'kind': kind,
    'replyTextLength': replyTextLength,
    'summaryLength': summaryLength,
    'sectionCount': sectionCount,
    'itemCount': itemCount,
    'alertCount': alertCount,
    'recommendationCount': recommendationCount,
    'hasFollowUp': hasFollowUp,
    'empty': empty,
  };
}

class PlayExecutiveTimelineDebugViewModel {
  const PlayExecutiveTimelineDebugViewModel({
    required this.enabled,
    this.timelineId,
    this.entryLines = const [],
    this.sources = const [],
    this.sectionLabels = const [],
    this.entryCount = 0,
    this.sortOrderLabel = 'data → hora → prioridade → origem',
    this.generated = false,
    this.sorted = false,
    this.merged = false,
    this.viewed = false,
    this.empty = false,
  });

  final bool enabled;
  final String? timelineId;
  final List<String> entryLines;
  final List<String> sources;
  final List<String> sectionLabels;
  final int entryCount;
  final String sortOrderLabel;
  final bool generated;
  final bool sorted;
  final bool merged;
  final bool viewed;
  final bool empty;

  factory PlayExecutiveTimelineDebugViewModel.fromHandoff(
    ExecutiveTimelineHandoff? handoff, {
    required bool enabled,
  }) {
    if (!enabled) {
      return const PlayExecutiveTimelineDebugViewModel(
        enabled: false,
        empty: true,
      );
    }
    if (handoff == null) {
      return const PlayExecutiveTimelineDebugViewModel(
        enabled: true,
        empty: true,
      );
    }
    final tl = handoff.timeline;
    return PlayExecutiveTimelineDebugViewModel(
      enabled: true,
      timelineId: tl.id,
      entryLines: [
        for (final e in tl.entries.take(12))
          '${e.moment.timeKey} · ${e.source.labelPt} · ${e.priority.labelPt} · ${e.title}',
      ],
      sources: [for (final s in tl.sourcesUsed) s.labelPt],
      sectionLabels: [for (final s in tl.sections) s.label],
      entryCount: tl.entries.length,
      generated: handoff.generated,
      sorted: handoff.sorted,
      merged: handoff.merged,
      viewed: handoff.viewed,
      empty: tl.empty,
    );
  }
}

class PlayCrossModuleInsightsDebugViewModel {
  const PlayCrossModuleInsightsDebugViewModel({
    required this.enabled,
    this.insightLines = const [],
    this.relationships = const [],
    this.sources = const [],
    this.severities = const [],
    this.insightCount = 0,
    this.groupCount = 0,
    this.generated = false,
    this.grouped = false,
    this.ranked = false,
    this.viewed = false,
    this.empty = false,
  });

  final bool enabled;
  final List<String> insightLines;
  final List<String> relationships;
  final List<String> sources;
  final List<String> severities;
  final int insightCount;
  final int groupCount;
  final bool generated;
  final bool grouped;
  final bool ranked;
  final bool viewed;
  final bool empty;

  factory PlayCrossModuleInsightsDebugViewModel.fromHandoff(
    CrossModuleInsightsHandoff? handoff, {
    required bool enabled,
  }) {
    if (!enabled) {
      return const PlayCrossModuleInsightsDebugViewModel(
        enabled: false,
        empty: true,
      );
    }
    if (handoff == null) {
      return const PlayCrossModuleInsightsDebugViewModel(
        enabled: true,
        empty: true,
      );
    }
    final pack = handoff.insights;
    return PlayCrossModuleInsightsDebugViewModel(
      enabled: true,
      insightLines: [
        for (final i in pack.insights.take(12))
          '${i.severity.labelPt} · ${i.relationship.labelPt} · ${i.title}',
      ],
      relationships: [for (final g in pack.groups) g.label],
      sources: [for (final s in pack.sourcesUsed) s.labelPt],
      severities: {for (final i in pack.insights) i.severity.labelPt}.toList(),
      insightCount: pack.insights.length,
      groupCount: pack.groups.length,
      generated: handoff.generated,
      grouped: handoff.grouped,
      ranked: handoff.ranked,
      viewed: handoff.viewed,
      empty: pack.empty,
    );
  }
}

class PlayResponseBuilderDebugViewModel {
  const PlayResponseBuilderDebugViewModel({
    required this.enabled,
    this.statusLabel,
    this.blueprintId,
    this.sectionLabels = const [],
    this.itemLines = const [],
    this.limitationCodes = const [],
    this.sectionCount = 0,
    this.itemCount = 0,
    this.evidenceRefCount = 0,
    this.duplicateItemsCollapsed = 0,
    this.responsesComposed = 0,
    this.sectionsComposed = 0,
    this.itemsComposed = 0,
    this.evidenceRefsLinked = 0,
    this.limitedResponses = 0,
    this.emptyBlueprints = 0,
    this.compositionFallbacks = 0,
    this.composed = false,
    this.capabilityDisabled = false,
    this.insufficientContext = false,
    this.internalFallback = false,
    this.empty = false,
  });

  final bool enabled;
  final String? statusLabel;
  final String? blueprintId;
  final List<String> sectionLabels;
  final List<String> itemLines;
  final List<String> limitationCodes;
  final int sectionCount;
  final int itemCount;
  final int evidenceRefCount;
  final int duplicateItemsCollapsed;
  final int responsesComposed;
  final int sectionsComposed;
  final int itemsComposed;
  final int evidenceRefsLinked;
  final int limitedResponses;
  final int emptyBlueprints;
  final int compositionFallbacks;
  final bool composed;
  final bool capabilityDisabled;
  final bool insufficientContext;
  final bool internalFallback;
  final bool empty;

  factory PlayResponseBuilderDebugViewModel.fromHandoff(
    PlayResponseBuilderHandoff? handoff, {
    required bool enabled,
  }) {
    if (!enabled) {
      // Capability off: never materialize blueprint/debug content.
      return const PlayResponseBuilderDebugViewModel(
        enabled: false,
        empty: true,
      );
    }
    if (handoff == null) {
      return const PlayResponseBuilderDebugViewModel(
        enabled: true,
        empty: true,
      );
    }
    final result = handoff.result;
    final bp = result.blueprint;
    final obs = handoff.observation;
    final status = result.status;
    return PlayResponseBuilderDebugViewModel(
      enabled: true,
      statusLabel: status.labelPt,
      blueprintId: bp?.id,
      sectionLabels: [
        for (final s in bp?.sections ?? const <PlayResponseSection>[])
          s.kind.labelPt,
      ],
      itemLines: [
        for (final s in bp?.sections ?? const <PlayResponseSection>[])
          for (final i in s.items.take(4)) '${s.kind.labelPt} · ${i.content}',
      ],
      limitationCodes: [
        for (final l in bp?.limitations ?? const <PlayResponseLimitation>[])
          l.code,
      ],
      sectionCount: bp?.sections.length ?? 0,
      itemCount: bp?.itemCount ?? 0,
      evidenceRefCount: bp?.evidenceRefCount ?? 0,
      duplicateItemsCollapsed: result.duplicateItemsCollapsed,
      responsesComposed: obs.responsesComposed,
      sectionsComposed: obs.sectionsComposed,
      itemsComposed: obs.itemsComposed,
      evidenceRefsLinked: obs.evidenceRefsLinked,
      limitedResponses: obs.limitedResponses,
      emptyBlueprints: obs.emptyBlueprints,
      compositionFallbacks: obs.compositionFallbacks,
      composed: status == PlayResponseCompositionStatus.composed,
      capabilityDisabled:
          status == PlayResponseCompositionStatus.capabilityDisabled,
      insufficientContext:
          status == PlayResponseCompositionStatus.insufficientContext,
      internalFallback:
          status == PlayResponseCompositionStatus.internalFallback,
      empty: bp == null || bp.empty,
    );
  }
}

String translateConfidence(double score) {
  if (score >= 0.75) return 'Alta confiança';
  if (score >= 0.45) return 'Média confiança';
  return 'Baixa confiança';
}

class PlayEvidenceExplorerDebugViewModel {
  const PlayEvidenceExplorerDebugViewModel({
    required this.enabled,
    this.statusLabel,
    this.messageId,
    this.bundleId,
    this.groupCount = 0,
    this.itemCount = 0,
    this.linkIntentCount = 0,
    this.unavailableSourceCount = 0,
    this.duplicateEvidenceCollapsed = 0,
    this.empty = true,
  });

  final bool enabled;
  final String? statusLabel;
  final String? messageId;
  final String? bundleId;
  final int groupCount;
  final int itemCount;
  final int linkIntentCount;
  final int unavailableSourceCount;
  final int duplicateEvidenceCollapsed;
  final bool empty;

  factory PlayEvidenceExplorerDebugViewModel.fromResult(
    PlayEvidenceExplorerResult? result, {
    required bool enabled,
  }) {
    if (!enabled) {
      return const PlayEvidenceExplorerDebugViewModel(enabled: false);
    }
    if (result == null) {
      return const PlayEvidenceExplorerDebugViewModel(
        enabled: true,
        empty: true,
      );
    }
    final b = result.bundle;
    return PlayEvidenceExplorerDebugViewModel(
      enabled: true,
      statusLabel: result.status.labelPt,
      messageId: b?.messageId,
      bundleId: b?.id,
      groupCount: b?.groups.length ?? 0,
      itemCount: b?.itemCount ?? 0,
      linkIntentCount: b?.linkIntentCount ?? 0,
      unavailableSourceCount: b?.unavailableSourceCount ?? 0,
      duplicateEvidenceCollapsed: b?.duplicateEvidenceCollapsed ?? 0,
      empty: b == null || b.empty,
    );
  }
}

class PlayEvidenceLinkCoverageDebugViewModel {
  const PlayEvidenceLinkCoverageDebugViewModel({
    required this.enabled,
    this.statusLabel,
    this.associationCount = 0,
    this.exactCount = 0,
    this.consultedCount = 0,
    this.accepted = 0,
    this.rejected = 0,
    this.empty = true,
  });

  final bool enabled;
  final String? statusLabel;
  final int associationCount;
  final int exactCount;
  final int consultedCount;
  final int accepted;
  final int rejected;
  final bool empty;

  factory PlayEvidenceLinkCoverageDebugViewModel.fromResult(
    PlayEvidenceLinkCoverageResult? result, {
    required bool enabled,
  }) {
    if (!enabled) {
      return const PlayEvidenceLinkCoverageDebugViewModel(enabled: false);
    }
    if (result == null) {
      return const PlayEvidenceLinkCoverageDebugViewModel(
        enabled: true,
        empty: true,
      );
    }
    final c = result.coverage;
    final o = result.observation;
    return PlayEvidenceLinkCoverageDebugViewModel(
      enabled: true,
      statusLabel: result.status.labelPt,
      associationCount: c?.associationCount ?? 0,
      exactCount: c?.exactCount ?? 0,
      consultedCount: c?.consultedCount ?? 0,
      accepted: o.toolReferencesAccepted,
      rejected: o.toolReferencesRejected,
      empty: c == null || c.empty,
    );
  }
}

class PlayDecisionBriefDebugViewModel {
  const PlayDecisionBriefDebugViewModel({
    required this.enabled,
    this.statusLabel,
    this.messageId,
    this.briefId,
    this.sectionCount = 0,
    this.itemCount = 0,
    this.evidenceRefCount = 0,
    this.overallCoverage,
    this.empty = true,
  });

  final bool enabled;
  final String? statusLabel;
  final String? messageId;
  final String? briefId;
  final int sectionCount;
  final int itemCount;
  final int evidenceRefCount;
  final String? overallCoverage;
  final bool empty;

  factory PlayDecisionBriefDebugViewModel.fromResult(
    PlayDecisionBriefResult? result, {
    required bool enabled,
  }) {
    if (!enabled) {
      return const PlayDecisionBriefDebugViewModel(enabled: false);
    }
    if (result == null) {
      return const PlayDecisionBriefDebugViewModel(enabled: true, empty: true);
    }
    final b = result.brief;
    return PlayDecisionBriefDebugViewModel(
      enabled: true,
      statusLabel: result.status.labelPt,
      messageId: b?.messageId,
      briefId: b?.id,
      sectionCount: b?.sections.length ?? 0,
      itemCount: b?.itemCount ?? 0,
      evidenceRefCount: b?.evidenceRefCount ?? 0,
      overallCoverage: b?.overallCoverage.name,
      empty: b == null || b.empty,
    );
  }
}

/// FEATURE-017 — typed chip selection (catalog text only; no free copy).
class PlayGuidedFollowUpSelection {
  const PlayGuidedFollowUpSelection({
    required this.messageId,
    required this.followUpId,
    required this.text,
  });

  final String messageId;
  final String followUpId;

  /// Always catalog copy from the selected follow-up.
  final String text;
}

class PlayGuidedFollowUpsDebugViewModel {
  const PlayGuidedFollowUpsDebugViewModel({
    required this.enabled,
    this.statusLabel,
    this.itemCount = 0,
    this.duplicatesCollapsed = 0,
    this.limited = false,
    this.empty = true,
  });

  final bool enabled;
  final String? statusLabel;
  final int itemCount;
  final int duplicatesCollapsed;
  final bool limited;
  final bool empty;

  factory PlayGuidedFollowUpsDebugViewModel.fromResult(
    PlayGuidedFollowUpsResult? result, {
    required bool enabled,
  }) {
    if (!enabled) {
      return const PlayGuidedFollowUpsDebugViewModel(enabled: false);
    }
    if (result == null) {
      return const PlayGuidedFollowUpsDebugViewModel(
        enabled: true,
        empty: true,
      );
    }
    final set = result.followUps;
    return PlayGuidedFollowUpsDebugViewModel(
      enabled: true,
      statusLabel: result.status.labelPt,
      itemCount: set?.items.length ?? 0,
      duplicatesCollapsed: set?.duplicatesCollapsed ?? 0,
      limited: set?.limited ?? false,
      empty: set == null || set.empty,
    );
  }
}

class PlayFollowUpContinuityDebugViewModel {
  const PlayFollowUpContinuityDebugViewModel({
    required this.enabled,
    this.statusLabel,
    this.armed = false,
    this.kindLabel,
    this.triggerCount = 0,
    this.attached = 0,
    this.stale = 0,
    this.mismatched = 0,
    this.fallbacks = 0,
    this.empty = true,
  });

  final bool enabled;
  final String? statusLabel;
  final bool armed;
  final String? kindLabel;
  final int triggerCount;
  final int attached;
  final int stale;
  final int mismatched;
  final int fallbacks;
  final bool empty;

  factory PlayFollowUpContinuityDebugViewModel.fromResult(
    PlayFollowUpContinuationResult? result, {
    required bool enabled,
    PlayFollowUpAnchor? pendingAnchor,
    PlayFollowUpAnchorPhase phase = PlayFollowUpAnchorPhase.none,
  }) {
    if (!enabled) {
      return const PlayFollowUpContinuityDebugViewModel(enabled: false);
    }
    final o = result?.observation;
    final anchor = pendingAnchor;
    return PlayFollowUpContinuityDebugViewModel(
      enabled: true,
      statusLabel: result?.status.labelPt ?? phase.labelPt,
      armed:
          phase == PlayFollowUpAnchorPhase.armed ||
          phase == PlayFollowUpAnchorPhase.restoredAfterFailure ||
          phase == PlayFollowUpAnchorPhase.inFlight,
      kindLabel: anchor?.kind.name,
      triggerCount: anchor?.triggers.length ?? 0,
      attached: o?.followUpContinuitiesAttached ?? 0,
      stale: o?.followUpContinuityStale ?? 0,
      mismatched: o?.followUpContinuityMismatched ?? 0,
      fallbacks: o?.followUpContinuityFallbacks ?? 0,
      empty: result == null && anchor == null,
    );
  }
}

class PlayTurnIntegrityDebugViewModel {
  const PlayTurnIntegrityDebugViewModel({
    required this.enabled,
    this.statusLabel,
    this.issueCount = 0,
    this.errorCount = 0,
    this.warningCount = 0,
    this.reportsBuilt = 0,
    this.consistent = 0,
    this.limited = 0,
    this.inconsistent = 0,
    this.fallbacks = 0,
  });

  final bool enabled;
  final String? statusLabel;
  final int issueCount;
  final int errorCount;
  final int warningCount;
  final int reportsBuilt;
  final int consistent;
  final int limited;
  final int inconsistent;
  final int fallbacks;

  factory PlayTurnIntegrityDebugViewModel.fromResult(
    PlayTurnIntegrityResult? result, {
    required bool enabled,
  }) {
    if (!enabled) {
      return const PlayTurnIntegrityDebugViewModel(enabled: false);
    }
    if (result == null) {
      return const PlayTurnIntegrityDebugViewModel(enabled: true);
    }
    final o = result.observation;
    final report = result.report;
    return PlayTurnIntegrityDebugViewModel(
      enabled: true,
      statusLabel: result.status.labelPt,
      issueCount: report?.issueCount ?? 0,
      errorCount: report?.errorCount ?? 0,
      warningCount: report?.warningCount ?? 0,
      reportsBuilt: o.turnIntegrityReportsBuilt,
      consistent: o.turnIntegrityConsistent,
      limited: o.turnIntegrityLimited,
      inconsistent: o.turnIntegrityInconsistent,
      fallbacks: o.turnIntegrityFallbacks,
    );
  }
}

class PlayGroundedContextPackDebugViewModel {
  const PlayGroundedContextPackDebugViewModel({
    required this.enabled,
    this.statusLabel,
    this.entryCount = 0,
    this.sourceCount = 0,
    this.totalScalars = 0,
    this.truncatedEntries = 0,
    this.truncatedByBudget = 0,
    this.continuityRejected = 0,
    this.materialSanitizations = 0,
    this.sourcesExcludedByBudget = 0,
    this.externalTransmissionAllowed = false,
    this.policyVersion = 1,
    this.budgetVersion = 1,
  });

  final bool enabled;
  final String? statusLabel;
  final int entryCount;
  final int sourceCount;
  final int totalScalars;
  final int truncatedEntries;
  final int truncatedByBudget;
  final int continuityRejected;
  final int materialSanitizations;
  final int sourcesExcludedByBudget;
  final bool externalTransmissionAllowed;
  final int policyVersion;
  final int budgetVersion;

  factory PlayGroundedContextPackDebugViewModel.fromResult(
    PlayGroundedContextPackResult? result, {
    required bool enabled,
  }) {
    if (!enabled) {
      return const PlayGroundedContextPackDebugViewModel(enabled: false);
    }
    if (result == null) {
      return const PlayGroundedContextPackDebugViewModel(enabled: true);
    }
    final pack = result.pack;
    final o = result.observation;
    return PlayGroundedContextPackDebugViewModel(
      enabled: true,
      statusLabel: result.status.labelPt,
      entryCount: pack?.entryCount ?? 0,
      sourceCount: pack?.sourceCount ?? 0,
      totalScalars: pack?.totalScalars ?? 0,
      truncatedEntries: pack?.truncatedEntries ?? o.truncatedEntries,
      truncatedByBudget: pack?.truncatedByBudget ?? o.truncatedByBudget,
      continuityRejected: pack?.continuityRejected ?? o.continuityRejected,
      materialSanitizations:
          pack?.materialSanitizations ?? o.materialSanitizations,
      sourcesExcludedByBudget:
          pack?.sourcesExcludedByBudget ?? o.sourcesExcludedByBudget,
      externalTransmissionAllowed: false,
      policyVersion: PlayGroundedContextPolicy.policyVersion,
      budgetVersion: PlayGroundedContextBudget.budgetVersion,
    );
  }
}

class PlayAiConsentViewModel {
  const PlayAiConsentViewModel({
    required this.enabled,
    this.statusLabel,
    this.canAuthorize = false,
    this.canDeny = false,
    this.canRevoke = false,
    this.canPrepareRequest = false,
    this.canExecuteLocalModel = false,
    this.showPreparedBanner = false,
    this.isExecutingLocalModel = false,
    this.providerLabel,
    this.modelLabel,
    this.processorLabel,
    this.regionLabel,
    this.retentionLabel,
    this.trainingLabel,
    this.isExternal = false,
    this.entryCount = 0,
    this.sourceCount = 0,
    this.transparencyLines = const [],
    this.disclosureId,
    this.remainingUses = 0,
    this.blockReason,
  });

  final bool enabled;
  final String? statusLabel;
  final bool canAuthorize;
  final bool canDeny;
  final bool canRevoke;
  final bool canPrepareRequest;
  final bool canExecuteLocalModel;
  final bool showPreparedBanner;
  final bool isExecutingLocalModel;
  final String? providerLabel;
  final String? modelLabel;
  final String? processorLabel;
  final String? regionLabel;
  final String? retentionLabel;
  final String? trainingLabel;
  final bool isExternal;
  final int entryCount;
  final int sourceCount;
  final List<String> transparencyLines;
  final String? disclosureId;
  final int remainingUses;
  final String? blockReason;

  static const preparedBannerLabelPt =
      'Solicitação preparada — ainda não enviada';

  static const executeLocalLabelPt = 'Executar simulação local';
  static const executingLocalLabelPt = 'Executando simulação local…';
  static const deterministicLocalWarningLabelPt =
      'Teste local determinístico — nenhuma IA remota será contatada.';

  factory PlayAiConsentViewModel.fromResult(
    PlayAiConsentResult? result, {
    required bool enabled,
    bool isActiveGrantForMessage = false,
    bool isCurrentConsentContext = false,
    bool hasPreparedRequest = false,
    bool prepareEnabled = false,
    bool executeEnabled = false,
    bool isBusy = false,
    bool isExecuting = false,
  }) {
    if (!enabled) {
      return const PlayAiConsentViewModel(enabled: false);
    }
    if (result == null) {
      return const PlayAiConsentViewModel(enabled: true);
    }
    final d = result.disclosure;
    final dest = d?.destination;
    final reauthorizable =
        result.status == PlayAiConsentStatus.disclosureReady ||
        result.status == PlayAiConsentStatus.consentDenied ||
        result.status == PlayAiConsentStatus.consentRevoked ||
        result.status == PlayAiConsentStatus.consentConsumed;
    final authorizable =
        isCurrentConsentContext &&
        reauthorizable &&
        dest != null &&
        dest.isEligible;
    final canRevoke =
        isCurrentConsentContext &&
        result.status == PlayAiConsentStatus.consentGranted &&
        isActiveGrantForMessage;
    final canPrepare =
        prepareEnabled &&
        isCurrentConsentContext &&
        isActiveGrantForMessage &&
        result.status == PlayAiConsentStatus.consentGranted &&
        !hasPreparedRequest &&
        !isBusy &&
        !isExecuting;
    final canExecute =
        executeEnabled &&
        isCurrentConsentContext &&
        isActiveGrantForMessage &&
        result.status == PlayAiConsentStatus.consentGranted &&
        hasPreparedRequest &&
        !isBusy &&
        !isExecuting;
    String? blockReason;
    if (result.status == PlayAiConsentStatus.destinationRequired) {
      blockReason = 'Destino de IA não configurado.';
    } else if (result.status == PlayAiConsentStatus.destinationIneligible) {
      blockReason = 'Destino de IA inelegível para autorização.';
    } else if (result.status == PlayAiConsentStatus.packUnavailable) {
      blockReason = 'Pacote grounded indisponível para autorização.';
    } else if (result.status == PlayAiConsentStatus.consentInvalidated) {
      blockReason = 'Consentimento invalidado; não pode reautorizar.';
    }
    return PlayAiConsentViewModel(
      enabled: true,
      statusLabel: result.status.labelPt,
      canAuthorize: authorizable,
      canDeny: authorizable,
      canRevoke: canRevoke,
      canPrepareRequest: canPrepare,
      canExecuteLocalModel: canExecute,
      showPreparedBanner: hasPreparedRequest && isCurrentConsentContext,
      isExecutingLocalModel: isExecuting,
      providerLabel: dest?.providerKey?.labelPt,
      modelLabel: dest?.modelKey?.labelPt,
      processorLabel: dest?.processorKey?.labelPt,
      regionLabel: dest?.region.labelPt,
      retentionLabel: dest?.retention.labelPt,
      trainingLabel: dest?.training.labelPt,
      isExternal: dest?.isExternal ?? false,
      entryCount: d?.entryCount ?? 0,
      sourceCount: d?.sourceCount ?? 0,
      transparencyLines: d?.transparencyLinesPt ?? const [],
      disclosureId: d?.id,
      remainingUses: result.receipt?.remainingUses ?? 0,
      blockReason: blockReason,
    );
  }
}

class PlayAiConsentDebugViewModel {
  const PlayAiConsentDebugViewModel({
    required this.enabled,
    this.statusLabel,
    this.disclosureId,
    this.destinationId,
    this.packId,
    this.generation = 0,
    this.remainingUses = 0,
    this.policyVersion = 1,
    this.budgetVersion = 1,
  });

  final bool enabled;
  final String? statusLabel;
  final String? disclosureId;
  final String? destinationId;
  final String? packId;
  final int generation;
  final int remainingUses;
  final int policyVersion;
  final int budgetVersion;

  factory PlayAiConsentDebugViewModel.fromResult(
    PlayAiConsentResult? result, {
    required bool enabled,
    int generation = 0,
  }) {
    if (!enabled) {
      return const PlayAiConsentDebugViewModel(enabled: false);
    }
    if (result == null) {
      return PlayAiConsentDebugViewModel(enabled: true, generation: generation);
    }
    return PlayAiConsentDebugViewModel(
      enabled: true,
      statusLabel: result.status.labelPt,
      disclosureId: result.disclosure?.id,
      destinationId: result.disclosure?.destinationId,
      packId: result.disclosure?.packId,
      generation: generation,
      remainingUses: result.receipt?.remainingUses ?? 0,
      policyVersion: PlayAiConsentPolicy.policyVersion,
      budgetVersion: result.disclosure?.budgetVersion ?? 1,
    );
  }
}

/// FEATURE-023 — debug VM (IDs/status/versions/counts; never raw text).
class PlayConsentedRequestDebugViewModel {
  const PlayConsentedRequestDebugViewModel({
    required this.enabled,
    this.statusLabel,
    this.leaseId,
    this.envelopeId,
    this.packId,
    this.receiptId,
    this.requestPolicyVersion = 1,
    this.instructionCatalogVersion = 1,
    this.segmentCount = 0,
    this.entryCount = 0,
    this.totalScalarCount = 0,
    this.hasLimitations = false,
    this.causesTransmission = false,
    this.invokesProvider = false,
    this.consumesConsent = false,
    this.persistsEnvelope = false,
  });

  final bool enabled;
  final String? statusLabel;
  final String? leaseId;
  final String? envelopeId;
  final String? packId;
  final String? receiptId;
  final int requestPolicyVersion;
  final int instructionCatalogVersion;
  final int segmentCount;
  final int entryCount;
  final int totalScalarCount;
  final bool hasLimitations;
  final bool causesTransmission;
  final bool invokesProvider;
  final bool consumesConsent;
  final bool persistsEnvelope;

  factory PlayConsentedRequestDebugViewModel.fromResult(
    PlayConsentedRequestResult? result, {
    required bool enabled,
    PlayAiAuthorizationLease? activeLease,
    PlayConsentedRequestEnvelope? activeEnvelope,
  }) {
    if (!enabled) {
      return const PlayConsentedRequestDebugViewModel(enabled: false);
    }
    final lease = result?.lease ?? activeLease;
    final envelope = result?.envelope ?? activeEnvelope;
    if (result == null && lease == null && envelope == null) {
      return const PlayConsentedRequestDebugViewModel(enabled: true);
    }
    return PlayConsentedRequestDebugViewModel(
      enabled: true,
      statusLabel: result?.status.name,
      leaseId: lease?.id,
      envelopeId: envelope?.id,
      packId: lease?.packId,
      receiptId: lease?.receiptId,
      requestPolicyVersion:
          envelope?.requestPolicyVersion ??
          lease?.requestPolicyVersion ??
          PlayConsentedRequestPolicy.requestPolicyVersion,
      instructionCatalogVersion:
          envelope?.instructionCatalogVersion ??
          lease?.instructionCatalogVersion ??
          PlayConsentedRequestPolicy.instructionCatalogVersion,
      segmentCount: envelope?.segments.length ?? 0,
      entryCount: envelope?.entryCount ?? 0,
      totalScalarCount: envelope?.totalScalarCount ?? 0,
      hasLimitations: envelope?.hasLimitations ?? false,
    );
  }

  Map<String, Object?> toDeterministicMap() => {
    'enabled': enabled,
    'statusLabel': statusLabel,
    'leaseId': leaseId,
    'envelopeId': envelopeId,
    'packId': packId,
    'receiptId': receiptId,
    'requestPolicyVersion': requestPolicyVersion,
    'instructionCatalogVersion': instructionCatalogVersion,
    'segmentCount': segmentCount,
    'entryCount': entryCount,
    'totalScalarCount': totalScalarCount,
    'hasLimitations': hasLimitations,
    'causesTransmission': causesTransmission,
    'invokesProvider': invokesProvider,
    'consumesConsent': consumesConsent,
    'persistsEnvelope': persistsEnvelope,
  };
}

/// FEATURE-024 — debug VM (status / final 024 IDs / hex16 keys / counts only).
class PlayAuthorizedLocalExecutionDebugViewModel {
  const PlayAuthorizedLocalExecutionDebugViewModel({
    required this.enabled,
    this.statusLabel,
    this.planId,
    this.recordId,
    this.outputId = '',
    this.consumedReceiptKey = '',
    this.providerInvoked = false,
    this.consentConsumed = false,
    this.timeout = false,
    this.localExecutionsCompleted = 0,
    this.localExecutionConsentsConsumed = 0,
    this.providerInvocations = 0,
    this.contentIsUntrustedModelOutput = true,
    this.persistsOutput = false,
  });

  final bool enabled;
  final String? statusLabel;
  final String? planId;
  final String? recordId;
  final String outputId;
  final String consumedReceiptKey;
  final bool providerInvoked;
  final bool consentConsumed;
  final bool timeout;
  final int localExecutionsCompleted;
  final int localExecutionConsentsConsumed;
  final int providerInvocations;
  final bool contentIsUntrustedModelOutput;
  final bool persistsOutput;

  factory PlayAuthorizedLocalExecutionDebugViewModel.fromResult(
    PlayAuthorizedLocalExecutionResult? result, {
    required bool enabled,
  }) {
    if (!enabled) {
      return const PlayAuthorizedLocalExecutionDebugViewModel(enabled: false);
    }
    if (result == null) {
      return const PlayAuthorizedLocalExecutionDebugViewModel(enabled: true);
    }
    final record = result.record;
    final obs = result.observation;
    return PlayAuthorizedLocalExecutionDebugViewModel(
      enabled: true,
      statusLabel: result.status.name,
      planId: record?.planId,
      recordId: record?.id,
      outputId: record?.outputId ?? '',
      consumedReceiptKey: record?.consumedReceiptKey ?? '',
      providerInvoked: record?.providerInvoked ?? false,
      consentConsumed: record?.consentConsumed ?? false,
      timeout: record?.timeout ?? false,
      localExecutionsCompleted: obs.localExecutionsCompleted,
      localExecutionConsentsConsumed: obs.localExecutionConsentsConsumed,
      providerInvocations: obs.providerInvocations,
      contentIsUntrustedModelOutput:
          PlayAuthorizedLocalExecutionPolicy.contentIsUntrustedModelOutput,
      persistsOutput: PlayAuthorizedLocalExecutionPolicy.persistsOutput,
    );
  }

  Map<String, Object?> toDeterministicMap() => {
    'enabled': enabled,
    'statusLabel': statusLabel,
    'planId': planId,
    'recordId': recordId,
    'outputId': outputId,
    'consumedReceiptKey': consumedReceiptKey,
    'providerInvoked': providerInvoked,
    'consentConsumed': consentConsumed,
    'timeout': timeout,
    'localExecutionsCompleted': localExecutionsCompleted,
    'localExecutionConsentsConsumed': localExecutionConsentsConsumed,
    'providerInvocations': providerInvocations,
    'contentIsUntrustedModelOutput': contentIsUntrustedModelOutput,
    'persistsOutput': persistsOutput,
  };
}

/// FEATURE-025 — presentation derived from 024 + 025.
class PlayModelOutputPresentationViewModel {
  const PlayModelOutputPresentationViewModel({
    required this.statusLabel,
    required this.displayAllowed,
    required this.displayWithCaution,
    this.displayText,
    required this.showBlockedNotice,
    required this.showDisclaimer,
    this.outputKey = '',
    this.reviewId = '',
  });

  final String statusLabel;
  final bool displayAllowed;
  final bool displayWithCaution;
  final String? displayText;
  final bool showBlockedNotice;
  final bool showDisclaimer;
  final String outputKey;
  final String reviewId;

  factory PlayModelOutputPresentationViewModel.fromResults({
    required PlayAuthorizedLocalExecutionResult? execution024,
    required PlayModelOutputIntegrityResult? integrity025,
    required bool integrityCapEnabled,
  }) {
    final output = execution024?.output;
    final completed =
        execution024?.status == PlayAuthorizedLocalExecutionStatus.completed &&
        output != null;
    final outputKey = output == null
        ? ''
        : playModelOutputIntegrityOutputKey(output.id);

    // Legacy 024 presentation ONLY when capability is off, or the gate
    // explicitly reports capabilityDisabled. Cap on + null integrity is
    // fail-closed (never show output.text).
    final useLegacy =
        !integrityCapEnabled ||
        integrity025?.status ==
            PlayModelOutputIntegrityStatus.capabilityDisabled;

    if (useLegacy) {
      return PlayModelOutputPresentationViewModel(
        statusLabel:
            integrity025?.status.name ?? execution024?.status.name ?? 'none',
        displayAllowed: completed,
        displayWithCaution: false,
        displayText: completed ? output.text : null,
        showBlockedNotice: false,
        showDisclaimer: completed,
        outputKey: outputKey,
        reviewId: '',
      );
    }

    if (integrity025 == null) {
      return PlayModelOutputPresentationViewModel(
        statusLabel: 'integrityMissing',
        displayAllowed: false,
        displayWithCaution: false,
        displayText: null,
        showBlockedNotice: output != null,
        showDisclaimer: false,
        outputKey: outputKey,
        reviewId: '',
      );
    }

    final allowed = integrity025.displayAllowed;
    return PlayModelOutputPresentationViewModel(
      statusLabel: integrity025.status.name,
      displayAllowed: allowed,
      displayWithCaution: integrity025.displayWithCaution,
      displayText: allowed && output != null ? output.text : null,
      showBlockedNotice: !allowed && output != null,
      showDisclaimer: allowed,
      outputKey: outputKey,
      reviewId: integrity025.review?.id ?? '',
    );
  }

  Map<String, Object?> toDeterministicMap() => {
    'statusLabel': statusLabel,
    'displayAllowed': displayAllowed,
    'displayWithCaution': displayWithCaution,
    'hasDisplayText': displayText != null,
    'showBlockedNotice': showBlockedNotice,
    'showDisclaimer': showDisclaimer,
    'outputKey': outputKey,
    'reviewId': reviewId,
  };
}

/// FEATURE-025 — debug VM (never carries displayText).
class PlayModelOutputIntegrityDebugViewModel {
  const PlayModelOutputIntegrityDebugViewModel({
    required this.enabled,
    this.statusLabel,
    this.reviewId = '',
    this.errorCount = 0,
    this.warningCount = 0,
    this.correlationKey = '',
    this.hasCorrelation = false,
  });

  final bool enabled;
  final String? statusLabel;
  final String reviewId;
  final int errorCount;
  final int warningCount;
  final String correlationKey;
  final bool hasCorrelation;

  factory PlayModelOutputIntegrityDebugViewModel.fromResult(
    PlayModelOutputIntegrityResult? result, {
    required bool enabled,
  }) {
    if (!enabled) {
      return const PlayModelOutputIntegrityDebugViewModel(enabled: false);
    }
    if (result == null) {
      return const PlayModelOutputIntegrityDebugViewModel(enabled: true);
    }
    final review = result.review;
    return PlayModelOutputIntegrityDebugViewModel(
      enabled: true,
      statusLabel: result.status.name,
      reviewId: review?.id ?? '',
      errorCount: review?.errorCount ?? 0,
      warningCount: review?.warningCount ?? 0,
      correlationKey: review?.correlationKey ?? '',
      hasCorrelation: (review?.correlationKey ?? '').isNotEmpty,
    );
  }

  Map<String, Object?> toDeterministicMap() => {
    'enabled': enabled,
    'statusLabel': statusLabel,
    'reviewId': reviewId,
    'errorCount': errorCount,
    'warningCount': warningCount,
    'hasCorrelation': hasCorrelation,
    'correlationKey': correlationKey,
  };
}
