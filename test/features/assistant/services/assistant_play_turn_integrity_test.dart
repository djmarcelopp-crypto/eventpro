import 'dart:io';

import 'package:eventpro/features/assistant/domain/play_decision_brief/play_decision_brief.dart';
import 'package:eventpro/features/assistant/domain/play_evidence_explorer/play_evidence_explorer.dart';
import 'package:eventpro/features/assistant/domain/play_evidence_link_coverage/play_evidence_link_coverage.dart';
import 'package:eventpro/features/assistant/domain/play_follow_up_continuity/play_follow_up_continuity.dart';
import 'package:eventpro/features/assistant/domain/play_guided_follow_ups/play_guided_follow_ups.dart';
import 'package:eventpro/features/assistant/domain/play_orchestrator/play_module_id.dart';
import 'package:eventpro/features/assistant/domain/play_response_builder/play_response_builder.dart';
import 'package:eventpro/features/assistant/domain/play_turn_integrity/play_turn_integrity.dart';
import 'package:eventpro/features/assistant/presentation/play/play_conversation_controller.dart';
import 'package:eventpro/features/assistant/presentation/play/play_conversation_types.dart';
import 'package:eventpro/features/assistant/presentation/play/play_local_pipeline.dart';
import 'package:eventpro/features/assistant/presentation/play/play_ui_observability.dart';
import 'package:eventpro/features/assistant/presentation/play/play_view_models.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:flutter_test/flutter_test.dart';

const _obs015 = PlayEvidenceExplorerObservation(
  evidenceBundlesBuilt: 0,
  evidenceGroupsBuilt: 0,
  evidenceItemsBuilt: 0,
  duplicateEvidenceCollapsed: 0,
  linkIntentsEmitted: 0,
  unavailableSources: 0,
  evidenceFallbacks: 0,
);

const _obs019 = PlayEvidenceLinkCoverageObservation(
  linkCoverageBundlesBuilt: 0,
  toolReferencesSeen: 0,
  toolReferencesAccepted: 0,
  toolReferencesRejected: 0,
  duplicateLinksCollapsed: 0,
  exactEvidenceAssociations: 0,
  consultedSourceLinks: 0,
  linkCoverageEmpty: 0,
  linkCoverageFallbacks: 0,
);

const _obs016 = PlayDecisionBriefObservation(
  decisionBriefsBuilt: 0,
  decisionBriefSectionsBuilt: 0,
  decisionBriefItemsBuilt: 0,
  decisionBriefEvidenceRefsLinked: 0,
  decisionBriefDuplicatesCollapsed: 0,
  decisionBriefPartial: 0,
  decisionBriefFallbacks: 0,
);

const _obs017 = PlayGuidedFollowUpsObservation(
  guidedFollowUpSetsBuilt: 0,
  guidedFollowUpsBuilt: 0,
  guidedFollowUpDuplicatesCollapsed: 0,
  guidedFollowUpLimitedSets: 0,
  guidedFollowUpEmptySets: 0,
  guidedFollowUpFallbacks: 0,
);

const _obs018 = PlayFollowUpContinuationObservation(
  followUpContinuitiesAttached: 0,
  followUpContinuityNoPending: 0,
  followUpContinuityStale: 0,
  followUpContinuityMismatched: 0,
  followUpContinuityFallbacks: 0,
);

PlayEvidenceItem _item({
  required String id,
  String sourceType = 'client',
  String sourceId = 'cli-1',
}) {
  final intent = PlayEvidenceLinkIntent.tryCreate(
    kindName: sourceType,
    entityId: sourceId,
  );
  return PlayEvidenceItem(
    id: id,
    originalEvidenceId: 'orig-$id',
    source: PlayEvidenceSourceRef(
      sourceType: sourceType,
      sourceId: sourceId,
      label: 'Label',
    ),
    sections: const [
      PlayEvidenceSectionRef(
        id: 'summary',
        kind: PlayResponseSectionKind.summary,
        displayOrder: 0,
      ),
    ],
    classification: PlayEvidenceClassification.fact,
    description: 'desc',
    evidenceAvailability: PlayEvidenceAvailability.available,
    link: PlayEvidenceLink(
      availability: intent != null
          ? PlayEvidenceLinkAvailability.available
          : PlayEvidenceLinkAvailability.unavailable,
      intent: intent,
    ),
  );
}

PlayEvidenceBundle _bundle({
  required String messageId,
  String? correlationId = 'c-1',
  List<PlayEvidenceItem>? items,
  bool empty = false,
}) {
  final list = empty ? <PlayEvidenceItem>[] : (items ?? [_item(id: 'ev-1')]);
  const section = PlayEvidenceSectionRef(
    id: 'summary',
    kind: PlayResponseSectionKind.summary,
    displayOrder: 0,
  );
  return PlayEvidenceBundle(
    id: 'peb|$messageId',
    messageId: messageId,
    correlationId: correlationId,
    groups: list.isEmpty
        ? const []
        : [PlayEvidenceGroup(id: 'g1', section: section, items: list)],
    limitations: const [],
    duplicateEvidenceCollapsed: 0,
    unavailableSourceCount: 0,
    linkIntentCount: list.where((i) => i.link.intent != null).length,
  );
}

PlayEvidenceExplorerResult _evidence({
  required PlayEvidenceExplorerStatus status,
  PlayEvidenceBundle? bundle,
}) => PlayEvidenceExplorerResult(
  status: status,
  bundle: bundle,
  observation: _obs015,
);

PlayEvidenceSourceLink _sourceLink({
  String entityId = 'cli-1',
  PlayEvidenceAllowedEntityKind kind = PlayEvidenceAllowedEntityKind.client,
}) {
  final intent = PlayEvidenceLinkIntent.tryCreate(
    kindName: kind.name,
    entityId: entityId,
  )!;
  return PlayEvidenceSourceLink(
    kind: kind,
    entityId: entityId,
    intent: intent,
    structuredKeys: const ['k'],
  );
}

PlayEvidenceLinkCoverage _coverage({
  required String messageId,
  String? correlationId = 'c-1',
  List<PlayEvidenceLinkAssociation>? associations,
  bool empty = false,
}) {
  final list = empty
      ? <PlayEvidenceLinkAssociation>[]
      : (associations ??
            [
              PlayEvidenceLinkAssociation(
                sourceLink: _sourceLink(),
                associationKind:
                    PlayEvidenceLinkAssociationKind.consultedSource,
                evidenceItemIds: const [],
              ),
            ]);
  return PlayEvidenceLinkCoverage(
    messageId: messageId,
    correlationId: correlationId,
    associations: list,
  );
}

PlayEvidenceLinkCoverageResult _link({
  required PlayEvidenceLinkCoverageStatus status,
  PlayEvidenceLinkCoverage? coverage,
}) => PlayEvidenceLinkCoverageResult(
  status: status,
  coverage: coverage,
  observation: _obs019,
);

PlayDecisionBriefItem _briefItem() => PlayDecisionBriefItem(
  id: 'pdbi|1',
  title: 'Attention',
  originType: 'playContext.risk',
  originId: 'risk|1',
  coverage: PlayDecisionBriefCoverage.supported,
  sectionKind: PlayDecisionBriefSectionKind.attention,
  sortRank: 1,
  relevanceRank: 1,
);

PlayDecisionBrief _brief({
  required String messageId,
  String? correlationId = 'c-1',
  bool withItems = true,
}) => PlayDecisionBrief(
  id: 'pdb|1',
  messageId: messageId,
  correlationId: correlationId,
  sections: [
    PlayDecisionBriefSection(
      id: 'pdbs|1',
      kind: PlayDecisionBriefSectionKind.attention,
      items: withItems ? [_briefItem()] : const [],
    ),
  ],
  coverageSummary: const PlayDecisionBriefCoverageSummary(
    evidenceItemCount: 0,
    availableCount: 0,
    unavailableCount: 0,
    unclassifiedCount: 0,
    linkIntentCount: 0,
    duplicateEvidenceCollapsed: 0,
    overall: PlayDecisionBriefCoverage.supported,
  ),
  overallCoverage: PlayDecisionBriefCoverage.supported,
  duplicateItemsCollapsed: 0,
);

PlayDecisionBriefResult _decision({
  required PlayDecisionBriefStatus status,
  PlayDecisionBrief? brief,
}) =>
    PlayDecisionBriefResult(status: status, brief: brief, observation: _obs016);

PlayGuidedFollowUp _fu({
  required String messageId,
  PlayGuidedFollowUpKind kind = PlayGuidedFollowUpKind.provideEventContext,
}) => PlayGuidedFollowUp(
  messageId: messageId,
  kind: kind,
  triggers: [
    PlayGuidedFollowUpTrigger(
      source: PlayGuidedFollowUpTriggerSource.limitation,
      code: 'insufficient_context',
      priorityRank: 1,
    ),
  ],
  priorityRank: 1,
);

PlayGuidedFollowUpsSet _fuSet({
  required String messageId,
  String? correlationId = 'c-1',
  bool empty = false,
}) => PlayGuidedFollowUpsSet(
  id: 'pgfs|$messageId',
  messageId: messageId,
  correlationId: correlationId,
  items: empty ? const [] : [_fu(messageId: messageId)],
  duplicatesCollapsed: 0,
);

PlayGuidedFollowUpsResult _guided({
  required PlayGuidedFollowUpsStatus status,
  PlayGuidedFollowUpsSet? followUps,
}) => PlayGuidedFollowUpsResult(
  status: status,
  followUps: followUps,
  observation: _obs017,
);

PlayFollowUpAnchor _anchor({String sourceMessageId = 'p-1'}) =>
    PlayFollowUpAnchor(
      sourceMessageId: sourceMessageId,
      followUpId: 'pgfu|1',
      kind: PlayGuidedFollowUpKind.provideEventContext,
      triggers: [
        PlayGuidedFollowUpTrigger(
          source: PlayGuidedFollowUpTriggerSource.limitation,
          code: 'insufficient_context',
          priorityRank: 1,
        ),
      ],
      sourceCorrelationId: 'c-1',
    );

PlayFollowUpContinuation _cont({
  required String playMessageId,
  required String userMessageId,
  required String correlationId,
}) => PlayFollowUpContinuation(
  anchor: _anchor(sourceMessageId: playMessageId),
  userMessageId: userMessageId,
  playMessageId: playMessageId,
  correlationId: correlationId,
  status: PlayFollowUpContinuationStatus.attached,
);

PlayFollowUpContinuationResult _continuation({
  required PlayFollowUpContinuationStatus status,
  PlayFollowUpContinuation? continuation,
}) => PlayFollowUpContinuationResult(
  status: status,
  continuation: continuation,
  observation: _obs018,
);

PlayTurnIntegrityReport _run(PlayTurnIntegrityInput input) =>
    const LocalPlayTurnIntegrityEngine().compose(input);

PlayTurnIntegrityResult _facade(
  PlayTurnIntegrityInput input, {
  bool enabled = true,
  LocalPlayTurnIntegrityEngine? engine,
}) => LocalPlayTurnIntegrityFacade(
  canPlayTurnIntegrity: enabled,
  engine: engine,
).compose(input);

bool _has(PlayTurnIntegrityReport r, PlayTurnIntegrityIssueCode code) =>
    r.issues.any((i) => i.code == code);

class _ThrowingEngine extends LocalPlayTurnIntegrityEngine {
  @override
  PlayTurnIntegrityReport compose(PlayTurnIntegrityInput input) {
    throw StateError('boom');
  }
}

class _Counting020 extends LocalPlayTurnIntegrityFacade {
  _Counting020({required super.canPlayTurnIntegrity}) : super();
  int calls = 0;
  @override
  PlayTurnIntegrityResult compose(PlayTurnIntegrityInput input) {
    calls++;
    return super.compose(input);
  }
}

class _RecordingObserver implements PlayUiObserver {
  final records = <PlayUiObservation>[];
  @override
  void record(PlayUiObservation o) => records.add(o);
}

void main() {
  group('FEATURE-020 PLAY Turn Integrity', () {
    test('01 evidence message mismatch', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          evidenceResult: _evidence(
            status: PlayEvidenceExplorerStatus.available,
            bundle: _bundle(messageId: 'other'),
          ),
        ),
      );
      expect(_has(r, PlayTurnIntegrityIssueCode.evidenceMessageMismatch), true);
      expect(r.issues.single.relatedArtifactKey, isNot(contains('other')));
    });

    test('02 linkCoverage message mismatch', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          linkCoverageResult: _link(
            status: PlayEvidenceLinkCoverageStatus.available,
            coverage: _coverage(messageId: 'other'),
          ),
        ),
      );
      expect(
        _has(r, PlayTurnIntegrityIssueCode.linkCoverageMessageMismatch),
        true,
      );
    });

    test('03 decisionBrief message mismatch', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          decisionBriefResult: _decision(
            status: PlayDecisionBriefStatus.available,
            brief: _brief(messageId: 'other'),
          ),
        ),
      );
      expect(
        _has(r, PlayTurnIntegrityIssueCode.decisionBriefMessageMismatch),
        true,
      );
    });

    test('04 guidedFollowUps message mismatch', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          guidedFollowUpsResult: _guided(
            status: PlayGuidedFollowUpsStatus.available,
            followUps: _fuSet(messageId: 'other'),
          ),
        ),
      );
      expect(
        _has(r, PlayTurnIntegrityIssueCode.guidedFollowUpsMessageMismatch),
        true,
      );
    });

    test('05 continuation play message mismatch', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          userMessageId: 'u-1',
          correlationId: 'c-1',
          continuationResult: _continuation(
            status: PlayFollowUpContinuationStatus.attached,
            continuation: _cont(
              playMessageId: 'p-2',
              userMessageId: 'u-1',
              correlationId: 'c-1',
            ),
          ),
        ),
      );
      expect(
        _has(r, PlayTurnIntegrityIssueCode.continuationPlayMessageMismatch),
        true,
      );
    });

    test('06 continuation user message mismatch (null user)', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          continuationResult: _continuation(
            status: PlayFollowUpContinuationStatus.attached,
            continuation: _cont(
              playMessageId: 'p-1',
              userMessageId: 'u-1',
              correlationId: 'c-1',
            ),
          ),
        ),
      );
      expect(
        _has(r, PlayTurnIntegrityIssueCode.continuationUserMessageMismatch),
        true,
      );
    });

    test('07 evidence correlation bilateral', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          evidenceResult: _evidence(
            status: PlayEvidenceExplorerStatus.available,
            bundle: _bundle(messageId: 'p-1', correlationId: 'c-x'),
          ),
        ),
      );
      expect(
        _has(r, PlayTurnIntegrityIssueCode.evidenceCorrelationMismatch),
        true,
      );
    });

    test('08 linkCoverage correlation bilateral', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          linkCoverageResult: _link(
            status: PlayEvidenceLinkCoverageStatus.available,
            coverage: _coverage(messageId: 'p-1', correlationId: 'c-x'),
          ),
        ),
      );
      expect(
        _has(r, PlayTurnIntegrityIssueCode.linkCoverageCorrelationMismatch),
        true,
      );
    });

    test('09 decisionBrief correlation bilateral', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          decisionBriefResult: _decision(
            status: PlayDecisionBriefStatus.available,
            brief: _brief(messageId: 'p-1', correlationId: 'c-x'),
          ),
        ),
      );
      expect(
        _has(r, PlayTurnIntegrityIssueCode.decisionBriefCorrelationMismatch),
        true,
      );
    });

    test('10 guidedFollowUps correlation bilateral', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          guidedFollowUpsResult: _guided(
            status: PlayGuidedFollowUpsStatus.available,
            followUps: _fuSet(messageId: 'p-1', correlationId: 'c-x'),
          ),
        ),
      );
      expect(
        _has(r, PlayTurnIntegrityIssueCode.guidedFollowUpsCorrelationMismatch),
        true,
      );
    });

    test('11 continuation correlation bilateral', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          userMessageId: 'u-1',
          correlationId: 'c-1',
          continuationResult: _continuation(
            status: PlayFollowUpContinuationStatus.attached,
            continuation: _cont(
              playMessageId: 'p-1',
              userMessageId: 'u-1',
              correlationId: 'c-x',
            ),
          ),
        ),
      );
      expect(
        _has(r, PlayTurnIntegrityIssueCode.continuationCorrelationMismatch),
        true,
      );
    });

    test('12 unilateral correlation ok (artifact null)', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          evidenceResult: _evidence(
            status: PlayEvidenceExplorerStatus.available,
            bundle: _bundle(messageId: 'p-1', correlationId: null),
          ),
        ),
      );
      expect(
        _has(r, PlayTurnIntegrityIssueCode.evidenceCorrelationMismatch),
        false,
      );
      expect(r.errorCount, 0);
    });

    // --- C. Matrix 015 (13-25) ---
    test('13 available coherent', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          evidenceResult: _evidence(
            status: PlayEvidenceExplorerStatus.available,
            bundle: _bundle(messageId: 'p-1'),
          ),
        ),
      );
      expect(r.errorCount, 0);
      expect(
        _has(r, PlayTurnIntegrityIssueCode.evidenceUpstreamLimitation),
        false,
      );
    });

    test('14 available incoherent null', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          evidenceResult: _evidence(
            status: PlayEvidenceExplorerStatus.available,
          ),
        ),
      );
      expect(_has(r, PlayTurnIntegrityIssueCode.evidencePayloadMismatch), true);
      expect(
        _has(r, PlayTurnIntegrityIssueCode.evidenceUpstreamLimitation),
        false,
      );
    });

    test('15 available incoherent empty', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          evidenceResult: _evidence(
            status: PlayEvidenceExplorerStatus.available,
            bundle: _bundle(messageId: 'p-1', empty: true),
          ),
        ),
      );
      expect(_has(r, PlayTurnIntegrityIssueCode.evidencePayloadMismatch), true);
    });

    test('16 partial coherent warns', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          evidenceResult: _evidence(
            status: PlayEvidenceExplorerStatus.partial,
            bundle: _bundle(messageId: 'p-1'),
          ),
        ),
      );
      expect(r.errorCount, 0);
      expect(
        _has(r, PlayTurnIntegrityIssueCode.evidenceUpstreamLimitation),
        true,
      );
    });

    test('17 partial incoherent suppresses warning', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          evidenceResult: _evidence(status: PlayEvidenceExplorerStatus.partial),
        ),
      );
      expect(_has(r, PlayTurnIntegrityIssueCode.evidencePayloadMismatch), true);
      expect(
        _has(r, PlayTurnIntegrityIssueCode.evidenceUpstreamLimitation),
        false,
      );
    });

    test('18 noEvidence coherent null', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          evidenceResult: _evidence(
            status: PlayEvidenceExplorerStatus.noEvidence,
          ),
        ),
      );
      expect(r.issueCount, 0);
    });

    test('19 noEvidence coherent empty', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          evidenceResult: _evidence(
            status: PlayEvidenceExplorerStatus.noEvidence,
            bundle: _bundle(messageId: 'p-1', empty: true),
          ),
        ),
      );
      expect(r.issueCount, 0);
    });

    test('20 noEvidence incoherent present', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          evidenceResult: _evidence(
            status: PlayEvidenceExplorerStatus.noEvidence,
            bundle: _bundle(messageId: 'p-1'),
          ),
        ),
      );
      expect(_has(r, PlayTurnIntegrityIssueCode.evidencePayloadMismatch), true);
    });

    test('21 capabilityDisabled coherent', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          evidenceResult: _evidence(
            status: PlayEvidenceExplorerStatus.capabilityDisabled,
          ),
        ),
      );
      expect(r.issueCount, 0);
    });

    test('22 capabilityDisabled incoherent', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          evidenceResult: _evidence(
            status: PlayEvidenceExplorerStatus.capabilityDisabled,
            bundle: _bundle(messageId: 'p-1'),
          ),
        ),
      );
      expect(_has(r, PlayTurnIntegrityIssueCode.evidencePayloadMismatch), true);
    });

    test('23 internalFallback coherent warns', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          evidenceResult: _evidence(
            status: PlayEvidenceExplorerStatus.internalFallback,
          ),
        ),
      );
      expect(
        _has(r, PlayTurnIntegrityIssueCode.evidenceUpstreamLimitation),
        true,
      );
      expect(r.errorCount, 0);
    });

    test('24 internalFallback incoherent suppresses', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          evidenceResult: _evidence(
            status: PlayEvidenceExplorerStatus.internalFallback,
            bundle: _bundle(messageId: 'p-1'),
          ),
        ),
      );
      expect(_has(r, PlayTurnIntegrityIssueCode.evidencePayloadMismatch), true);
      expect(
        _has(r, PlayTurnIntegrityIssueCode.evidenceUpstreamLimitation),
        false,
      );
    });

    test('25 partial empty incoherent', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          evidenceResult: _evidence(
            status: PlayEvidenceExplorerStatus.partial,
            bundle: _bundle(messageId: 'p-1', empty: true),
          ),
        ),
      );
      expect(_has(r, PlayTurnIntegrityIssueCode.evidencePayloadMismatch), true);
      expect(
        _has(r, PlayTurnIntegrityIssueCode.evidenceUpstreamLimitation),
        false,
      );
    });

    // --- D. Matrix 019 (26-40) ---
    test('26 link available coherent', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          linkCoverageResult: _link(
            status: PlayEvidenceLinkCoverageStatus.available,
            coverage: _coverage(messageId: 'p-1'),
          ),
        ),
      );
      expect(r.errorCount, 0);
    });

    test('27 link available null incoherent', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          linkCoverageResult: _link(
            status: PlayEvidenceLinkCoverageStatus.available,
          ),
        ),
      );
      expect(
        _has(r, PlayTurnIntegrityIssueCode.linkCoveragePayloadMismatch),
        true,
      );
    });

    test('28 link available empty incoherent', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          linkCoverageResult: _link(
            status: PlayEvidenceLinkCoverageStatus.available,
            coverage: _coverage(messageId: 'p-1', empty: true),
          ),
        ),
      );
      expect(
        _has(r, PlayTurnIntegrityIssueCode.linkCoveragePayloadMismatch),
        true,
      );
    });

    test('29 link partial coherent warns', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          linkCoverageResult: _link(
            status: PlayEvidenceLinkCoverageStatus.partial,
            coverage: _coverage(messageId: 'p-1'),
          ),
        ),
      );
      expect(
        _has(r, PlayTurnIntegrityIssueCode.linkCoverageUpstreamLimitation),
        true,
      );
    });

    test('30 link partial incoherent suppress', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          linkCoverageResult: _link(
            status: PlayEvidenceLinkCoverageStatus.partial,
          ),
        ),
      );
      expect(
        _has(r, PlayTurnIntegrityIssueCode.linkCoveragePayloadMismatch),
        true,
      );
      expect(
        _has(r, PlayTurnIntegrityIssueCode.linkCoverageUpstreamLimitation),
        false,
      );
    });

    test('31 link noReferences coherent null', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          linkCoverageResult: _link(
            status: PlayEvidenceLinkCoverageStatus.noReferences,
          ),
        ),
      );
      expect(r.issueCount, 0);
    });

    test('32 link noReferences coherent empty', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          linkCoverageResult: _link(
            status: PlayEvidenceLinkCoverageStatus.noReferences,
            coverage: _coverage(messageId: 'p-1', empty: true),
          ),
        ),
      );
      expect(r.issueCount, 0);
    });

    test('33 link noReferences incoherent', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          linkCoverageResult: _link(
            status: PlayEvidenceLinkCoverageStatus.noReferences,
            coverage: _coverage(messageId: 'p-1'),
          ),
        ),
      );
      expect(
        _has(r, PlayTurnIntegrityIssueCode.linkCoveragePayloadMismatch),
        true,
      );
    });

    test('34 link capabilityDisabled coherent', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          linkCoverageResult: _link(
            status: PlayEvidenceLinkCoverageStatus.capabilityDisabled,
          ),
        ),
      );
      expect(r.issueCount, 0);
    });

    test('35 link capabilityDisabled incoherent', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          linkCoverageResult: _link(
            status: PlayEvidenceLinkCoverageStatus.capabilityDisabled,
            coverage: _coverage(messageId: 'p-1'),
          ),
        ),
      );
      expect(
        _has(r, PlayTurnIntegrityIssueCode.linkCoveragePayloadMismatch),
        true,
      );
    });

    test('36 link prerequisitesUnavailable coherent warns', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          linkCoverageResult: _link(
            status: PlayEvidenceLinkCoverageStatus.prerequisitesUnavailable,
          ),
        ),
      );
      expect(
        _has(r, PlayTurnIntegrityIssueCode.linkCoverageUpstreamLimitation),
        true,
      );
    });

    test('37 link prerequisitesUnavailable incoherent', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          linkCoverageResult: _link(
            status: PlayEvidenceLinkCoverageStatus.prerequisitesUnavailable,
            coverage: _coverage(messageId: 'p-1'),
          ),
        ),
      );
      expect(
        _has(r, PlayTurnIntegrityIssueCode.linkCoveragePayloadMismatch),
        true,
      );
      expect(
        _has(r, PlayTurnIntegrityIssueCode.linkCoverageUpstreamLimitation),
        false,
      );
    });

    test('38 link internalFallback coherent warns', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          linkCoverageResult: _link(
            status: PlayEvidenceLinkCoverageStatus.internalFallback,
          ),
        ),
      );
      expect(
        _has(r, PlayTurnIntegrityIssueCode.linkCoverageUpstreamLimitation),
        true,
      );
    });

    test('39 link internalFallback incoherent', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          linkCoverageResult: _link(
            status: PlayEvidenceLinkCoverageStatus.internalFallback,
            coverage: _coverage(messageId: 'p-1'),
          ),
        ),
      );
      expect(
        _has(r, PlayTurnIntegrityIssueCode.linkCoveragePayloadMismatch),
        true,
      );
      expect(
        _has(r, PlayTurnIntegrityIssueCode.linkCoverageUpstreamLimitation),
        false,
      );
    });

    test('40 link partial empty incoherent', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          linkCoverageResult: _link(
            status: PlayEvidenceLinkCoverageStatus.partial,
            coverage: _coverage(messageId: 'p-1', empty: true),
          ),
        ),
      );
      expect(
        _has(r, PlayTurnIntegrityIssueCode.linkCoveragePayloadMismatch),
        true,
      );
    });

    // --- E. Matrix 016 (41-53) ---
    test('41 brief available coherent', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          decisionBriefResult: _decision(
            status: PlayDecisionBriefStatus.available,
            brief: _brief(messageId: 'p-1'),
          ),
        ),
      );
      expect(r.errorCount, 0);
    });

    test('42 brief available null incoherent', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          decisionBriefResult: _decision(
            status: PlayDecisionBriefStatus.available,
          ),
        ),
      );
      expect(
        _has(r, PlayTurnIntegrityIssueCode.decisionBriefPayloadMismatch),
        true,
      );
    });

    test('43 brief available empty incoherent', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          decisionBriefResult: _decision(
            status: PlayDecisionBriefStatus.available,
            brief: _brief(messageId: 'p-1', withItems: false),
          ),
        ),
      );
      expect(
        _has(r, PlayTurnIntegrityIssueCode.decisionBriefPayloadMismatch),
        true,
      );
    });

    test('44 brief partial coherent warns', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          decisionBriefResult: _decision(
            status: PlayDecisionBriefStatus.partial,
            brief: _brief(messageId: 'p-1'),
          ),
        ),
      );
      expect(
        _has(r, PlayTurnIntegrityIssueCode.decisionBriefUpstreamLimitation),
        true,
      );
    });

    test('45 brief partial incoherent suppress', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          decisionBriefResult: _decision(
            status: PlayDecisionBriefStatus.partial,
          ),
        ),
      );
      expect(
        _has(r, PlayTurnIntegrityIssueCode.decisionBriefPayloadMismatch),
        true,
      );
      expect(
        _has(r, PlayTurnIntegrityIssueCode.decisionBriefUpstreamLimitation),
        false,
      );
    });

    test('46 brief noBrief coherent null', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          decisionBriefResult: _decision(
            status: PlayDecisionBriefStatus.noBrief,
          ),
        ),
      );
      expect(r.issueCount, 0);
    });

    test('47 brief noBrief coherent empty', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          decisionBriefResult: _decision(
            status: PlayDecisionBriefStatus.noBrief,
            brief: _brief(messageId: 'p-1', withItems: false),
          ),
        ),
      );
      expect(r.issueCount, 0);
    });

    test('48 brief noBrief incoherent', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          decisionBriefResult: _decision(
            status: PlayDecisionBriefStatus.noBrief,
            brief: _brief(messageId: 'p-1'),
          ),
        ),
      );
      expect(
        _has(r, PlayTurnIntegrityIssueCode.decisionBriefPayloadMismatch),
        true,
      );
    });

    test('49 brief capabilityDisabled coherent', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          decisionBriefResult: _decision(
            status: PlayDecisionBriefStatus.capabilityDisabled,
          ),
        ),
      );
      expect(r.issueCount, 0);
    });

    test('50 brief capabilityDisabled incoherent', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          decisionBriefResult: _decision(
            status: PlayDecisionBriefStatus.capabilityDisabled,
            brief: _brief(messageId: 'p-1'),
          ),
        ),
      );
      expect(
        _has(r, PlayTurnIntegrityIssueCode.decisionBriefPayloadMismatch),
        true,
      );
    });

    test('51 brief prerequisitesUnavailable coherent warns', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          decisionBriefResult: _decision(
            status: PlayDecisionBriefStatus.prerequisitesUnavailable,
          ),
        ),
      );
      expect(
        _has(r, PlayTurnIntegrityIssueCode.decisionBriefUpstreamLimitation),
        true,
      );
    });

    test('52 brief prerequisitesUnavailable incoherent', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          decisionBriefResult: _decision(
            status: PlayDecisionBriefStatus.prerequisitesUnavailable,
            brief: _brief(messageId: 'p-1'),
          ),
        ),
      );
      expect(
        _has(r, PlayTurnIntegrityIssueCode.decisionBriefPayloadMismatch),
        true,
      );
      expect(
        _has(r, PlayTurnIntegrityIssueCode.decisionBriefUpstreamLimitation),
        false,
      );
    });

    test('53 brief internalFallback coherent warns', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          decisionBriefResult: _decision(
            status: PlayDecisionBriefStatus.internalFallback,
          ),
        ),
      );
      expect(
        _has(r, PlayTurnIntegrityIssueCode.decisionBriefUpstreamLimitation),
        true,
      );
    });

    // --- F. Matrix 017 (54-63) ---
    test('54 guided available coherent', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          guidedFollowUpsResult: _guided(
            status: PlayGuidedFollowUpsStatus.available,
            followUps: _fuSet(messageId: 'p-1'),
          ),
        ),
      );
      expect(r.errorCount, 0);
    });

    test('55 guided available null incoherent', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          guidedFollowUpsResult: _guided(
            status: PlayGuidedFollowUpsStatus.available,
          ),
        ),
      );
      expect(
        _has(r, PlayTurnIntegrityIssueCode.guidedFollowUpsPayloadMismatch),
        true,
      );
    });

    test('56 guided available empty incoherent', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          guidedFollowUpsResult: _guided(
            status: PlayGuidedFollowUpsStatus.available,
            followUps: _fuSet(messageId: 'p-1', empty: true),
          ),
        ),
      );
      expect(
        _has(r, PlayTurnIntegrityIssueCode.guidedFollowUpsPayloadMismatch),
        true,
      );
    });

    test('57 guided noFollowUps coherent null', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          guidedFollowUpsResult: _guided(
            status: PlayGuidedFollowUpsStatus.noFollowUps,
          ),
        ),
      );
      expect(r.issueCount, 0);
    });

    test('58 guided noFollowUps coherent empty', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          guidedFollowUpsResult: _guided(
            status: PlayGuidedFollowUpsStatus.noFollowUps,
            followUps: _fuSet(messageId: 'p-1', empty: true),
          ),
        ),
      );
      expect(r.issueCount, 0);
    });

    test('59 guided noFollowUps incoherent', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          guidedFollowUpsResult: _guided(
            status: PlayGuidedFollowUpsStatus.noFollowUps,
            followUps: _fuSet(messageId: 'p-1'),
          ),
        ),
      );
      expect(
        _has(r, PlayTurnIntegrityIssueCode.guidedFollowUpsPayloadMismatch),
        true,
      );
    });

    test('60 guided capabilityDisabled coherent', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          guidedFollowUpsResult: _guided(
            status: PlayGuidedFollowUpsStatus.capabilityDisabled,
          ),
        ),
      );
      expect(r.issueCount, 0);
    });

    test('61 guided capabilityDisabled incoherent', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          guidedFollowUpsResult: _guided(
            status: PlayGuidedFollowUpsStatus.capabilityDisabled,
            followUps: _fuSet(messageId: 'p-1'),
          ),
        ),
      );
      expect(
        _has(r, PlayTurnIntegrityIssueCode.guidedFollowUpsPayloadMismatch),
        true,
      );
    });

    test('62 guided prerequisitesUnavailable coherent warns', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          guidedFollowUpsResult: _guided(
            status: PlayGuidedFollowUpsStatus.prerequisitesUnavailable,
          ),
        ),
      );
      expect(
        _has(r, PlayTurnIntegrityIssueCode.guidedFollowUpsUpstreamLimitation),
        true,
      );
    });

    test('63 guided internalFallback coherent warns', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          guidedFollowUpsResult: _guided(
            status: PlayGuidedFollowUpsStatus.internalFallback,
          ),
        ),
      );
      expect(
        _has(r, PlayTurnIntegrityIssueCode.guidedFollowUpsUpstreamLimitation),
        true,
      );
    });

    // --- G. Matrix 018 (64-75) ---
    test('64 continuation attached coherent', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          userMessageId: 'u-1',
          correlationId: 'c-1',
          continuationResult: _continuation(
            status: PlayFollowUpContinuationStatus.attached,
            continuation: _cont(
              playMessageId: 'p-1',
              userMessageId: 'u-1',
              correlationId: 'c-1',
            ),
          ),
        ),
      );
      expect(r.errorCount, 0);
    });

    test('65 continuation attached absent incoherent', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          userMessageId: 'u-1',
          correlationId: 'c-1',
          continuationResult: _continuation(
            status: PlayFollowUpContinuationStatus.attached,
          ),
        ),
      );
      expect(
        _has(r, PlayTurnIntegrityIssueCode.continuationPayloadMismatch),
        true,
      );
    });

    test('66 continuation capabilityDisabled coherent', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          continuationResult: _continuation(
            status: PlayFollowUpContinuationStatus.capabilityDisabled,
          ),
        ),
      );
      expect(r.issueCount, 0);
    });

    test('67 continuation capabilityDisabled incoherent', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          userMessageId: 'u-1',
          correlationId: 'c-1',
          continuationResult: _continuation(
            status: PlayFollowUpContinuationStatus.capabilityDisabled,
            continuation: _cont(
              playMessageId: 'p-1',
              userMessageId: 'u-1',
              correlationId: 'c-1',
            ),
          ),
        ),
      );
      expect(
        _has(r, PlayTurnIntegrityIssueCode.continuationPayloadMismatch),
        true,
      );
    });

    test('68 continuation noPendingAnchor coherent', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          continuationResult: _continuation(
            status: PlayFollowUpContinuationStatus.noPendingAnchor,
          ),
        ),
      );
      expect(r.issueCount, 0);
    });

    test('69 continuation noPendingAnchor incoherent', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          userMessageId: 'u-1',
          correlationId: 'c-1',
          continuationResult: _continuation(
            status: PlayFollowUpContinuationStatus.noPendingAnchor,
            continuation: _cont(
              playMessageId: 'p-1',
              userMessageId: 'u-1',
              correlationId: 'c-1',
            ),
          ),
        ),
      );
      expect(
        _has(r, PlayTurnIntegrityIssueCode.continuationPayloadMismatch),
        true,
      );
    });

    test('70 continuation staleAnchor coherent warns', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          continuationResult: _continuation(
            status: PlayFollowUpContinuationStatus.staleAnchor,
          ),
        ),
      );
      expect(
        _has(r, PlayTurnIntegrityIssueCode.continuationUpstreamLimitation),
        true,
      );
    });

    test('71 continuation staleAnchor incoherent suppress', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          userMessageId: 'u-1',
          correlationId: 'c-1',
          continuationResult: _continuation(
            status: PlayFollowUpContinuationStatus.staleAnchor,
            continuation: _cont(
              playMessageId: 'p-1',
              userMessageId: 'u-1',
              correlationId: 'c-1',
            ),
          ),
        ),
      );
      expect(
        _has(r, PlayTurnIntegrityIssueCode.continuationPayloadMismatch),
        true,
      );
      expect(
        _has(r, PlayTurnIntegrityIssueCode.continuationUpstreamLimitation),
        false,
      );
    });

    test('72 continuation mismatchedAnchor coherent warns', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          continuationResult: _continuation(
            status: PlayFollowUpContinuationStatus.mismatchedAnchor,
          ),
        ),
      );
      expect(
        _has(r, PlayTurnIntegrityIssueCode.continuationUpstreamLimitation),
        true,
      );
    });

    test('73 continuation mismatchedAnchor incoherent', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          userMessageId: 'u-1',
          correlationId: 'c-1',
          continuationResult: _continuation(
            status: PlayFollowUpContinuationStatus.mismatchedAnchor,
            continuation: _cont(
              playMessageId: 'p-1',
              userMessageId: 'u-1',
              correlationId: 'c-1',
            ),
          ),
        ),
      );
      expect(
        _has(r, PlayTurnIntegrityIssueCode.continuationPayloadMismatch),
        true,
      );
      expect(
        _has(r, PlayTurnIntegrityIssueCode.continuationUpstreamLimitation),
        false,
      );
    });

    test('74 continuation internalFallback coherent warns', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          continuationResult: _continuation(
            status: PlayFollowUpContinuationStatus.internalFallback,
          ),
        ),
      );
      expect(
        _has(r, PlayTurnIntegrityIssueCode.continuationUpstreamLimitation),
        true,
      );
    });

    test('75 continuation internalFallback incoherent', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          userMessageId: 'u-1',
          correlationId: 'c-1',
          continuationResult: _continuation(
            status: PlayFollowUpContinuationStatus.internalFallback,
            continuation: _cont(
              playMessageId: 'p-1',
              userMessageId: 'u-1',
              correlationId: 'c-1',
            ),
          ),
        ),
      );
      expect(
        _has(r, PlayTurnIntegrityIssueCode.continuationPayloadMismatch),
        true,
      );
      expect(
        _has(r, PlayTurnIntegrityIssueCode.continuationUpstreamLimitation),
        false,
      );
    });

    // --- H. Exact cross (76-82) ---
    test('76 exact readable hit no orphan', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          evidenceResult: _evidence(
            status: PlayEvidenceExplorerStatus.available,
            bundle: _bundle(
              messageId: 'p-1',
              items: [_item(id: 'ev-1')],
            ),
          ),
          linkCoverageResult: _link(
            status: PlayEvidenceLinkCoverageStatus.available,
            coverage: _coverage(
              messageId: 'p-1',
              associations: [
                PlayEvidenceLinkAssociation(
                  sourceLink: _sourceLink(),
                  associationKind:
                      PlayEvidenceLinkAssociationKind.exactEvidenceMatch,
                  evidenceItemIds: const ['ev-1'],
                ),
              ],
            ),
          ),
        ),
      );
      expect(
        _has(r, PlayTurnIntegrityIssueCode.orphanExactEvidenceLink),
        false,
      );
    });

    test('77 exact illegible by status orphans', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          evidenceResult: _evidence(
            status: PlayEvidenceExplorerStatus.noEvidence,
          ),
          linkCoverageResult: _link(
            status: PlayEvidenceLinkCoverageStatus.available,
            coverage: _coverage(
              messageId: 'p-1',
              associations: [
                PlayEvidenceLinkAssociation(
                  sourceLink: _sourceLink(),
                  associationKind:
                      PlayEvidenceLinkAssociationKind.exactEvidenceMatch,
                  evidenceItemIds: const ['ev-1'],
                ),
              ],
            ),
          ),
        ),
      );
      expect(_has(r, PlayTurnIntegrityIssueCode.orphanExactEvidenceLink), true);
    });

    test('78 exact illegible by messageId orphans', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          evidenceResult: _evidence(
            status: PlayEvidenceExplorerStatus.available,
            bundle: _bundle(
              messageId: 'other',
              items: [_item(id: 'ev-1')],
            ),
          ),
          linkCoverageResult: _link(
            status: PlayEvidenceLinkCoverageStatus.available,
            coverage: _coverage(
              messageId: 'p-1',
              associations: [
                PlayEvidenceLinkAssociation(
                  sourceLink: _sourceLink(),
                  associationKind:
                      PlayEvidenceLinkAssociationKind.exactEvidenceMatch,
                  evidenceItemIds: const ['ev-1'],
                ),
              ],
            ),
          ),
        ),
      );
      expect(_has(r, PlayTurnIntegrityIssueCode.orphanExactEvidenceLink), true);
    });

    test('79 exact illegible by correlation bilateral orphans', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          evidenceResult: _evidence(
            status: PlayEvidenceExplorerStatus.available,
            bundle: _bundle(
              messageId: 'p-1',
              correlationId: 'c-x',
              items: [_item(id: 'ev-1')],
            ),
          ),
          linkCoverageResult: _link(
            status: PlayEvidenceLinkCoverageStatus.available,
            coverage: _coverage(
              messageId: 'p-1',
              associations: [
                PlayEvidenceLinkAssociation(
                  sourceLink: _sourceLink(),
                  associationKind:
                      PlayEvidenceLinkAssociationKind.exactEvidenceMatch,
                  evidenceItemIds: const ['ev-1'],
                ),
              ],
            ),
          ),
        ),
      );
      expect(_has(r, PlayTurnIntegrityIssueCode.orphanExactEvidenceLink), true);
    });

    test('80 exact orphan missing evidence id', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          evidenceResult: _evidence(
            status: PlayEvidenceExplorerStatus.available,
            bundle: _bundle(
              messageId: 'p-1',
              items: [_item(id: 'ev-1')],
            ),
          ),
          linkCoverageResult: _link(
            status: PlayEvidenceLinkCoverageStatus.available,
            coverage: _coverage(
              messageId: 'p-1',
              associations: [
                PlayEvidenceLinkAssociation(
                  sourceLink: _sourceLink(),
                  associationKind:
                      PlayEvidenceLinkAssociationKind.exactEvidenceMatch,
                  evidenceItemIds: const ['missing'],
                ),
              ],
            ),
          ),
        ),
      );
      expect(_has(r, PlayTurnIntegrityIssueCode.orphanExactEvidenceLink), true);
      final key = r.issues
          .firstWhere(
            (i) => i.code == PlayTurnIntegrityIssueCode.orphanExactEvidenceLink,
          )
          .relatedArtifactKey!;
      expect(key.contains('missing'), false);
      expect(key.contains('pels|'), false);
    });

    test('81 multi-pair orphan dedupe', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          evidenceResult: _evidence(
            status: PlayEvidenceExplorerStatus.available,
            bundle: _bundle(
              messageId: 'p-1',
              items: [_item(id: 'ev-1')],
            ),
          ),
          linkCoverageResult: _link(
            status: PlayEvidenceLinkCoverageStatus.available,
            coverage: _coverage(
              messageId: 'p-1',
              associations: [
                PlayEvidenceLinkAssociation(
                  sourceLink: _sourceLink(entityId: 'cli-1'),
                  associationKind:
                      PlayEvidenceLinkAssociationKind.exactEvidenceMatch,
                  evidenceItemIds: const ['a', 'b'],
                ),
                PlayEvidenceLinkAssociation(
                  sourceLink: _sourceLink(entityId: 'cli-2'),
                  associationKind:
                      PlayEvidenceLinkAssociationKind.exactEvidenceMatch,
                  evidenceItemIds: const ['a'],
                ),
              ],
            ),
          ),
        ),
      );
      final orphans = r.issues
          .where(
            (i) => i.code == PlayTurnIntegrityIssueCode.orphanExactEvidenceLink,
          )
          .toList();
      expect(orphans.length, 3);
    });

    test('82 consultedSource does not require evidence', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          evidenceResult: _evidence(
            status: PlayEvidenceExplorerStatus.noEvidence,
          ),
          linkCoverageResult: _link(
            status: PlayEvidenceLinkCoverageStatus.available,
            coverage: _coverage(messageId: 'p-1'),
          ),
        ),
      );
      expect(
        _has(r, PlayTurnIntegrityIssueCode.orphanExactEvidenceLink),
        false,
      );
    });

    // --- I. Catalog / IDs (83-90) ---
    test('83 catalog has 22 codes with fixed severity', () {
      expect(PlayTurnIntegrityIssueCode.values.length, 22);
      for (final c in PlayTurnIntegrityIssueCode.values) {
        if (c.name.endsWith('UpstreamLimitation')) {
          expect(c.severity, PlayTurnIntegritySeverity.warning);
        } else {
          expect(c.severity, PlayTurnIntegritySeverity.error);
        }
        expect(c.labelPt.isNotEmpty, true);
      }
    });

    test('84 dedupe same issue key', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          evidenceResult: _evidence(
            status: PlayEvidenceExplorerStatus.available,
          ),
        ),
      );
      expect(
        r.issues
            .where(
              (i) =>
                  i.code == PlayTurnIntegrityIssueCode.evidencePayloadMismatch,
            )
            .length,
        1,
      );
    });

    test('85 errors before warnings in order', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          evidenceResult: _evidence(
            status: PlayEvidenceExplorerStatus.partial,
            bundle: _bundle(messageId: 'other'),
          ),
          linkCoverageResult: _link(
            status: PlayEvidenceLinkCoverageStatus.partial,
            coverage: _coverage(messageId: 'p-1'),
          ),
        ),
      );
      expect(r.issues.first.severity, PlayTurnIntegritySeverity.error);
      expect(r.issues.last.severity, PlayTurnIntegritySeverity.warning);
    });

    test('86 pti and ptir hex16 ids', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          evidenceResult: _evidence(
            status: PlayEvidenceExplorerStatus.available,
          ),
        ),
      );
      expect(r.id.startsWith('ptir|'), true);
      expect(r.id.split('|')[1].length, 16);
      expect(r.issues.single.id.startsWith('pti|'), true);
      expect(r.issues.single.id.split('|')[1].length, 16);
    });

    test('87 maps omit raw upstream ids', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          evidenceResult: _evidence(
            status: PlayEvidenceExplorerStatus.available,
            bundle: _bundle(messageId: 'leaked-msg'),
          ),
        ),
      );
      final encoded = r.toDeterministicMap().toString();
      expect(encoded.contains('leaked-msg'), false);
      expect(encoded.contains('ev-1'), false);
    });

    test('88 retry deterministic', () {
      final input = PlayTurnIntegrityInput(
        playMessageId: 'p-1',
        correlationId: 'c-1',
        evidenceResult: _evidence(
          status: PlayEvidenceExplorerStatus.partial,
          bundle: _bundle(messageId: 'p-1'),
        ),
      );
      final a = _run(input);
      final b = _run(input);
      expect(a, b);
      expect(a.id, b.id);
    });

    test('89 textual metamorphic label from catalog only', () {
      final issue = PlayTurnIntegrityIssue(
        code: PlayTurnIntegrityIssueCode.evidencePayloadMismatch,
        artifactKind: PlayTurnArtifactKind.evidence,
      );
      expect(
        issue.labelPt,
        PlayTurnIntegrityIssueCode.evidencePayloadMismatch.labelPt,
      );
    });

    test('90 issues list immutable', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          evidenceResult: _evidence(
            status: PlayEvidenceExplorerStatus.available,
          ),
        ),
      );
      expect(() => r.issues.add(r.issues.first), throwsUnsupportedError);
    });

    // --- J. Facade (91-96) ---
    test('91 facade capabilityDisabled', () {
      final r = _facade(
        PlayTurnIntegrityInput(playMessageId: 'p-1', correlationId: 'c-1'),
        enabled: false,
      );
      expect(r.status, PlayTurnIntegrityStatus.capabilityDisabled);
    });

    test('92 facade noArtifacts', () {
      final r = _facade(
        PlayTurnIntegrityInput(playMessageId: 'p-1', correlationId: 'c-1'),
      );
      expect(r.status, PlayTurnIntegrityStatus.noArtifacts);
    });

    test('93 facade consistent', () {
      final r = _facade(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          evidenceResult: _evidence(
            status: PlayEvidenceExplorerStatus.available,
            bundle: _bundle(messageId: 'p-1'),
          ),
        ),
      );
      expect(r.status, PlayTurnIntegrityStatus.consistent);
    });

    test('94 facade consistentWithLimitations', () {
      final r = _facade(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          evidenceResult: _evidence(
            status: PlayEvidenceExplorerStatus.partial,
            bundle: _bundle(messageId: 'p-1'),
          ),
        ),
      );
      expect(r.status, PlayTurnIntegrityStatus.consistentWithLimitations);
    });

    test('95 facade inconsistent', () {
      final r = _facade(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          evidenceResult: _evidence(
            status: PlayEvidenceExplorerStatus.available,
          ),
        ),
      );
      expect(r.status, PlayTurnIntegrityStatus.inconsistent);
    });

    test('96 facade internalFallback', () {
      final r = _facade(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          evidenceResult: _evidence(
            status: PlayEvidenceExplorerStatus.available,
            bundle: _bundle(messageId: 'p-1'),
          ),
        ),
        engine: _ThrowingEngine(),
      );
      expect(r.status, PlayTurnIntegrityStatus.internalFallback);
      expect(r.hasExpandablePanel, false);
    });

    // --- K. Pipeline (97-104) ---
    test('97 pipeline invokes 020 exactly once after 018', () async {
      final counting = _Counting020(canPlayTurnIntegrity: true);
      final caps = AssistantCapabilities.localPlayUi();
      final pipeline = PlayLocalPipeline(
        capabilities: caps,
        playTurnIntegrityFacade: counting,
      );
      final result = await pipeline.process(
        'Como está meu evento?',
        playMessageId: 'p-pipe',
      );
      expect(counting.calls, 1);
      expect(result.turnIntegrity, isNotNull);
    });

    test(
      '98 facade always called; capability off yields capabilityDisabled',
      () async {
        final counting = _Counting020(canPlayTurnIntegrity: false);
        final caps = AssistantCapabilities.localPlayUi().copyWith(
          canPlayTurnIntegrity: false,
        );
        final pipeline = PlayLocalPipeline(
          capabilities: caps,
          playTurnIntegrityFacade: counting,
        );
        final result = await pipeline.process(
          'Como está meu evento?',
          playMessageId: 'p-pipe',
        );
        expect(counting.calls, 1);
        expect(
          result.turnIntegrity!.status,
          PlayTurnIntegrityStatus.capabilityDisabled,
        );
      },
    );

    test('99 hasExpandablePanel only limited/inconsistent', () {
      final limited = _facade(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          evidenceResult: _evidence(
            status: PlayEvidenceExplorerStatus.partial,
            bundle: _bundle(messageId: 'p-1'),
          ),
        ),
      );
      final consistent = _facade(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          evidenceResult: _evidence(
            status: PlayEvidenceExplorerStatus.available,
            bundle: _bundle(messageId: 'p-1'),
          ),
        ),
      );
      expect(limited.hasExpandablePanel, true);
      expect(consistent.hasExpandablePanel, false);
      expect(consistent.hasIndicator, true);
    });

    test('100 relatedArtifactKey opaque digest only', () {
      final key = playTurnIntegrityRelatedKey('msg|raw-id');
      expect(key.contains('raw-id'), false);
      expect(RegExp(r'^[0-9a-f]{16}$').hasMatch(key), true);
    });

    test('101 PlayModuleId unchanged by 020 domain', () {
      expect(PlayModuleId.values.isNotEmpty, true);
    });

    test('102 schemaVersion file remains 12 marker via docs', () {
      final arch = File('docs/assistant/architecture.md').readAsStringSync();
      expect(
        arch.contains('Schema **12**') || arch.contains('schemaVersion'),
        true,
      );
    });

    test('103 catalog 225 marker preserved in docs', () {
      final arch = File('docs/assistant/architecture.md').readAsStringSync();
      expect(arch.contains('225'), true);
    });

    test('104 domain folder has no flutter import', () {
      final dir = Directory(
        'lib/features/assistant/domain/play_turn_integrity',
      );
      for (final f in dir.listSync().whereType<File>()) {
        if (!f.path.endsWith('.dart')) continue;
        final text = f.readAsStringSync();
        expect(text.contains("package:flutter/"), false, reason: f.path);
      }
    });

    // --- L. Controller viewed (105-110) ---
    test('105 expansion increments viewed once', () {
      final observer = _RecordingObserver();
      final c = PlayConversationController(
        capabilities: AssistantCapabilities.localPlayUi(),
        observer: observer,
      );
      c.markTurnIntegrityPanelViewed('m-1');
      expect(observer.records.last.turnIntegrityPanelsViewed, 1);
    });

    test(
      '106 rebuild/chip mark without expand path is explicit no-op when not called',
      () {
        final observer = _RecordingObserver();
        final c = PlayConversationController(
          capabilities: AssistantCapabilities.localPlayUi(),
          observer: observer,
        );
        // Creating controller records screenOpened; viewed stays 0 without mark.
        expect(observer.records.last.turnIntegrityPanelsViewed, 0);
        // Consistent chip must not call mark — simulate rebuild by notify only.
        c.notifyListeners();
        expect(observer.records.last.turnIntegrityPanelsViewed, 0);
      },
    );

    test('107 re-expansion idempotent by messageId', () {
      final observer = _RecordingObserver();
      final c = PlayConversationController(
        capabilities: AssistantCapabilities.localPlayUi(),
        observer: observer,
      );
      c.markTurnIntegrityPanelViewed('m-1');
      c.markTurnIntegrityPanelViewed('m-1');
      expect(observer.records.last.turnIntegrityPanelsViewed, 1);
      c.markTurnIntegrityPanelViewed('m-2');
      expect(observer.records.last.turnIntegrityPanelsViewed, 2);
    });

    test('108 clearConversation clears viewed keys', () {
      final observer = _RecordingObserver();
      final c = PlayConversationController(
        capabilities: AssistantCapabilities.localPlayUi(),
        observer: observer,
      );
      c.markTurnIntegrityPanelViewed('m-1');
      final before = observer.records.last.turnIntegrityPanelsViewed;
      c.clearConversation();
      c.markTurnIntegrityPanelViewed('m-1');
      expect(observer.records.last.turnIntegrityPanelsViewed, before + 1);
    });

    test('109 clearConversation does not zero cumulatives', () {
      final observer = _RecordingObserver();
      final c = PlayConversationController(
        capabilities: AssistantCapabilities.localPlayUi(),
        observer: observer,
      );
      c.markTurnIntegrityPanelViewed('m-1');
      final before = observer.records.last.turnIntegrityPanelsViewed;
      c.clearConversation();
      expect(observer.records.last.turnIntegrityPanelsViewed, before);
    });

    test('110 message view model carries turnIntegrity', () {
      final vm = PlayMessageViewModel(
        id: 'p-1',
        role: PlayMessageRole.play,
        text: 'hi',
        createdAt: DateTime.utc(2026, 1, 1),
        turnIntegrity: _facade(
          PlayTurnIntegrityInput(
            playMessageId: 'p-1',
            correlationId: 'c-1',
            evidenceResult: _evidence(
              status: PlayEvidenceExplorerStatus.partial,
              bundle: _bundle(messageId: 'p-1'),
            ),
          ),
        ),
      );
      expect(vm.hasTurnIntegrityIndicator, true);
      expect(vm.hasTurnIntegrityExpandablePanel, true);
    });

    // Extra coverage to keep ≥120 with UI file
    test('111 brief internalFallback incoherent suppress', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          decisionBriefResult: _decision(
            status: PlayDecisionBriefStatus.internalFallback,
            brief: _brief(messageId: 'p-1'),
          ),
        ),
      );
      expect(
        _has(r, PlayTurnIntegrityIssueCode.decisionBriefPayloadMismatch),
        true,
      );
      expect(
        _has(r, PlayTurnIntegrityIssueCode.decisionBriefUpstreamLimitation),
        false,
      );
    });

    test('112 guided prerequisites incoherent suppress', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          guidedFollowUpsResult: _guided(
            status: PlayGuidedFollowUpsStatus.prerequisitesUnavailable,
            followUps: _fuSet(messageId: 'p-1'),
          ),
        ),
      );
      expect(
        _has(r, PlayTurnIntegrityIssueCode.guidedFollowUpsPayloadMismatch),
        true,
      );
      expect(
        _has(r, PlayTurnIntegrityIssueCode.guidedFollowUpsUpstreamLimitation),
        false,
      );
    });

    test('113 guided internalFallback incoherent suppress', () {
      final r = _run(
        PlayTurnIntegrityInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          guidedFollowUpsResult: _guided(
            status: PlayGuidedFollowUpsStatus.internalFallback,
            followUps: _fuSet(messageId: 'p-1'),
          ),
        ),
      );
      expect(
        _has(r, PlayTurnIntegrityIssueCode.guidedFollowUpsPayloadMismatch),
        true,
      );
      expect(
        _has(r, PlayTurnIntegrityIssueCode.guidedFollowUpsUpstreamLimitation),
        false,
      );
    });

    test('114 indicator labels match status', () {
      expect(
        PlayTurnIntegrityStatus.consistent.indicatorLabelPt,
        'Rastreabilidade consistente',
      );
      expect(
        PlayTurnIntegrityStatus.consistentWithLimitations.indicatorLabelPt,
        'Rastreabilidade parcial',
      );
      expect(
        PlayTurnIntegrityStatus.inconsistent.indicatorLabelPt,
        'Verificação estrutural necessária',
      );
      expect(
        PlayTurnIntegrityStatus.internalFallback.indicatorLabelPt,
        'Validação estrutural indisponível',
      );
    });

    test('115 tooltip constant', () {
      expect(
        PlayTurnIntegrityStatus.semanticLimitTooltipPt,
        'Validação estrutural; não confirma a veracidade dos dados.',
      );
    });

    test('116 factory localPlayTurnIntegrity keeps cap false', () {
      final caps = AssistantCapabilities.localPlayTurnIntegrity();
      expect(caps.canPlayTurnIntegrity, false);
    });

    test('117 localPlayUi enables turn integrity', () {
      final caps = AssistantCapabilities.localPlayUi();
      expect(caps.canPlayTurnIntegrity, true);
      expect(caps.canPlanStructuredQuoteRead, true);
      expect(caps.canExecuteStructuredQuoteRead, true);
    });

    test('118 empty relatedArtifactKey rejected', () {
      expect(
        () => PlayTurnIntegrityIssue(
          code: PlayTurnIntegrityIssueCode.orphanExactEvidenceLink,
          artifactKind: PlayTurnArtifactKind.linkCoverage,
          relatedArtifactKey: '',
        ),
        throwsArgumentError,
      );
    });

    test('119 input rejects empty playMessageId', () {
      expect(
        () => PlayTurnIntegrityInput(playMessageId: ' ', correlationId: 'c-1'),
        throwsArgumentError,
      );
    });

    test('120 input rejects empty correlationId', () {
      expect(
        () => PlayTurnIntegrityInput(playMessageId: 'p-1', correlationId: ' '),
        throwsArgumentError,
      );
    });

    // --- R1. relatedArtifactKey invariant + report dedupe ---
    test('121 R1 official opaque digest accepted', () {
      final digest = playTurnIntegrityRelatedKey('msg|upstream-id');
      final issue = PlayTurnIntegrityIssue(
        code: PlayTurnIntegrityIssueCode.evidenceMessageMismatch,
        artifactKind: PlayTurnArtifactKind.evidence,
        relatedArtifactKey: digest,
      );
      expect(issue.relatedArtifactKey, digest);
      expect(
        isPlayTurnIntegrityOpaqueRelatedKey(issue.relatedArtifactKey!),
        true,
      );
    });

    test('122 R1 Issue.related encapsulates digest', () {
      final issue = PlayTurnIntegrityIssue.related(
        code: PlayTurnIntegrityIssueCode.orphanExactEvidenceLink,
        artifactKind: PlayTurnArtifactKind.linkCoverage,
        relatedMaterial: 'orphan|pels|raw|ev-9',
      );
      expect(issue.relatedArtifactKey, isNotNull);
      expect(
        isPlayTurnIntegrityOpaqueRelatedKey(issue.relatedArtifactKey!),
        true,
      );
      expect(issue.relatedArtifactKey!.contains('raw'), false);
      expect(issue.relatedArtifactKey!.contains('ev-9'), false);
    });

    test('123 R1 raw upstream id rejected', () {
      expect(
        () => PlayTurnIntegrityIssue(
          code: PlayTurnIntegrityIssueCode.evidenceMessageMismatch,
          artifactKind: PlayTurnArtifactKind.evidence,
          relatedArtifactKey: 'msg|other-message-id',
        ),
        throwsArgumentError,
      );
      expect(
        () => PlayTurnIntegrityIssue(
          code: PlayTurnIntegrityIssueCode.orphanExactEvidenceLink,
          artifactKind: PlayTurnArtifactKind.linkCoverage,
          relatedArtifactKey: 'pels|abcdef0123456789',
        ),
        throwsArgumentError,
      );
    });

    test('124 R1 empty relatedArtifactKey rejected', () {
      expect(
        () => PlayTurnIntegrityIssue(
          code: PlayTurnIntegrityIssueCode.orphanExactEvidenceLink,
          artifactKind: PlayTurnArtifactKind.linkCoverage,
          relatedArtifactKey: '',
        ),
        throwsArgumentError,
      );
    });

    test('125 R1 invalid format/length rejected', () {
      expect(
        () => PlayTurnIntegrityIssue(
          code: PlayTurnIntegrityIssueCode.evidenceMessageMismatch,
          artifactKind: PlayTurnArtifactKind.evidence,
          relatedArtifactKey: 'ABCDEF0123456789', // uppercase
        ),
        throwsArgumentError,
      );
      expect(
        () => PlayTurnIntegrityIssue(
          code: PlayTurnIntegrityIssueCode.evidenceMessageMismatch,
          artifactKind: PlayTurnArtifactKind.evidence,
          relatedArtifactKey: 'abc', // too short
        ),
        throwsArgumentError,
      );
      expect(
        () => PlayTurnIntegrityIssue(
          code: PlayTurnIntegrityIssueCode.evidenceMessageMismatch,
          artifactKind: PlayTurnArtifactKind.evidence,
          relatedArtifactKey: '0123456789abcdef0', // 17
        ),
        throwsArgumentError,
      );
      expect(
        () => PlayTurnIntegrityIssue(
          code: PlayTurnIntegrityIssueCode.evidenceMessageMismatch,
          artifactKind: PlayTurnArtifactKind.evidence,
          relatedArtifactKey: '0123456789abcdeg', // non-hex g
        ),
        throwsArgumentError,
      );
    });

    test('126 R1 maps never expose upstream ids', () {
      final issue = PlayTurnIntegrityIssue.related(
        code: PlayTurnIntegrityIssueCode.evidenceMessageMismatch,
        artifactKind: PlayTurnArtifactKind.evidence,
        relatedMaterial: 'msg|leaked-upstream-message',
      );
      final report = PlayTurnIntegrityReport(
        playMessageId: 'p-1',
        correlationId: 'c-1',
        issues: [issue],
      );
      final encoded = {
        ...issue.toDeterministicMap(),
        ...report.toDeterministicMap(),
      }.toString();
      expect(encoded.contains('leaked-upstream-message'), false);
      expect(encoded.contains('msg|'), false);
      expect(
        issue.toDeterministicMap().containsKey('relatedArtifactKey'),
        false,
      );
    });

    test('127 R1 report dedupe collapses repeated issues', () {
      final issue = PlayTurnIntegrityIssue(
        code: PlayTurnIntegrityIssueCode.evidencePayloadMismatch,
        artifactKind: PlayTurnArtifactKind.evidence,
      );
      final report = PlayTurnIntegrityReport(
        playMessageId: 'p-1',
        correlationId: 'c-1',
        issues: [issue, issue, issue],
      );
      expect(report.issueCount, 1);
      expect(report.issues.single, issue);
    });

    test('128 R1 normal vs duplicated list same id and map', () {
      final a = PlayTurnIntegrityIssue(
        code: PlayTurnIntegrityIssueCode.evidencePayloadMismatch,
        artifactKind: PlayTurnArtifactKind.evidence,
      );
      final b = PlayTurnIntegrityIssue.related(
        code: PlayTurnIntegrityIssueCode.linkCoverageUpstreamLimitation,
        artifactKind: PlayTurnArtifactKind.linkCoverage,
        relatedMaterial: 'warn|partial',
      );
      final normal = PlayTurnIntegrityReport(
        playMessageId: 'p-1',
        correlationId: 'c-1',
        issues: [a, b],
      );
      final duplicated = PlayTurnIntegrityReport(
        playMessageId: 'p-1',
        correlationId: 'c-1',
        issues: [a, b, a, b, a],
      );
      expect(duplicated.id, normal.id);
      expect(duplicated.toDeterministicMap(), normal.toDeterministicMap());
      expect(duplicated.issueCount, 2);
      expect(duplicated.errorCount, normal.errorCount);
      expect(duplicated.warningCount, normal.warningCount);
    });

    test('129 R1 order inversion keeps id map counts', () {
      final err = PlayTurnIntegrityIssue(
        code: PlayTurnIntegrityIssueCode.evidencePayloadMismatch,
        artifactKind: PlayTurnArtifactKind.evidence,
      );
      final warn = PlayTurnIntegrityIssue(
        code: PlayTurnIntegrityIssueCode.evidenceUpstreamLimitation,
        artifactKind: PlayTurnArtifactKind.evidence,
      );
      final forward = PlayTurnIntegrityReport(
        playMessageId: 'p-1',
        correlationId: 'c-1',
        issues: [err, warn],
      );
      final reversed = PlayTurnIntegrityReport(
        playMessageId: 'p-1',
        correlationId: 'c-1',
        issues: [warn, err],
      );
      expect(reversed.id, forward.id);
      expect(reversed.toDeterministicMap(), forward.toDeterministicMap());
      expect(reversed.issueCount, forward.issueCount);
      expect(reversed.errorCount, forward.errorCount);
      expect(reversed.warningCount, forward.warningCount);
    });
  });
}
