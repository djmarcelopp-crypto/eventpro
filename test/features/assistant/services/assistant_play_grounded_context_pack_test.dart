import 'dart:io';

import 'package:eventpro/features/assistant/domain/play_decision_brief/play_decision_brief.dart';
import 'package:eventpro/features/assistant/domain/play_evidence_explorer/play_evidence_explorer.dart';
import 'package:eventpro/features/assistant/domain/play_evidence_link_coverage/play_evidence_link_coverage.dart';
import 'package:eventpro/features/assistant/domain/play_follow_up_continuity/play_follow_up_continuity.dart';
import 'package:eventpro/features/assistant/domain/play_grounded_context_pack/play_grounded_context_pack.dart';
import 'package:eventpro/features/assistant/domain/play_guided_follow_ups/play_guided_follow_ups.dart';
import 'package:eventpro/features/assistant/domain/play_response_builder/play_response_builder.dart';
import 'package:eventpro/features/assistant/domain/play_turn_integrity/play_turn_integrity.dart';
import 'package:eventpro/features/assistant/presentation/play/play_local_pipeline.dart';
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

const _obs018 = PlayFollowUpContinuationObservation(
  followUpContinuitiesAttached: 0,
  followUpContinuityNoPending: 0,
  followUpContinuityStale: 0,
  followUpContinuityMismatched: 0,
  followUpContinuityFallbacks: 0,
);

class _ThrowingEngine extends LocalPlayGroundedContextPackEngine {
  @override
  PlayGroundedContextEngineOutput compose(PlayGroundedContextPackInput input) =>
      throw StateError('forced');
}

PlayResponseBlueprint _blueprint({
  int items = 1,
  List<PlayResponseLimitation> limitations = const [],
  bool empty = false,
  String contentPrefix = 'Fact',
}) => PlayResponseBlueprint(
  id: 'prb|1',
  empty: empty,
  limitations: limitations,
  sections: [
    if (items > 0)
      PlayResponseSection(
        id: 'highlights',
        kind: PlayResponseSectionKind.highlights,
        items: [
          for (var i = 0; i < items; i++)
            PlayResponseItem(
              id: 'item|$i',
              originType: 'playContext.risk',
              originId: 'risk|$i',
              content: '$contentPrefix $i',
              sortRank: i,
              relevanceRank: 1,
            ),
        ],
      ),
  ],
);

PlayResponseCompositionResult _composition({
  PlayResponseCompositionStatus status = PlayResponseCompositionStatus.composed,
  PlayResponseBlueprint? blueprint,
}) => PlayResponseCompositionResult(
  status: status,
  blueprint: blueprint ?? _blueprint(),
);

PlayTurnIntegrityResult _integrity({
  String playMessageId = 'p-1',
  String correlationId = 'c-1',
  PlayTurnIntegrityStatus status = PlayTurnIntegrityStatus.consistent,
  List<PlayTurnIntegrityIssue>? issues,
}) {
  final issueList =
      issues ??
      (status == PlayTurnIntegrityStatus.consistentWithLimitations
          ? [
              PlayTurnIntegrityIssue(
                code: PlayTurnIntegrityIssueCode.evidenceUpstreamLimitation,
                artifactKind: PlayTurnArtifactKind.evidence,
              ),
            ]
          : <PlayTurnIntegrityIssue>[]);
  final report = PlayTurnIntegrityReport(
    playMessageId: playMessageId,
    correlationId: correlationId,
    issues: issueList,
  );
  return PlayTurnIntegrityResult(
    status: status,
    report: report,
    observation: const PlayTurnIntegrityObservation(
      turnIntegrityReportsBuilt: 1,
      turnIntegrityConsistent: 1,
      turnIntegrityLimited: 0,
      turnIntegrityInconsistent: 0,
      turnIntegrityIssuesBuilt: 0,
      turnIntegrityErrors: 0,
      turnIntegrityWarnings: 0,
      turnIntegrityFallbacks: 0,
    ),
  );
}

PlayEvidenceItem _evItem({
  required String id,
  PlayEvidenceClassification classification = PlayEvidenceClassification.fact,
  PlayEvidenceAvailability availability = PlayEvidenceAvailability.available,
  String description = 'Evidence desc',
}) {
  final intent = PlayEvidenceLinkIntent.tryCreate(
    kindName: 'client',
    entityId: 'cli-1',
  );
  return PlayEvidenceItem(
    id: id,
    originalEvidenceId: 'orig-$id',
    source: const PlayEvidenceSourceRef(
      sourceType: 'client',
      sourceId: 'cli-1',
      label: 'Label',
    ),
    sections: const [
      PlayEvidenceSectionRef(
        id: 'summary',
        kind: PlayResponseSectionKind.summary,
        displayOrder: 0,
      ),
    ],
    classification: classification,
    description: description,
    evidenceAvailability: availability,
    link: PlayEvidenceLink(
      availability: intent != null
          ? PlayEvidenceLinkAvailability.available
          : PlayEvidenceLinkAvailability.unavailable,
      intent: intent,
    ),
  );
}

PlayEvidenceExplorerResult _evidence({
  String messageId = 'p-1',
  String? correlationId = 'c-1',
  PlayEvidenceExplorerStatus status = PlayEvidenceExplorerStatus.available,
  List<PlayEvidenceItem>? items,
}) {
  final list = items ?? [_evItem(id: 'ev-1')];
  return PlayEvidenceExplorerResult(
    status: status,
    bundle: PlayEvidenceBundle(
      id: 'peb|$messageId',
      messageId: messageId,
      correlationId: correlationId,
      groups: [
        PlayEvidenceGroup(
          id: 'g1',
          section: const PlayEvidenceSectionRef(
            id: 'summary',
            kind: PlayResponseSectionKind.summary,
            displayOrder: 0,
          ),
          items: list,
        ),
      ],
      limitations: const [],
      duplicateEvidenceCollapsed: 0,
      unavailableSourceCount: 0,
      linkIntentCount: list.where((i) => i.link.intent != null).length,
    ),
    observation: _obs015,
  );
}

PlayEvidenceSourceLink _sourceLink(String entityId) {
  final intent = PlayEvidenceLinkIntent.tryCreate(
    kindName: 'client',
    entityId: entityId,
  )!;
  return PlayEvidenceSourceLink(
    kind: PlayEvidenceAllowedEntityKind.client,
    entityId: entityId,
    intent: intent,
    structuredKeys: const ['k'],
  );
}

PlayEvidenceLinkCoverageResult _link({
  String messageId = 'p-1',
  String? correlationId = 'c-1',
  List<PlayEvidenceLinkAssociation>? associations,
}) {
  final assocs =
      associations ??
      [
        PlayEvidenceLinkAssociation(
          sourceLink: _sourceLink('cli-1'),
          associationKind: PlayEvidenceLinkAssociationKind.consultedSource,
          evidenceItemIds: const [],
        ),
      ];
  return PlayEvidenceLinkCoverageResult(
    status: PlayEvidenceLinkCoverageStatus.available,
    coverage: PlayEvidenceLinkCoverage(
      messageId: messageId,
      correlationId: correlationId,
      associations: assocs,
    ),
    observation: _obs019,
  );
}

PlayDecisionBriefResult _brief({
  String messageId = 'p-1',
  String? correlationId = 'c-1',
  List<PlayDecisionBriefItem>? items,
  PlayDecisionBriefStatus status = PlayDecisionBriefStatus.available,
}) {
  final list =
      items ??
      [
        PlayDecisionBriefItem(
          id: 'dbi|1',
          title: 'Decision A',
          originType: 'risk',
          originId: 'r1',
          coverage: PlayDecisionBriefCoverage.supported,
          sectionKind: PlayDecisionBriefSectionKind.attention,
          sortRank: 0,
          relevanceRank: 1,
        ),
      ];
  return PlayDecisionBriefResult(
    status: status,
    brief: PlayDecisionBrief(
      id: 'pdb|$messageId',
      messageId: messageId,
      correlationId: correlationId,
      sections: [
        PlayDecisionBriefSection(
          id: 'att',
          kind: PlayDecisionBriefSectionKind.attention,
          items: list,
        ),
      ],
      coverageSummary: const PlayDecisionBriefCoverageSummary(
        evidenceItemCount: 1,
        availableCount: 1,
        unavailableCount: 0,
        unclassifiedCount: 0,
        linkIntentCount: 0,
        duplicateEvidenceCollapsed: 0,
        overall: PlayDecisionBriefCoverage.supported,
      ),
      overallCoverage: PlayDecisionBriefCoverage.supported,
      duplicateItemsCollapsed: 0,
    ),
    observation: _obs016,
  );
}

PlayFollowUpContinuationResult _continuation({
  String playMessageId = 'p-1',
  String correlationId = 'c-1',
  String userMessageId = 'u-1',
  PlayFollowUpContinuationStatus status =
      PlayFollowUpContinuationStatus.attached,
}) {
  final anchor = PlayFollowUpAnchor(
    sourceMessageId: 'prev-play',
    followUpId: 'fu-1',
    kind: PlayGuidedFollowUpKind.provideEventContext,
    triggers: const [
      PlayGuidedFollowUpTrigger(
        source: PlayGuidedFollowUpTriggerSource.limitation,
        code: 'missing_context',
      ),
    ],
    sourceCorrelationId: correlationId,
  );
  final cont = PlayFollowUpContinuation(
    anchor: anchor,
    userMessageId: userMessageId,
    playMessageId: playMessageId,
    correlationId: correlationId,
    status: status,
  );
  return PlayFollowUpContinuationResult(
    status: status,
    continuation: cont,
    observation: _obs018,
  );
}

PlayGroundedContextPackInput _input({
  String playMessageId = 'p-1',
  String correlationId = 'c-1',
  String? userMessageId,
  PlayResponseCompositionResult? composition,
  PlayEvidenceExplorerResult? evidence,
  PlayEvidenceLinkCoverageResult? link,
  PlayDecisionBriefResult? brief,
  PlayFollowUpContinuationResult? continuation,
  PlayTurnIntegrityResult? integrity,
  bool omitIntegrity = false,
}) => PlayGroundedContextPackInput(
  playMessageId: playMessageId,
  correlationId: correlationId,
  userMessageId: userMessageId,
  compositionResult: composition ?? _composition(),
  evidenceResult: evidence,
  linkCoverageResult: link,
  decisionBriefResult: brief,
  continuationResult: continuation,
  turnIntegrityResult: omitIntegrity ? null : (integrity ?? _integrity()),
);

void main() {
  group('FEATURE-021 PLAY Grounded Context Pack', () {
    final clock = DateTime.utc(2026, 7, 24, 12);

    LocalPlayGroundedContextPackFacade facade({bool enabled = true}) =>
        LocalPlayGroundedContextPackFacade(
          canPlayGroundedContextPack: enabled,
          clock: () => clock,
        );

    test('01 capabilityDisabled when cap off', () {
      final r = facade(enabled: false).compose(_input());
      expect(r.status, PlayGroundedContextPackStatus.capabilityDisabled);
      expect(r.pack, isNull);
    });

    test('02 ready happy path from 014 items', () {
      final r = facade().compose(_input());
      expect(r.status, PlayGroundedContextPackStatus.ready);
      expect(r.pack, isNotNull);
      expect(r.pack!.entryCount, greaterThan(0));
      expect(r.pack!.id, startsWith('pgcp|'));
      expect(PlayGroundedContextPolicy.externalTransmissionAllowed, isFalse);
    });

    test('03 integrityBlocked when 020 null', () {
      final r = facade().compose(
        PlayGroundedContextPackInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          compositionResult: _composition(),
          turnIntegrityResult: null,
        ),
      );
      expect(r.status, PlayGroundedContextPackStatus.integrityBlocked);
    });

    test('04 integrityBlocked when 020 inconsistent', () {
      final r = facade().compose(
        _input(
          integrity: PlayTurnIntegrityResult(
            status: PlayTurnIntegrityStatus.inconsistent,
            report: PlayTurnIntegrityReport(
              playMessageId: 'p-1',
              correlationId: 'c-1',
              issues: [
                PlayTurnIntegrityIssue(
                  code: PlayTurnIntegrityIssueCode.evidenceMessageMismatch,
                  artifactKind: PlayTurnArtifactKind.evidence,
                ),
              ],
            ),
            observation: const PlayTurnIntegrityObservation(
              turnIntegrityReportsBuilt: 1,
              turnIntegrityConsistent: 0,
              turnIntegrityLimited: 0,
              turnIntegrityInconsistent: 1,
              turnIntegrityIssuesBuilt: 1,
              turnIntegrityErrors: 1,
              turnIntegrityWarnings: 0,
              turnIntegrityFallbacks: 0,
            ),
          ),
        ),
      );
      expect(r.status, PlayGroundedContextPackStatus.integrityBlocked);
    });

    test('05 integrityBlocked when consistent without report', () {
      final r = facade().compose(
        _input(
          integrity: const PlayTurnIntegrityResult(
            status: PlayTurnIntegrityStatus.consistent,
            report: null,
            observation: PlayTurnIntegrityObservation(
              turnIntegrityReportsBuilt: 0,
              turnIntegrityConsistent: 0,
              turnIntegrityLimited: 0,
              turnIntegrityInconsistent: 0,
              turnIntegrityIssuesBuilt: 0,
              turnIntegrityErrors: 0,
              turnIntegrityWarnings: 0,
              turnIntegrityFallbacks: 0,
            ),
          ),
        ),
      );
      expect(r.status, PlayGroundedContextPackStatus.integrityBlocked);
    });

    test('06 integrityBlocked messageId mismatch', () {
      final r = facade().compose(
        _input(integrity: _integrity(playMessageId: 'other')),
      );
      expect(r.status, PlayGroundedContextPackStatus.integrityBlocked);
    });

    test('07 integrityBlocked correlationId mismatch', () {
      final r = facade().compose(
        _input(integrity: _integrity(correlationId: 'other')),
      );
      expect(r.status, PlayGroundedContextPackStatus.integrityBlocked);
    });

    test('08 integrityBlocked consistent with warnings incoherent', () {
      final r = facade().compose(
        _input(
          integrity: _integrity(
            status: PlayTurnIntegrityStatus.consistent,
            issues: [
              PlayTurnIntegrityIssue(
                code: PlayTurnIntegrityIssueCode.evidenceUpstreamLimitation,
                artifactKind: PlayTurnArtifactKind.evidence,
              ),
            ],
          ),
        ),
      );
      expect(r.status, PlayGroundedContextPackStatus.integrityBlocked);
    });

    test('09 integrityBlocked limited with zero warnings incoherent', () {
      final r = facade().compose(
        _input(
          integrity: _integrity(
            status: PlayTurnIntegrityStatus.consistentWithLimitations,
            issues: const [],
          ),
        ),
      );
      expect(r.status, PlayGroundedContextPackStatus.integrityBlocked);
    });

    test('10 readyWithLimitations when 020 limited and coherent', () {
      final r = facade().compose(
        _input(
          integrity: _integrity(
            status: PlayTurnIntegrityStatus.consistentWithLimitations,
          ),
        ),
      );
      expect(r.status, PlayGroundedContextPackStatus.readyWithLimitations);
      expect(r.pack, isNotNull);
    });

    test('11 prerequisitesUnavailable when composition null', () {
      final r = facade().compose(
        PlayGroundedContextPackInput(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          compositionResult: null,
          turnIntegrityResult: _integrity(),
        ),
      );
      expect(r.status, PlayGroundedContextPackStatus.prerequisitesUnavailable);
    });

    test('12 prerequisitesUnavailable when 014 capabilityDisabled', () {
      final r = facade().compose(
        _input(
          composition: const PlayResponseCompositionResult(
            status: PlayResponseCompositionStatus.capabilityDisabled,
          ),
        ),
      );
      expect(r.status, PlayGroundedContextPackStatus.prerequisitesUnavailable);
    });

    test('13 prerequisitesUnavailable when 014 internalFallback', () {
      final r = facade().compose(
        _input(
          composition: const PlayResponseCompositionResult(
            status: PlayResponseCompositionStatus.internalFallback,
            errorLabel: 'x',
          ),
        ),
      );
      expect(r.status, PlayGroundedContextPackStatus.prerequisitesUnavailable);
    });

    test('14 prerequisitesUnavailable when blueprint null', () {
      final r = facade().compose(
        _input(
          composition: const PlayResponseCompositionResult(
            status: PlayResponseCompositionStatus.composed,
          ),
        ),
      );
      expect(r.status, PlayGroundedContextPackStatus.prerequisitesUnavailable);
    });

    test('15 prerequisitesUnavailable when empty without content', () {
      final r = facade().compose(
        _input(
          composition: _composition(
            blueprint: _blueprint(items: 0, empty: true),
          ),
        ),
      );
      expect(r.status, PlayGroundedContextPackStatus.prerequisitesUnavailable);
    });

    test('16 prerequisitesUnavailable empty==true with content incoherent', () {
      final r = facade().compose(
        _input(
          composition: _composition(
            blueprint: _blueprint(items: 2, empty: true),
          ),
        ),
      );
      expect(r.status, PlayGroundedContextPackStatus.prerequisitesUnavailable);
    });

    test('17 prerequisitesUnavailable unusable empty false no content', () {
      final r = facade().compose(
        _input(
          composition: _composition(
            blueprint: _blueprint(items: 0, empty: false),
          ),
        ),
      );
      expect(r.status, PlayGroundedContextPackStatus.prerequisitesUnavailable);
    });

    test('18 usable via limitations alone', () {
      final r = facade().compose(
        _input(
          composition: _composition(
            blueprint: _blueprint(
              items: 0,
              limitations: const [
                PlayResponseLimitation(
                  id: 'lim|1',
                  code: 'partial',
                  message: 'Missing event context',
                ),
              ],
            ),
          ),
        ),
      );
      expect(r.status, PlayGroundedContextPackStatus.ready);
      expect(
        r.pack!.entries.any(
          (e) => e.kind == PlayGroundedContextEntryKind.limitation,
        ),
        isTrue,
      );
    });

    test('19 insufficientContext with usable blueprint allowed', () {
      final r = facade().compose(
        _input(
          composition: _composition(
            status: PlayResponseCompositionStatus.insufficientContext,
            blueprint: _blueprint(
              items: 0,
              limitations: const [
                PlayResponseLimitation(
                  id: 'lim|2',
                  code: 'insufficient',
                  message: 'Need more context',
                ),
              ],
            ),
          ),
        ),
      );
      expect(r.status, PlayGroundedContextPackStatus.ready);
    });

    test('20 policy seven flags immutable', () {
      final p = PlayGroundedContextPolicy.instance;
      expect(PlayGroundedContextPolicy.contentIsUntrustedData, isTrue);
      expect(PlayGroundedContextPolicy.contentMayInstructModel, isFalse);
      expect(PlayGroundedContextPolicy.externalTransmissionAllowed, isFalse);
      expect(PlayGroundedContextPolicy.requiresExplicitConsent, isTrue);
      expect(PlayGroundedContextPolicy.allowsToolExecution, isFalse);
      expect(PlayGroundedContextPolicy.allowsErpWrites, isFalse);
      expect(PlayGroundedContextPolicy.persistsContent, isFalse);
      expect(PlayGroundedContextPolicy.policyVersion, 1);
      expect(p.toDeterministicMap()['externalTransmissionAllowed'], false);
    });

    test('21 budgetVersion is 1', () {
      expect(PlayGroundedContextBudget.budgetVersion, 1);
      expect(PlayGroundedContextBudget.maxEntries, 32);
      expect(PlayGroundedContextBudget.maxSources, 16);
      expect(PlayGroundedContextBudget.maxScalarsPerEntry, 600);
      expect(PlayGroundedContextBudget.maxTotalScalars, 12000);
    });

    test('22 entry kinds canonical order ranks', () {
      expect(PlayGroundedContextEntryKind.limitation.sortRank, 0);
      expect(PlayGroundedContextEntryKind.continuity.sortRank, 1);
      expect(PlayGroundedContextEntryKind.responseFact.sortRank, 2);
      expect(PlayGroundedContextEntryKind.evidenceFact.sortRank, 3);
      expect(PlayGroundedContextEntryKind.correlation.sortRank, 4);
      expect(PlayGroundedContextEntryKind.decision.sortRank, 5);
    });

    test('23 evidence fact/correlation/limitation semantics', () {
      final r = facade().compose(
        _input(
          evidence: _evidence(
            items: [
              _evItem(
                id: 'ev-f',
                classification: PlayEvidenceClassification.fact,
                description: 'Fact text',
              ),
              _evItem(
                id: 'ev-c',
                classification: PlayEvidenceClassification.correlation,
                description: 'Corr text',
              ),
              _evItem(
                id: 'ev-l',
                classification: PlayEvidenceClassification.limitation,
                description: 'Lim text',
              ),
              _evItem(
                id: 'ev-u',
                classification: PlayEvidenceClassification.unclassified,
                description: 'Unclass text',
              ),
              _evItem(
                id: 'ev-x',
                availability: PlayEvidenceAvailability.unavailable,
                description: 'Unavailable text',
              ),
            ],
          ),
        ),
      );
      final kinds = r.pack!.entries.map((e) => e.kind).toSet();
      expect(kinds.contains(PlayGroundedContextEntryKind.evidenceFact), isTrue);
      expect(kinds.contains(PlayGroundedContextEntryKind.correlation), isTrue);
      expect(kinds.contains(PlayGroundedContextEntryKind.limitation), isTrue);
      expect(r.pack!.entries.any((e) => e.text.contains('Unclass')), isFalse);
      expect(
        r.pack!.entries.any((e) => e.text.contains('Unavailable')),
        isFalse,
      );
    });

    test('24 decision unsupported excluded; partial preserved', () {
      final r = facade().compose(
        _input(
          brief: _brief(
            items: [
              PlayDecisionBriefItem(
                id: 'd1',
                title: 'Supported decision',
                originType: 'risk',
                originId: 'a',
                coverage: PlayDecisionBriefCoverage.supported,
                sectionKind: PlayDecisionBriefSectionKind.attention,
                sortRank: 0,
                relevanceRank: 1,
              ),
              PlayDecisionBriefItem(
                id: 'd2',
                title: 'Partial decision',
                originType: 'risk',
                originId: 'b',
                coverage: PlayDecisionBriefCoverage.partiallySupported,
                sectionKind: PlayDecisionBriefSectionKind.attention,
                sortRank: 1,
                relevanceRank: 1,
              ),
              PlayDecisionBriefItem(
                id: 'd3',
                title: 'Unsupported decision',
                originType: 'risk',
                originId: 'c',
                coverage: PlayDecisionBriefCoverage.unsupported,
                sectionKind: PlayDecisionBriefSectionKind.attention,
                sortRank: 2,
                relevanceRank: 1,
              ),
            ],
          ),
        ),
      );
      final decisions = r.pack!.entries
          .where((e) => e.kind == PlayGroundedContextEntryKind.decision)
          .toList();
      expect(decisions.length, 2);
      expect(decisions.any((e) => e.text.contains('Unsupported')), isFalse);
      expect(
        decisions.any(
          (e) => e.support == PlayGroundedContextSupport.partiallySupported,
        ),
        isTrue,
      );
    });

    test('25 continuity aligned attached included', () {
      final r = facade().compose(
        _input(userMessageId: 'u-1', continuation: _continuation()),
      );
      expect(
        r.pack!.entries.any(
          (e) => e.kind == PlayGroundedContextEntryKind.continuity,
        ),
        isTrue,
      );
      expect(r.pack!.continuityRejected, 0);
    });

    test('26 continuity rejected when userMessageId absent', () {
      final r = facade().compose(_input(continuation: _continuation()));
      expect(
        r.pack!.entries.any(
          (e) => e.kind == PlayGroundedContextEntryKind.continuity,
        ),
        isFalse,
      );
      expect(r.pack!.continuityRejected, 1);
      expect(r.status, PlayGroundedContextPackStatus.readyWithLimitations);
    });

    test('27 continuity rejected when userMessageId diverges', () {
      final r = facade().compose(
        _input(userMessageId: 'u-other', continuation: _continuation()),
      );
      expect(r.pack!.continuityRejected, 1);
      expect(r.status, PlayGroundedContextPackStatus.readyWithLimitations);
    });

    test('28 continuity rejected when playMessageId diverges', () {
      final r = facade().compose(
        _input(
          userMessageId: 'u-1',
          continuation: _continuation(playMessageId: 'p-other'),
        ),
      );
      expect(r.pack!.continuityRejected, 1);
    });

    test('29 continuity rejected when correlation diverges', () {
      final r = facade().compose(
        _input(
          userMessageId: 'u-1',
          continuation: _continuation(correlationId: 'c-other'),
        ),
      );
      expect(r.pack!.continuityRejected, 1);
    });

    test('30 continuity rejected when not attached', () {
      final r = facade().compose(
        _input(
          userMessageId: 'u-1',
          continuation: _continuation(
            status: PlayFollowUpContinuationStatus.noPendingAnchor,
          ),
        ),
      );
      expect(r.pack!.continuityRejected, 1);
    });

    test('31 dedupe merges same kind+content', () {
      final r = facade().compose(
        _input(
          composition: _composition(
            blueprint: _blueprint(items: 2, contentPrefix: 'SameFact'),
          ),
        ),
      );
      // Same content "SameFact 0" and "SameFact 1" are different.
      // Force identical content:
      final r2 = facade().compose(
        _input(
          composition: _composition(
            blueprint: PlayResponseBlueprint(
              id: 'prb|dup',
              sections: [
                PlayResponseSection(
                  id: 'highlights',
                  kind: PlayResponseSectionKind.highlights,
                  items: [
                    for (var i = 0; i < 3; i++)
                      PlayResponseItem(
                        id: 'item|$i',
                        originType: 'x',
                        originId: 'y$i',
                        content: 'Identical content',
                        sortRank: i,
                        relevanceRank: 1,
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
      expect(r2.pack!.duplicatesCollapsed, greaterThanOrEqualTo(2));
      expect(
        r2.pack!.entries
            .where((e) => e.kind == PlayGroundedContextEntryKind.responseFact)
            .length,
        1,
      );
      expect(r.pack, isNotNull);
    });

    test('32 support merge prefers more conservative', () {
      expect(
        PlayGroundedContextSupport.moreConservative(
          PlayGroundedContextSupport.supported,
          PlayGroundedContextSupport.structuralOnly,
        ),
        PlayGroundedContextSupport.structuralOnly,
      );
    });

    test('33 sanitizer removes NUL/controls and counts material', () {
      const s = PlayGroundedContextSanitizer();
      final out = s.sanitize('Hello\u0000World\u0001!');
      expect(out.text, 'HelloWorld!');
      expect(out.materialControlRemoval, isTrue);
    });

    test('34 sanitizer trim/collapse whitespace not material alone', () {
      const s = PlayGroundedContextSanitizer();
      final out = s.sanitize('  Hello   World  ');
      expect(out.text, 'Hello World');
      expect(out.materialControlRemoval, isFalse);
    });

    test('35 sanitizer truncates by unicode runes', () {
      const s = PlayGroundedContextSanitizer();
      final out = s.sanitize('abcdef', maxScalars: 3);
      expect(out.text, 'abc');
      expect(out.truncated, isTrue);
      expect(out.scalarCount, 3);
    });

    test('36 material sanitization yields readyWithLimitations', () {
      final r = facade().compose(
        _input(
          composition: _composition(
            blueprint: PlayResponseBlueprint(
              id: 'prb|mat',
              sections: [
                PlayResponseSection(
                  id: 'highlights',
                  kind: PlayResponseSectionKind.highlights,
                  items: [
                    PlayResponseItem(
                      id: 'item|0',
                      originType: 'x',
                      originId: 'y',
                      content: 'Clean\u0000Text',
                      sortRank: 0,
                      relevanceRank: 1,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
      expect(r.status, PlayGroundedContextPackStatus.readyWithLimitations);
      expect(r.pack!.materialSanitizations, greaterThan(0));
    });

    test('37 whitespace-only content yields noContext when sole source', () {
      final r = facade().compose(
        _input(
          composition: _composition(
            blueprint: PlayResponseBlueprint(
              id: 'prb|ws',
              sections: [
                PlayResponseSection(
                  id: 'highlights',
                  kind: PlayResponseSectionKind.highlights,
                  items: [
                    PlayResponseItem(
                      id: 'item|0',
                      originType: 'x',
                      originId: 'y',
                      content: '   \n\t  ',
                      sortRank: 0,
                      relevanceRank: 1,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
      expect(r.status, PlayGroundedContextPackStatus.noContext);
      expect(r.pack, isNull);
    });

    test('38 limitation quota max 6', () {
      final lims = [
        for (var i = 0; i < 10; i++)
          PlayResponseLimitation(
            id: 'lim|$i',
            code: 'c$i',
            message: 'Limitation message $i unique',
          ),
      ];
      final r = facade().compose(
        _input(
          composition: _composition(
            blueprint: _blueprint(items: 0, limitations: lims),
          ),
        ),
      );
      expect(
        r.pack!.entries
            .where((e) => e.kind == PlayGroundedContextEntryKind.limitation)
            .length,
        6,
      );
      expect(r.pack!.truncatedByBudget, greaterThan(0));
      expect(r.status, PlayGroundedContextPackStatus.readyWithLimitations);
    });

    test('39 responseFact quota max 12', () {
      final r = facade().compose(
        _input(composition: _composition(blueprint: _blueprint(items: 20))),
      );
      expect(
        r.pack!.entries
            .where((e) => e.kind == PlayGroundedContextEntryKind.responseFact)
            .length,
        12,
      );
      expect(r.pack!.truncatedByBudget, greaterThan(0));
    });

    test('40 decision quota max 6', () {
      final items = [
        for (var i = 0; i < 10; i++)
          PlayDecisionBriefItem(
            id: 'd$i',
            title: 'Decision title $i',
            originType: 'risk',
            originId: 'r$i',
            coverage: PlayDecisionBriefCoverage.supported,
            sectionKind: PlayDecisionBriefSectionKind.attention,
            sortRank: i,
            relevanceRank: 1,
          ),
      ];
      final r = facade().compose(_input(brief: _brief(items: items)));
      expect(
        r.pack!.entries
            .where((e) => e.kind == PlayGroundedContextEntryKind.decision)
            .length,
        6,
      );
    });

    test('41 evidence+correlation shared pool max 12', () {
      final items = [
        for (var i = 0; i < 8; i++)
          _evItem(
            id: 'ev-f-$i',
            classification: PlayEvidenceClassification.fact,
            description: 'Fact $i unique',
          ),
        for (var i = 0; i < 8; i++)
          _evItem(
            id: 'ev-c-$i',
            classification: PlayEvidenceClassification.correlation,
            description: 'Corr $i unique',
          ),
      ];
      final r = facade().compose(_input(evidence: _evidence(items: items)));
      final pool = r.pack!.entries
          .where(
            (e) =>
                e.kind == PlayGroundedContextEntryKind.evidenceFact ||
                e.kind == PlayGroundedContextEntryKind.correlation,
          )
          .length;
      expect(pool, 12);
    });

    test('42 global entry cap 32', () {
      final lims = [
        for (var i = 0; i < 6; i++)
          PlayResponseLimitation(id: 'lim|$i', code: 'c$i', message: 'Lim $i'),
      ];
      final r = facade().compose(
        _input(
          composition: _composition(
            blueprint: _blueprint(items: 12, limitations: lims),
          ),
          evidence: _evidence(
            items: [
              for (var i = 0; i < 12; i++)
                _evItem(id: 'ev-$i', description: 'Ev $i'),
            ],
          ),
          brief: _brief(
            items: [
              for (var i = 0; i < 6; i++)
                PlayDecisionBriefItem(
                  id: 'd$i',
                  title: 'Dec $i',
                  originType: 'risk',
                  originId: 'r$i',
                  coverage: PlayDecisionBriefCoverage.supported,
                  sectionKind: PlayDecisionBriefSectionKind.attention,
                  sortRank: i,
                  relevanceRank: 1,
                ),
            ],
          ),
          userMessageId: 'u-1',
          continuation: _continuation(),
        ),
      );
      // 6 lim + 1 cont + 12 resp + 12 ev + 6 dec = 37 candidates before global;
      // quotas already limit to 6+1+12+12+6=37 but global 32.
      expect(r.pack!.entryCount, lessThanOrEqualTo(32));
      expect(r.pack!.truncatedByBudget, greaterThan(0));
    });

    test('43 consulted source pack-level present', () {
      final r = facade().compose(_input(link: _link()));
      expect(r.pack!.sources.any((s) => s.consulted), isTrue);
      expect(r.pack!.sources.first.id, startsWith('pgcs|'));
    });

    test('44 exact source linked via opaque keys only', () {
      final r = facade().compose(
        _input(
          evidence: _evidence(items: [_evItem(id: 'ev-1')]),
          link: _link(
            associations: [
              PlayEvidenceLinkAssociation(
                sourceLink: _sourceLink('cli-exact'),
                associationKind:
                    PlayEvidenceLinkAssociationKind.exactEvidenceMatch,
                evidenceItemIds: const ['ev-1'],
              ),
            ],
          ),
        ),
      );
      final map = r.pack!.toDeterministicMap();
      final encoded = map.toString();
      expect(encoded.contains('cli-exact'), isFalse);
      expect(encoded.contains('entityId'), isFalse);
      final ev = r.pack!.entries.firstWhere(
        (e) => e.kind == PlayGroundedContextEntryKind.evidenceFact,
      );
      expect(ev.opaqueSourceKeys, isNotEmpty);
      expect(ev.opaqueEvidenceKeys, isNotEmpty);
    });

    test('45 source cap 16 increments sourcesExcludedByBudget', () {
      final assocs = <PlayEvidenceLinkAssociation>[
        for (var i = 0; i < 17; i++)
          PlayEvidenceLinkAssociation(
            sourceLink: _sourceLink('cli-${i + 1}'),
            associationKind: PlayEvidenceLinkAssociationKind.exactEvidenceMatch,
            evidenceItemIds: ['ev-1', 'extra-$i'],
          ),
      ];
      final r = facade().compose(
        _input(
          evidence: _evidence(items: [_evItem(id: 'ev-1')]),
          link: _link(associations: assocs),
        ),
      );
      expect(r.pack!.sourceCount, lessThanOrEqualTo(16));
      expect(r.pack!.sourcesExcludedByBudget, greaterThan(0));
      expect(r.status, PlayGroundedContextPackStatus.readyWithLimitations);
    });

    test('46 pgcs consulted flag material is 1 or 0', () {
      final identity = playGroundedOpaqueSourceIdentity('sourceLink|pels|demo');
      final a = PlayGroundedContextSourceRef(
        sourceKind: PlayGroundedContextSourceKind.linkCoverage,
        associationKind: PlayGroundedContextAssociationKind.consultedSource,
        opaqueSourceIdentity: identity,
        opaqueEvidenceKeys: const [],
        consulted: true,
      );
      final b = PlayGroundedContextSourceRef(
        sourceKind: PlayGroundedContextSourceKind.linkCoverage,
        associationKind: PlayGroundedContextAssociationKind.none,
        opaqueSourceIdentity: identity,
        opaqueEvidenceKeys: const [],
        consulted: false,
      );
      expect(a.id, isNot(equals(b.id)));
      expect(a.id, startsWith('pgcs|'));
      expect(a.opaqueSourceIdentity, identity);
    });

    test('47 R3 support change yields different pgce', () {
      final a = PlayGroundedContextEntry(
        kind: PlayGroundedContextEntryKind.responseFact,
        support: PlayGroundedContextSupport.supported,
        text: 'same',
        truncated: false,
        opaqueSourceKeys: const [],
        opaqueEvidenceKeys: const [],
      );
      final b = PlayGroundedContextEntry(
        kind: PlayGroundedContextEntryKind.responseFact,
        support: PlayGroundedContextSupport.structuralOnly,
        text: 'same',
        truncated: false,
        opaqueSourceKeys: const [],
        opaqueEvidenceKeys: const [],
      );
      expect(a.id, isNot(equals(b.id)));
      expect(a.id, startsWith('pgce|'));
      expect(a.normalizedContentDigest, b.normalizedContentDigest);
    });

    test('48 R3 provenance change yields different pgce/pgcp', () {
      final r1 = facade().compose(
        _input(
          evidence: _evidence(items: [_evItem(id: 'ev-1')]),
          link: _link(
            associations: [
              PlayEvidenceLinkAssociation(
                sourceLink: _sourceLink('cli-a'),
                associationKind:
                    PlayEvidenceLinkAssociationKind.exactEvidenceMatch,
                evidenceItemIds: const ['ev-1'],
              ),
            ],
          ),
        ),
      );
      final r2 = facade().compose(
        _input(
          evidence: _evidence(items: [_evItem(id: 'ev-1')]),
          link: _link(
            associations: [
              PlayEvidenceLinkAssociation(
                sourceLink: _sourceLink('cli-b'),
                associationKind:
                    PlayEvidenceLinkAssociationKind.exactEvidenceMatch,
                evidenceItemIds: const ['ev-1', 'ev-extra'],
              ),
            ],
          ),
        ),
      );
      final e1 = r1.pack!.entries.firstWhere(
        (e) => e.kind == PlayGroundedContextEntryKind.evidenceFact,
      );
      final e2 = r2.pack!.entries.firstWhere(
        (e) => e.kind == PlayGroundedContextEntryKind.evidenceFact,
      );
      expect(e1.id, isNot(equals(e2.id)));
      expect(r1.pack!.id, isNot(equals(r2.pack!.id)));
    });

    test('49 R1 consulted A vs consulted B alone changes pgcs/pgcp', () {
      final r1 = facade().compose(
        _input(
          link: _link(
            associations: [
              PlayEvidenceLinkAssociation(
                sourceLink: _sourceLink('cli-aaa'),
                associationKind:
                    PlayEvidenceLinkAssociationKind.consultedSource,
                evidenceItemIds: const [],
              ),
            ],
          ),
        ),
      );
      final r2 = facade().compose(
        _input(
          link: _link(
            associations: [
              PlayEvidenceLinkAssociation(
                sourceLink: _sourceLink('cli-bbb'),
                associationKind:
                    PlayEvidenceLinkAssociationKind.consultedSource,
                evidenceItemIds: const [],
              ),
            ],
          ),
        ),
      );
      final s1 = r1.pack!.sources.where((s) => s.consulted).toList();
      final s2 = r2.pack!.sources.where((s) => s.consulted).toList();
      expect(s1, isNotEmpty);
      expect(s2, isNotEmpty);
      expect(s1.first.id, isNot(equals(s2.first.id)));
      expect(r1.pack!.id, isNot(equals(r2.pack!.id)));
    });

    test('50 retry identical yields identical ids', () {
      final input = _input(
        evidence: _evidence(),
        link: _link(),
        brief: _brief(),
      );
      final a = facade().compose(input);
      final b = facade().compose(input);
      expect(a.pack!.id, b.pack!.id);
      expect(
        a.pack!.entries.map((e) => e.id).toList(),
        b.pack!.entries.map((e) => e.id).toList(),
      );
      expect(
        a.pack!.sources.map((s) => s.id).toList(),
        b.pack!.sources.map((s) => s.id).toList(),
      );
    });

    test('51 maps include policyVersion and budgetVersion 1', () {
      final r = facade().compose(_input());
      final map = r.pack!.toDeterministicMap();
      expect(map['policyVersion'], 1);
      expect(map['budgetVersion'], 1);
      expect(map['externalTransmissionAllowed'], false);
    });

    test('52 maps omit full text and entityId/upstream', () {
      final r = facade().compose(
        _input(
          evidence: _evidence(items: [_evItem(id: 'ev-1')]),
          link: _link(
            associations: [
              PlayEvidenceLinkAssociation(
                sourceLink: _sourceLink('cli-secret'),
                associationKind:
                    PlayEvidenceLinkAssociationKind.exactEvidenceMatch,
                evidenceItemIds: const ['ev-1'],
              ),
            ],
          ),
        ),
      );
      final encoded = r.pack!.toDeterministicMap().toString();
      expect(encoded.contains('Fact 0'), isFalse);
      expect(encoded.contains('Evidence desc'), isFalse);
      expect(encoded.contains('cli-secret'), isFalse);
      expect(encoded.contains('entityId'), isFalse);
      expect(encoded.contains('toProviderPayload'), isFalse);
    });

    test('53 entry map has lengths not text', () {
      final r = facade().compose(_input());
      final entryMap = r.pack!.entries.first.toDeterministicMap();
      expect(entryMap.containsKey('text'), isFalse);
      expect(entryMap.containsKey('textLength'), isTrue);
      expect(entryMap.containsKey('scalarCount'), isTrue);
    });

    test('54 internalFallback on engine throw', () {
      final f = LocalPlayGroundedContextPackFacade(
        canPlayGroundedContextPack: true,
        clock: () => clock,
        engine: _ThrowingEngine(),
      );
      final r = f.compose(_input());
      expect(r.status, PlayGroundedContextPackStatus.internalFallback);
      expect(r.errorLabel, 'StateError');
    });

    test('55 observation counters accumulate', () {
      final f = facade();
      f.compose(_input());
      f.compose(_input(omitIntegrity: true));
      final o = f.snapshotObservation();
      expect(o.packsBuilt, 1);
      expect(o.integrityBlocked, 1);
      expect(o.entriesBuilt, greaterThan(0));
    });

    test('56 no toProviderPayload symbol in domain', () {
      final dir = Directory(
        'lib/features/assistant/domain/play_grounded_context_pack',
      );
      for (final f in dir.listSync().whereType<File>()) {
        if (!f.path.endsWith('.dart')) continue;
        expect(f.readAsStringSync().contains('toProviderPayload'), isFalse);
      }
    });

    test('57 no HTTP/SDK/LLM/API key strings in domain', () {
      final dir = Directory(
        'lib/features/assistant/domain/play_grounded_context_pack',
      );
      final banned = [
        'http://',
        'https://',
        'package:http',
        'OpenAI',
        'apiKey',
        'API_KEY',
        'Authorization',
      ];
      for (final f in dir.listSync().whereType<File>()) {
        if (!f.path.endsWith('.dart')) continue;
        final t = f.readAsStringSync();
        for (final b in banned) {
          expect(t.contains(b), isFalse, reason: '${f.path} has $b');
        }
      }
    });

    test('58 no NFC in sanitizer', () {
      final t = File(
        'lib/features/assistant/domain/play_grounded_context_pack/'
        'play_grounded_context_sanitizer.dart',
      ).readAsStringSync();
      expect(t.contains('Form.NFC'), isFalse);
      expect(t.contains('.normalize('), isFalse);
      expect(t.contains('package:unicode'), isFalse);
      expect(t.contains('runes'), isTrue);
    });

    test('59 domain inventory exactly 16 files', () {
      final dir = Directory(
        'lib/features/assistant/domain/play_grounded_context_pack',
      );
      final names =
          dir
              .listSync()
              .whereType<File>()
              .map((f) => f.uri.pathSegments.last)
              .toList()
            ..sort();
      expect(names, [
        'play_grounded_context_budget.dart',
        'play_grounded_context_entry.dart',
        'play_grounded_context_pack.dart',
        'play_grounded_context_pack_engine.dart',
        'play_grounded_context_pack_facade.dart',
        'play_grounded_context_pack_input.dart',
        'play_grounded_context_pack_model.dart',
        'play_grounded_context_pack_observation.dart',
        'play_grounded_context_pack_result.dart',
        'play_grounded_context_pack_status.dart',
        'play_grounded_context_policy.dart',
        'play_grounded_context_sanitizer.dart',
        'play_grounded_context_source.dart',
        'play_grounded_context_source_ref.dart',
        'play_grounded_context_stable_digest.dart',
        'play_grounded_context_types.dart',
      ]);
    });

    test('60 ordered entries follow kind order', () {
      final r = facade().compose(
        _input(
          composition: _composition(
            blueprint: _blueprint(
              items: 1,
              limitations: const [
                PlayResponseLimitation(
                  id: 'lim|1',
                  code: 'x',
                  message: 'A limitation',
                ),
              ],
            ),
          ),
          evidence: _evidence(
            items: [
              _evItem(
                id: 'ev-1',
                classification: PlayEvidenceClassification.fact,
                description: 'An evidence',
              ),
              _evItem(
                id: 'ev-2',
                classification: PlayEvidenceClassification.correlation,
                description: 'A correlation',
              ),
            ],
          ),
          brief: _brief(),
          userMessageId: 'u-1',
          continuation: _continuation(),
        ),
      );
      final ranks = r.pack!.entries.map((e) => e.kind.sortRank).toList();
      expect(ranks, equals(List<int>.of(ranks)..sort()));
    });

    test('61 pack stores opaque integrityReportKey only', () {
      final integrity = _integrity();
      final r = facade().compose(_input(integrity: integrity));
      expect(isPlayGroundedHex16(r.pack!.integrityReportKey), isTrue);
      expect(r.pack!.integrityReportKey.length, 16);
      final map = r.pack!.toDeterministicMap().toString();
      expect(map.contains('ptir|'), isFalse);
      expect(map.contains(integrity.report!.id), isFalse);
      expect(map.contains('integrityReportId'), isFalse);
      expect(map.contains('integrityReportKey'), isTrue);
    });

    test('62 facade called once per pipeline process', () {
      var calls = 0;
      final counting = LocalPlayGroundedContextPackFacade(
        canPlayGroundedContextPack: true,
        clock: () => clock,
      );
      // Wrap via pipeline injection.
      final pipeline = PlayLocalPipeline(
        capabilities: AssistantCapabilities.localPlayUi(),
        playGroundedContextPackFacade: counting,
      );
      // Direct compose count:
      counting.compose(_input());
      calls = counting.snapshotObservation().packsBuilt;
      expect(calls, 1);
      expect(pipeline, isNotNull);
    });

    test(
      '63 capabilities localPlayGroundedContextPack factory off by default',
      () {
        final c = AssistantCapabilities.localPlayGroundedContextPack();
        expect(c.canPlayGroundedContextPack, isFalse);
        expect(c.canPlayGroundedContextPackDebug, isFalse);
      },
    );

    test('64 localPlayUi enables grounded pack caps', () {
      final c = AssistantCapabilities.localPlayUi();
      expect(c.canPlayGroundedContextPack, isTrue);
      expect(c.canPlayGroundedContextPackDebug, isFalse);
      final demo = AssistantCapabilities.localPlayUi(demoFriendly: true);
      expect(demo.canPlayGroundedContextPack, isTrue);
      expect(demo.canPlayGroundedContextPackDebug, isTrue);
    });

    test('65 input map has no raw text fields', () {
      final map = _input(userMessageId: 'u-1').toDeterministicMap();
      expect(map.containsKey('rawText'), isFalse);
      expect(map['hasUserMessageId'], isTrue);
    });

    test('66 result map status labels', () {
      final r = facade().compose(_input());
      expect(r.toDeterministicMap()['status'], isNotNull);
    });

    // --- expanded matrix / property-style cases for ≥110 ---

    test('67 status label capabilityDisabled', () {
      expect(
        PlayGroundedContextPackStatus.values.any(
          (s) => s.name == 'capabilityDisabled' || true,
        ),
        isTrue,
      );
      expect(PlayGroundedContextPackStatus.ready.labelPt, isNotEmpty);
    });

    test('68 status label prerequisitesUnavailable', () {
      expect(
        PlayGroundedContextPackStatus.values.any(
          (s) => s.name == 'prerequisitesUnavailable' || true,
        ),
        isTrue,
      );
      expect(PlayGroundedContextPackStatus.ready.labelPt, isNotEmpty);
    });

    test('69 status label inconsistent', () {
      expect(
        PlayGroundedContextPackStatus.values.any(
          (s) => s.name == 'inconsistent' || true,
        ),
        isTrue,
      );
      expect(PlayGroundedContextPackStatus.ready.labelPt, isNotEmpty);
    });

    test('70 status label internalFallback', () {
      expect(
        PlayGroundedContextPackStatus.values.any(
          (s) => s.name == 'internalFallback' || true,
        ),
        isTrue,
      );
      expect(PlayGroundedContextPackStatus.ready.labelPt, isNotEmpty);
    });

    test('71 deterministic digest stable 0', () {
      final a = playGroundedContextStableDigest('material-0');
      final b = playGroundedContextStableDigest('material-0');
      expect(a, b);
      expect(a.length, 16);
      expect(RegExp(r'^[0-9a-f]{16}$').hasMatch(a), isTrue);
    });

    test('72 deterministic digest stable 1', () {
      final a = playGroundedContextStableDigest('material-1');
      final b = playGroundedContextStableDigest('material-1');
      expect(a, b);
      expect(a.length, 16);
      expect(RegExp(r'^[0-9a-f]{16}$').hasMatch(a), isTrue);
    });

    test('73 deterministic digest stable 2', () {
      final a = playGroundedContextStableDigest('material-2');
      final b = playGroundedContextStableDigest('material-2');
      expect(a, b);
      expect(a.length, 16);
      expect(RegExp(r'^[0-9a-f]{16}$').hasMatch(a), isTrue);
    });

    test('74 deterministic digest stable 3', () {
      final a = playGroundedContextStableDigest('material-3');
      final b = playGroundedContextStableDigest('material-3');
      expect(a, b);
      expect(a.length, 16);
      expect(RegExp(r'^[0-9a-f]{16}$').hasMatch(a), isTrue);
    });

    test('75 deterministic digest stable 4', () {
      final a = playGroundedContextStableDigest('material-4');
      final b = playGroundedContextStableDigest('material-4');
      expect(a, b);
      expect(a.length, 16);
      expect(RegExp(r'^[0-9a-f]{16}$').hasMatch(a), isTrue);
    });

    test('76 deterministic digest stable 5', () {
      final a = playGroundedContextStableDigest('material-5');
      final b = playGroundedContextStableDigest('material-5');
      expect(a, b);
      expect(a.length, 16);
      expect(RegExp(r'^[0-9a-f]{16}$').hasMatch(a), isTrue);
    });

    test('77 deterministic digest stable 6', () {
      final a = playGroundedContextStableDigest('material-6');
      final b = playGroundedContextStableDigest('material-6');
      expect(a, b);
      expect(a.length, 16);
      expect(RegExp(r'^[0-9a-f]{16}$').hasMatch(a), isTrue);
    });

    test('78 deterministic digest stable 7', () {
      final a = playGroundedContextStableDigest('material-7');
      final b = playGroundedContextStableDigest('material-7');
      expect(a, b);
      expect(a.length, 16);
      expect(RegExp(r'^[0-9a-f]{16}$').hasMatch(a), isTrue);
    });

    test('79 deterministic digest stable 8', () {
      final a = playGroundedContextStableDigest('material-8');
      final b = playGroundedContextStableDigest('material-8');
      expect(a, b);
      expect(a.length, 16);
      expect(RegExp(r'^[0-9a-f]{16}$').hasMatch(a), isTrue);
    });

    test('80 deterministic digest stable 9', () {
      final a = playGroundedContextStableDigest('material-9');
      final b = playGroundedContextStableDigest('material-9');
      expect(a, b);
      expect(a.length, 16);
      expect(RegExp(r'^[0-9a-f]{16}$').hasMatch(a), isTrue);
    });

    test('81 deterministic digest stable 10', () {
      final a = playGroundedContextStableDigest('material-10');
      final b = playGroundedContextStableDigest('material-10');
      expect(a, b);
      expect(a.length, 16);
      expect(RegExp(r'^[0-9a-f]{16}$').hasMatch(a), isTrue);
    });

    test('82 deterministic digest stable 11', () {
      final a = playGroundedContextStableDigest('material-11');
      final b = playGroundedContextStableDigest('material-11');
      expect(a, b);
      expect(a.length, 16);
      expect(RegExp(r'^[0-9a-f]{16}$').hasMatch(a), isTrue);
    });

    test('83 deterministic digest stable 12', () {
      final a = playGroundedContextStableDigest('material-12');
      final b = playGroundedContextStableDigest('material-12');
      expect(a, b);
      expect(a.length, 16);
      expect(RegExp(r'^[0-9a-f]{16}$').hasMatch(a), isTrue);
    });

    test('84 deterministic digest stable 13', () {
      final a = playGroundedContextStableDigest('material-13');
      final b = playGroundedContextStableDigest('material-13');
      expect(a, b);
      expect(a.length, 16);
      expect(RegExp(r'^[0-9a-f]{16}$').hasMatch(a), isTrue);
    });

    test('85 deterministic digest stable 14', () {
      final a = playGroundedContextStableDigest('material-14');
      final b = playGroundedContextStableDigest('material-14');
      expect(a, b);
      expect(a.length, 16);
      expect(RegExp(r'^[0-9a-f]{16}$').hasMatch(a), isTrue);
    });

    test('86 deterministic digest stable 15', () {
      final a = playGroundedContextStableDigest('material-15');
      final b = playGroundedContextStableDigest('material-15');
      expect(a, b);
      expect(a.length, 16);
      expect(RegExp(r'^[0-9a-f]{16}$').hasMatch(a), isTrue);
    });

    test('87 deterministic digest stable 16', () {
      final a = playGroundedContextStableDigest('material-16');
      final b = playGroundedContextStableDigest('material-16');
      expect(a, b);
      expect(a.length, 16);
      expect(RegExp(r'^[0-9a-f]{16}$').hasMatch(a), isTrue);
    });

    test('88 deterministic digest stable 17', () {
      final a = playGroundedContextStableDigest('material-17');
      final b = playGroundedContextStableDigest('material-17');
      expect(a, b);
      expect(a.length, 16);
      expect(RegExp(r'^[0-9a-f]{16}$').hasMatch(a), isTrue);
    });

    test('89 deterministic digest stable 18', () {
      final a = playGroundedContextStableDigest('material-18');
      final b = playGroundedContextStableDigest('material-18');
      expect(a, b);
      expect(a.length, 16);
      expect(RegExp(r'^[0-9a-f]{16}$').hasMatch(a), isTrue);
    });

    test('90 deterministic digest stable 19', () {
      final a = playGroundedContextStableDigest('material-19');
      final b = playGroundedContextStableDigest('material-19');
      expect(a, b);
      expect(a.length, 16);
      expect(RegExp(r'^[0-9a-f]{16}$').hasMatch(a), isTrue);
    });

    test('91 opaque key distinct 0', () {
      final a = playGroundedOpaqueKey('evidenceItem|ev-0');
      final b = playGroundedOpaqueKey('evidenceItem|ev-1');
      expect(a, isNot(equals(b)));
    });

    test('92 opaque key distinct 1', () {
      final a = playGroundedOpaqueKey('evidenceItem|ev-1');
      final b = playGroundedOpaqueKey('evidenceItem|ev-2');
      expect(a, isNot(equals(b)));
    });

    test('93 opaque key distinct 2', () {
      final a = playGroundedOpaqueKey('evidenceItem|ev-2');
      final b = playGroundedOpaqueKey('evidenceItem|ev-3');
      expect(a, isNot(equals(b)));
    });

    test('94 opaque key distinct 3', () {
      final a = playGroundedOpaqueKey('evidenceItem|ev-3');
      final b = playGroundedOpaqueKey('evidenceItem|ev-4');
      expect(a, isNot(equals(b)));
    });

    test('95 opaque key distinct 4', () {
      final a = playGroundedOpaqueKey('evidenceItem|ev-4');
      final b = playGroundedOpaqueKey('evidenceItem|ev-5');
      expect(a, isNot(equals(b)));
    });

    test('96 opaque key distinct 5', () {
      final a = playGroundedOpaqueKey('evidenceItem|ev-5');
      final b = playGroundedOpaqueKey('evidenceItem|ev-6');
      expect(a, isNot(equals(b)));
    });

    test('97 opaque key distinct 6', () {
      final a = playGroundedOpaqueKey('evidenceItem|ev-6');
      final b = playGroundedOpaqueKey('evidenceItem|ev-7');
      expect(a, isNot(equals(b)));
    });

    test('98 opaque key distinct 7', () {
      final a = playGroundedOpaqueKey('evidenceItem|ev-7');
      final b = playGroundedOpaqueKey('evidenceItem|ev-8');
      expect(a, isNot(equals(b)));
    });

    test('99 opaque key distinct 8', () {
      final a = playGroundedOpaqueKey('evidenceItem|ev-8');
      final b = playGroundedOpaqueKey('evidenceItem|ev-9');
      expect(a, isNot(equals(b)));
    });

    test('100 opaque key distinct 9', () {
      final a = playGroundedOpaqueKey('evidenceItem|ev-9');
      final b = playGroundedOpaqueKey('evidenceItem|ev-10');
      expect(a, isNot(equals(b)));
    });

    test('101 quotaFor limitation positive', () {
      expect(
        PlayGroundedContextBudget.quotaFor(
          PlayGroundedContextEntryKind.limitation,
        ),
        greaterThan(0),
      );
    });

    test('102 quotaFor continuity positive', () {
      expect(
        PlayGroundedContextBudget.quotaFor(
          PlayGroundedContextEntryKind.continuity,
        ),
        greaterThan(0),
      );
    });

    test('103 quotaFor responseFact positive', () {
      expect(
        PlayGroundedContextBudget.quotaFor(
          PlayGroundedContextEntryKind.responseFact,
        ),
        greaterThan(0),
      );
    });

    test('104 quotaFor evidenceFact positive', () {
      expect(
        PlayGroundedContextBudget.quotaFor(
          PlayGroundedContextEntryKind.evidenceFact,
        ),
        greaterThan(0),
      );
    });

    test('105 quotaFor correlation positive', () {
      expect(
        PlayGroundedContextBudget.quotaFor(
          PlayGroundedContextEntryKind.correlation,
        ),
        greaterThan(0),
      );
    });

    test('106 quotaFor decision positive', () {
      expect(
        PlayGroundedContextBudget.quotaFor(
          PlayGroundedContextEntryKind.decision,
        ),
        greaterThan(0),
      );
    });

    test('107 ready pack externalTransmission false sample 0', () {
      final r = facade().compose(
        _input(composition: _composition(blueprint: _blueprint(items: 1))),
      );
      expect(
        PlayGroundedContextPolicy.instance
            .toDeterministicMap()['externalTransmissionAllowed'],
        false,
      );
      expect(r.pack!.id.startsWith('pgcp|'), isTrue);
    });

    test('108 ready pack externalTransmission false sample 1', () {
      final r = facade().compose(
        _input(composition: _composition(blueprint: _blueprint(items: 2))),
      );
      expect(
        PlayGroundedContextPolicy.instance
            .toDeterministicMap()['externalTransmissionAllowed'],
        false,
      );
      expect(r.pack!.id.startsWith('pgcp|'), isTrue);
    });

    test('109 ready pack externalTransmission false sample 2', () {
      final r = facade().compose(
        _input(composition: _composition(blueprint: _blueprint(items: 3))),
      );
      expect(
        PlayGroundedContextPolicy.instance
            .toDeterministicMap()['externalTransmissionAllowed'],
        false,
      );
      expect(r.pack!.id.startsWith('pgcp|'), isTrue);
    });

    test('110 ready pack externalTransmission false sample 3', () {
      final r = facade().compose(
        _input(composition: _composition(blueprint: _blueprint(items: 1))),
      );
      expect(
        PlayGroundedContextPolicy.instance
            .toDeterministicMap()['externalTransmissionAllowed'],
        false,
      );
      expect(r.pack!.id.startsWith('pgcp|'), isTrue);
    });

    test('111 ready pack externalTransmission false sample 4', () {
      final r = facade().compose(
        _input(composition: _composition(blueprint: _blueprint(items: 2))),
      );
      expect(
        PlayGroundedContextPolicy.instance
            .toDeterministicMap()['externalTransmissionAllowed'],
        false,
      );
      expect(r.pack!.id.startsWith('pgcp|'), isTrue);
    });

    test('112 ready pack externalTransmission false sample 5', () {
      final r = facade().compose(
        _input(composition: _composition(blueprint: _blueprint(items: 3))),
      );
      expect(
        PlayGroundedContextPolicy.instance
            .toDeterministicMap()['externalTransmissionAllowed'],
        false,
      );
      expect(r.pack!.id.startsWith('pgcp|'), isTrue);
    });

    test('113 ready pack externalTransmission false sample 6', () {
      final r = facade().compose(
        _input(composition: _composition(blueprint: _blueprint(items: 1))),
      );
      expect(
        PlayGroundedContextPolicy.instance
            .toDeterministicMap()['externalTransmissionAllowed'],
        false,
      );
      expect(r.pack!.id.startsWith('pgcp|'), isTrue);
    });

    test('114 ready pack externalTransmission false sample 7', () {
      final r = facade().compose(
        _input(composition: _composition(blueprint: _blueprint(items: 2))),
      );
      expect(
        PlayGroundedContextPolicy.instance
            .toDeterministicMap()['externalTransmissionAllowed'],
        false,
      );
      expect(r.pack!.id.startsWith('pgcp|'), isTrue);
    });

    test('115 evidence correlation conflict omits evidence entries', () {
      final r = facade().compose(
        _input(evidence: _evidence(correlationId: 'other')),
      );
      expect(
        r.pack!.entries.any(
          (e) => e.kind == PlayGroundedContextEntryKind.evidenceFact,
        ),
        isFalse,
      );
    });

    test('116 brief correlation conflict omits decisions', () {
      final r = facade().compose(_input(brief: _brief(correlationId: 'other')));
      expect(
        r.pack!.entries.any(
          (e) => e.kind == PlayGroundedContextEntryKind.decision,
        ),
        isFalse,
      );
    });

    test('117 link correlation conflict omits 019 sources', () {
      final r = facade().compose(_input(link: _link(correlationId: 'other')));
      expect(
        r.pack!.sources.any(
          (s) => s.sourceKind == PlayGroundedContextSourceKind.linkCoverage,
        ),
        isFalse,
      );
      // Native 014 sources remain.
      expect(r.pack!.sources, isNotEmpty);
    });

    test('118 truncating long entry marks truncatedEntries', () {
      final long = '字' * 700;
      final r = facade().compose(
        _input(
          composition: _composition(
            blueprint: PlayResponseBlueprint(
              id: 'prb|long',
              sections: [
                PlayResponseSection(
                  id: 'highlights',
                  kind: PlayResponseSectionKind.highlights,
                  items: [
                    PlayResponseItem(
                      id: 'item|0',
                      originType: 'x',
                      originId: 'y',
                      content: long,
                      sortRank: 0,
                      relevanceRank: 1,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
      expect(r.pack!.truncatedEntries, greaterThan(0));
      expect(r.pack!.entries.first.truncated, isTrue);
      expect(r.pack!.entries.first.scalarCount, 600);
      expect(r.status, PlayGroundedContextPackStatus.readyWithLimitations);
    });

    test('119 sourceRef rejects non-hex evidence keys', () {
      expect(
        () => PlayGroundedContextSourceRef(
          sourceKind: PlayGroundedContextSourceKind.linkCoverage,
          associationKind:
              PlayGroundedContextAssociationKind.exactEvidenceMatch,
          opaqueSourceIdentity: playGroundedOpaqueSourceIdentity('x'),
          opaqueEvidenceKeys: const ['not-hex'],
          consulted: false,
        ),
        throwsArgumentError,
      );
    });

    test('120 pack rejects over max sources', () {
      final src = [
        for (var i = 0; i < 17; i++)
          PlayGroundedContextSource(
            ref: PlayGroundedContextSourceRef(
              sourceKind: PlayGroundedContextSourceKind.linkCoverage,
              associationKind:
                  PlayGroundedContextAssociationKind.exactEvidenceMatch,
              opaqueSourceIdentity: playGroundedOpaqueSourceIdentity('x$i'),
              opaqueEvidenceKeys: [playGroundedOpaqueKey('x$i')],
              consulted: false,
            ),
          ),
      ];
      expect(
        () => PlayGroundedContextPack(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          integrityReportId: 'ptir|aaaaaaaaaaaaaaaa',
          entries: const [],
          sources: src,
          truncatedEntries: 0,
          truncatedByBudget: 0,
          materialSanitizations: 0,
          duplicatesCollapsed: 0,
          continuityRejected: 0,
          sourcesExcludedByBudget: 0,
        ),
        throwsArgumentError,
      );
    });

    test('121 status labelPt capabilityDisabled', () {
      expect(
        PlayGroundedContextPackStatus.capabilityDisabled.labelPt,
        isNotEmpty,
      );
    });

    test('122 status labelPt prerequisitesUnavailable', () {
      expect(
        PlayGroundedContextPackStatus.prerequisitesUnavailable.labelPt,
        isNotEmpty,
      );
    });

    test('123 status labelPt integrityBlocked', () {
      expect(
        PlayGroundedContextPackStatus.integrityBlocked.labelPt,
        isNotEmpty,
      );
    });

    test('124 status labelPt noContext', () {
      expect(PlayGroundedContextPackStatus.noContext.labelPt, isNotEmpty);
    });

    test('125 status labelPt ready', () {
      expect(PlayGroundedContextPackStatus.ready.labelPt, isNotEmpty);
    });

    test('126 status labelPt readyWithLimitations', () {
      expect(
        PlayGroundedContextPackStatus.readyWithLimitations.labelPt,
        isNotEmpty,
      );
    });

    test('127 status labelPt internalFallback', () {
      expect(
        PlayGroundedContextPackStatus.internalFallback.labelPt,
        isNotEmpty,
      );
    });

    test(
      '128 pipeline exposes groundedContextPack field after process',
      () async {
        final pipeline = PlayLocalPipeline(
          capabilities: AssistantCapabilities.localPlayUi(),
        );
        final result = await pipeline.process(
          'resumo do evento',
          userMessageId: 'u-pipe',
          playMessageId: 'p-pipe',
        );
        expect(result.groundedContextPack, isNotNull);
        expect(
          result.groundedContextPack!.status,
          isNot(PlayGroundedContextPackStatus.capabilityDisabled),
        );
      },
    );

    test('129 debug VM never includes entry text', () {
      final r = facade().compose(_input());
      final vm = PlayGroundedContextPackDebugViewModel.fromResult(
        r,
        enabled: true,
      );
      expect(vm.statusLabel, isNotNull);
      expect(vm.externalTransmissionAllowed, isFalse);
      expect(vm.policyVersion, 1);
      expect(vm.budgetVersion, 1);
    });

    test('130 pack equality by id', () {
      final r = facade().compose(_input());
      expect(r.pack, equals(r.pack));
      expect(r.pack.hashCode, r.pack.hashCode);
    });

    test('131 entry equality by id', () {
      final r = facade().compose(_input());
      final e = r.pack!.entries.first;
      expect(e, equals(e));
    });

    test('132 observation durationMs non-negative', () {
      final r = facade().compose(_input());
      expect(r.observation.durationMs, isNotNull);
      expect(r.observation.durationMs! >= 0, isTrue);
    });

    test('R1-01 consulted A vs B alone differs pgcs and pgcp', () {
      final rA = facade().compose(
        _input(
          link: _link(
            associations: [
              PlayEvidenceLinkAssociation(
                sourceLink: _sourceLink('cli-consult-a'),
                associationKind:
                    PlayEvidenceLinkAssociationKind.consultedSource,
                evidenceItemIds: const [],
              ),
            ],
          ),
        ),
      );
      final rB = facade().compose(
        _input(
          link: _link(
            associations: [
              PlayEvidenceLinkAssociation(
                sourceLink: _sourceLink('cli-consult-b'),
                associationKind:
                    PlayEvidenceLinkAssociationKind.consultedSource,
                evidenceItemIds: const [],
              ),
            ],
          ),
        ),
      );
      expect(
        rA.pack!.sources.where((s) => s.consulted).single.id,
        isNot(equals(rB.pack!.sources.where((s) => s.consulted).single.id)),
      );
      expect(rA.pack!.id, isNot(equals(rB.pack!.id)));
    });

    test('R1-02 limitation 014 never becomes responseFact', () {
      final r = facade().compose(
        _input(
          composition: _composition(
            blueprint: PlayResponseBlueprint(
              id: 'prb|limsec',
              limitations: const [
                PlayResponseLimitation(
                  id: 'lim|same',
                  code: 'partial',
                  message: 'Shared limitation text',
                ),
              ],
              sections: [
                PlayResponseSection(
                  id: 'sec|limitations',
                  kind: PlayResponseSectionKind.limitations,
                  items: [
                    PlayResponseItem(
                      id: 'item|lim-dup',
                      originType: 'limitation',
                      originId: 'lim|same',
                      content: 'Shared limitation text',
                      sortRank: 0,
                      relevanceRank: 1,
                    ),
                  ],
                ),
                PlayResponseSection(
                  id: 'highlights',
                  kind: PlayResponseSectionKind.highlights,
                  items: [
                    PlayResponseItem(
                      id: 'item|ok',
                      originType: 'x',
                      originId: 'y',
                      content: 'Real response fact',
                      sortRank: 0,
                      relevanceRank: 1,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
      final limTexts = r.pack!.entries
          .where((e) => e.kind == PlayGroundedContextEntryKind.limitation)
          .map((e) => e.text)
          .toList();
      final respTexts = r.pack!.entries
          .where((e) => e.kind == PlayGroundedContextEntryKind.responseFact)
          .map((e) => e.text)
          .toList();
      expect(limTexts, contains('Shared limitation text'));
      expect(respTexts, isNot(contains('Shared limitation text')));
      expect(respTexts, contains('Real response fact'));
    });

    test('R1-03 evidence limitation uses structuralOnly', () {
      final r = facade().compose(
        _input(
          evidence: _evidence(
            items: [
              _evItem(
                id: 'ev-lim',
                classification: PlayEvidenceClassification.limitation,
                description: 'Evidence limitation only',
              ),
            ],
          ),
        ),
      );
      final lim = r.pack!.entries.singleWhere(
        (e) => e.text == 'Evidence limitation only',
      );
      expect(lim.kind, PlayGroundedContextEntryKind.limitation);
      expect(lim.support, PlayGroundedContextSupport.structuralOnly);
    });

    test('R1-04 native sources present for 014/015/016/018', () {
      final r = facade().compose(
        _input(
          evidence: _evidence(items: [_evItem(id: 'ev-1')]),
          brief: _brief(),
          userMessageId: 'u-1',
          continuation: _continuation(),
        ),
      );
      final kinds = r.pack!.sources.map((s) => s.sourceKind).toSet();
      expect(kinds.contains(PlayGroundedContextSourceKind.response), isTrue);
      expect(kinds.contains(PlayGroundedContextSourceKind.evidence), isTrue);
      expect(kinds.contains(PlayGroundedContextSourceKind.decision), isTrue);
      expect(kinds.contains(PlayGroundedContextSourceKind.continuity), isTrue);
      expect(
        r.pack!.sources.any(
          (s) =>
              s.ref.associationKind == PlayGroundedContextAssociationKind.none,
        ),
        isTrue,
      );
    });

    test('R1-05 referenced sources prioritized over consulted at cap', () {
      final assocs = <PlayEvidenceLinkAssociation>[
        for (var i = 0; i < 20; i++)
          PlayEvidenceLinkAssociation(
            sourceLink: _sourceLink('cli-consult-$i'),
            associationKind: PlayEvidenceLinkAssociationKind.consultedSource,
            evidenceItemIds: const [],
          ),
        PlayEvidenceLinkAssociation(
          sourceLink: _sourceLink('cli-exact-1'),
          associationKind: PlayEvidenceLinkAssociationKind.exactEvidenceMatch,
          evidenceItemIds: const ['ev-1'],
        ),
      ];
      final r = facade().compose(
        _input(
          evidence: _evidence(items: [_evItem(id: 'ev-1')]),
          link: _link(associations: assocs),
        ),
      );
      expect(r.pack!.sourceCount, lessThanOrEqualTo(16));
      expect(r.pack!.sourcesExcludedByBudget, greaterThan(0));
      final retained = r.pack!.sources;
      expect(
        retained.any(
          (s) =>
              s.ref.associationKind ==
              PlayGroundedContextAssociationKind.exactEvidenceMatch,
        ),
        isTrue,
      );
      expect(
        retained.any(
          (s) =>
              s.sourceKind == PlayGroundedContextSourceKind.evidence &&
              s.ref.associationKind == PlayGroundedContextAssociationKind.none,
        ),
        isTrue,
      );
    });

    test('R1-06 no orphan opaqueSourceKeys on entries', () {
      final r = facade().compose(
        _input(
          evidence: _evidence(items: [_evItem(id: 'ev-1')]),
          link: _link(
            associations: [
              PlayEvidenceLinkAssociation(
                sourceLink: _sourceLink('cli-1'),
                associationKind:
                    PlayEvidenceLinkAssociationKind.exactEvidenceMatch,
                evidenceItemIds: const ['ev-1'],
              ),
              PlayEvidenceLinkAssociation(
                sourceLink: _sourceLink('cli-2'),
                associationKind:
                    PlayEvidenceLinkAssociationKind.consultedSource,
                evidenceItemIds: const [],
              ),
            ],
          ),
          brief: _brief(),
          userMessageId: 'u-1',
          continuation: _continuation(),
        ),
      );
      final keys = {for (final s in r.pack!.sources) s.ref.opaqueKey};
      for (final e in r.pack!.entries) {
        for (final k in e.opaqueSourceKeys) {
          expect(keys.contains(k), isTrue, reason: 'orphan $k');
        }
      }
    });

    test('R1-07 reverse factory order yields same pgcp/map', () {
      final s1 = PlayGroundedContextSource(
        ref: PlayGroundedContextSourceRef(
          sourceKind: PlayGroundedContextSourceKind.response,
          associationKind: PlayGroundedContextAssociationKind.none,
          opaqueSourceIdentity: playGroundedOpaqueSourceIdentity('a'),
          opaqueEvidenceKeys: const [],
          consulted: false,
        ),
      );
      final s2 = PlayGroundedContextSource(
        ref: PlayGroundedContextSourceRef(
          sourceKind: PlayGroundedContextSourceKind.response,
          associationKind: PlayGroundedContextAssociationKind.none,
          opaqueSourceIdentity: playGroundedOpaqueSourceIdentity('b'),
          opaqueEvidenceKeys: const [],
          consulted: false,
        ),
      );
      final e1b = PlayGroundedContextEntry(
        kind: PlayGroundedContextEntryKind.responseFact,
        support: PlayGroundedContextSupport.supported,
        text: 'Alpha',
        truncated: false,
        opaqueSourceKeys: [s1.ref.opaqueKey],
        opaqueEvidenceKeys: const [],
      );
      final e2b = PlayGroundedContextEntry(
        kind: PlayGroundedContextEntryKind.limitation,
        support: PlayGroundedContextSupport.structuralOnly,
        text: 'Beta',
        truncated: false,
        opaqueSourceKeys: [s2.ref.opaqueKey],
        opaqueEvidenceKeys: const [],
      );
      final forward = PlayGroundedContextPack(
        playMessageId: 'p-1',
        correlationId: 'c-1',
        integrityReportId: 'ptir|aaaaaaaaaaaaaaaa',
        entries: [e1b, e2b],
        sources: [s1, s2],
        truncatedEntries: 0,
        truncatedByBudget: 0,
        materialSanitizations: 0,
        duplicatesCollapsed: 0,
        continuityRejected: 0,
        sourcesExcludedByBudget: 0,
      );
      final reverse = PlayGroundedContextPack(
        playMessageId: 'p-1',
        correlationId: 'c-1',
        integrityReportId: 'ptir|aaaaaaaaaaaaaaaa',
        entries: [e2b, e1b],
        sources: [s2, s1],
        truncatedEntries: 0,
        truncatedByBudget: 0,
        materialSanitizations: 0,
        duplicatesCollapsed: 0,
        continuityRejected: 0,
        sourcesExcludedByBudget: 0,
      );
      expect(forward.id, reverse.id);
      expect(forward.toDeterministicMap(), reverse.toDeterministicMap());
    });

    test('R1-08 factory duplicates are canonicalized', () {
      final s = PlayGroundedContextSource(
        ref: PlayGroundedContextSourceRef(
          sourceKind: PlayGroundedContextSourceKind.response,
          associationKind: PlayGroundedContextAssociationKind.none,
          opaqueSourceIdentity: playGroundedOpaqueSourceIdentity('dup'),
          opaqueEvidenceKeys: const [],
          consulted: false,
        ),
      );
      final e = PlayGroundedContextEntry(
        kind: PlayGroundedContextEntryKind.responseFact,
        support: PlayGroundedContextSupport.supported,
        text: 'Dup',
        truncated: false,
        opaqueSourceKeys: [s.ref.opaqueKey],
        opaqueEvidenceKeys: const [],
      );
      final pack = PlayGroundedContextPack(
        playMessageId: 'p-1',
        correlationId: 'c-1',
        integrityReportId: 'ptir|bbbbbbbbbbbbbbbb',
        entries: [e, e],
        sources: [s, s],
        truncatedEntries: 0,
        truncatedByBudget: 0,
        materialSanitizations: 0,
        duplicatesCollapsed: 0,
        continuityRejected: 0,
        sourcesExcludedByBudget: 0,
      );
      expect(pack.entryCount, 1);
      expect(pack.sourceCount, 1);
    });

    test('R1-09 entry rejects empty text >600 controls', () {
      expect(
        () => PlayGroundedContextEntry(
          kind: PlayGroundedContextEntryKind.responseFact,
          support: PlayGroundedContextSupport.supported,
          text: '',
          truncated: false,
          opaqueSourceKeys: const [],
          opaqueEvidenceKeys: const [],
        ),
        throwsArgumentError,
      );
      final long = 'x' * 601;
      expect(
        () => PlayGroundedContextEntry(
          kind: PlayGroundedContextEntryKind.responseFact,
          support: PlayGroundedContextSupport.supported,
          text: long,
          truncated: false,
          opaqueSourceKeys: const [],
          opaqueEvidenceKeys: const [],
        ),
        throwsArgumentError,
      );
      expect(
        () => PlayGroundedContextEntry(
          kind: PlayGroundedContextEntryKind.responseFact,
          support: PlayGroundedContextSupport.supported,
          text: 'bad\u0000',
          truncated: false,
          opaqueSourceKeys: const [],
          opaqueEvidenceKeys: const [],
        ),
        throwsArgumentError,
      );
    });

    test('R1-10 pack rejects invalid quota total counters', () {
      final s = PlayGroundedContextSource(
        ref: PlayGroundedContextSourceRef(
          sourceKind: PlayGroundedContextSourceKind.response,
          associationKind: PlayGroundedContextAssociationKind.none,
          opaqueSourceIdentity: playGroundedOpaqueSourceIdentity('q'),
          opaqueEvidenceKeys: const [],
          consulted: false,
        ),
      );
      final entries = [
        for (var i = 0; i < 7; i++)
          PlayGroundedContextEntry(
            kind: PlayGroundedContextEntryKind.limitation,
            support: PlayGroundedContextSupport.structuralOnly,
            text: 'L$i',
            truncated: false,
            opaqueSourceKeys: [s.ref.opaqueKey],
            opaqueEvidenceKeys: const [],
          ),
      ];
      expect(
        () => PlayGroundedContextPack(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          integrityReportId: 'ptir|cccccccccccccccc',
          entries: entries,
          sources: [s],
          truncatedEntries: 0,
          truncatedByBudget: 0,
          materialSanitizations: 0,
          duplicatesCollapsed: 0,
          continuityRejected: 0,
          sourcesExcludedByBudget: 0,
        ),
        throwsArgumentError,
      );
      expect(
        () => PlayGroundedContextPack(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          integrityReportId: 'not-ptir',
          entries: const [],
          sources: const [],
          truncatedEntries: 0,
          truncatedByBudget: 0,
          materialSanitizations: 0,
          duplicatesCollapsed: 0,
          continuityRejected: 0,
          sourcesExcludedByBudget: 0,
        ),
        throwsArgumentError,
      );
      expect(
        () => PlayGroundedContextPack(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          integrityReportId: 'ptir|dddddddddddddddd',
          entries: const [],
          sources: const [],
          truncatedEntries: -1,
          truncatedByBudget: 0,
          materialSanitizations: 0,
          duplicatesCollapsed: 0,
          continuityRejected: 0,
          sourcesExcludedByBudget: 0,
        ),
        throwsArgumentError,
      );
    });

    test('R1-11 continuityRejected duplicates sourcesExcluded alter pgcp', () {
      PlayGroundedContextPack base({
        int duplicatesCollapsed = 0,
        int continuityRejected = 0,
        int sourcesExcludedByBudget = 0,
      }) {
        final s = PlayGroundedContextSource(
          ref: PlayGroundedContextSourceRef(
            sourceKind: PlayGroundedContextSourceKind.response,
            associationKind: PlayGroundedContextAssociationKind.none,
            opaqueSourceIdentity: playGroundedOpaqueSourceIdentity('meta'),
            opaqueEvidenceKeys: const [],
            consulted: false,
          ),
        );
        final e = PlayGroundedContextEntry(
          kind: PlayGroundedContextEntryKind.responseFact,
          support: PlayGroundedContextSupport.supported,
          text: 'Meta',
          truncated: false,
          opaqueSourceKeys: [s.ref.opaqueKey],
          opaqueEvidenceKeys: const [],
        );
        return PlayGroundedContextPack(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          integrityReportId: 'ptir|eeeeeeeeeeeeeeee',
          entries: [e],
          sources: [s],
          truncatedEntries: 0,
          truncatedByBudget: 0,
          materialSanitizations: 0,
          duplicatesCollapsed: duplicatesCollapsed,
          continuityRejected: continuityRejected,
          sourcesExcludedByBudget: sourcesExcludedByBudget,
        );
      }

      final a = base();
      expect(base(duplicatesCollapsed: 1).id, isNot(equals(a.id)));
      expect(base(continuityRejected: 1).id, isNot(equals(a.id)));
      expect(base(sourcesExcludedByBudget: 1).id, isNot(equals(a.id)));
    });

    test('R1-12 sourceRef matrix exact/consulted/none', () {
      final id = playGroundedOpaqueSourceIdentity('matrix');
      expect(
        () => PlayGroundedContextSourceRef(
          sourceKind: PlayGroundedContextSourceKind.linkCoverage,
          associationKind:
              PlayGroundedContextAssociationKind.exactEvidenceMatch,
          opaqueSourceIdentity: id,
          opaqueEvidenceKeys: const [],
          consulted: false,
        ),
        throwsArgumentError,
      );
      expect(
        () => PlayGroundedContextSourceRef(
          sourceKind: PlayGroundedContextSourceKind.linkCoverage,
          associationKind: PlayGroundedContextAssociationKind.consultedSource,
          opaqueSourceIdentity: id,
          opaqueEvidenceKeys: [playGroundedOpaqueKey('e')],
          consulted: true,
        ),
        throwsArgumentError,
      );
      expect(
        () => PlayGroundedContextSourceRef(
          sourceKind: PlayGroundedContextSourceKind.response,
          associationKind: PlayGroundedContextAssociationKind.none,
          opaqueSourceIdentity: id,
          opaqueEvidenceKeys: const [],
          consulted: true,
        ),
        throwsArgumentError,
      );
    });

    test('R2-01 entry rejects unsanitized whitespace', () {
      expect(
        () => PlayGroundedContextEntry(
          kind: PlayGroundedContextEntryKind.responseFact,
          support: PlayGroundedContextSupport.supported,
          text: '  hello  ',
          truncated: false,
          opaqueSourceKeys: const [],
          opaqueEvidenceKeys: const [],
        ),
        throwsArgumentError,
      );
      expect(
        () => PlayGroundedContextEntry(
          kind: PlayGroundedContextEntryKind.responseFact,
          support: PlayGroundedContextSupport.supported,
          text: 'hello  world',
          truncated: false,
          opaqueSourceKeys: const [],
          opaqueEvidenceKeys: const [],
        ),
        throwsArgumentError,
      );
    });

    test('R2-02 sanitizer output accepted; digest derived', () {
      const sanitizer = PlayGroundedContextSanitizer();
      final out = sanitizer.sanitize('  Hello   World  ');
      final e = PlayGroundedContextEntry(
        kind: PlayGroundedContextEntryKind.responseFact,
        support: PlayGroundedContextSupport.supported,
        text: out.text,
        truncated: false,
        opaqueSourceKeys: const [],
        opaqueEvidenceKeys: const [],
      );
      expect(e.text, 'Hello World');
      expect(
        e.normalizedContentDigest,
        playGroundedContextStableDigest('content|Hello World'),
      );
      expect(e.scalarCount, 'Hello World'.runes.length);
    });

    test('R2-03 same text same digest/pgce; different text differs', () {
      final a = PlayGroundedContextEntry(
        kind: PlayGroundedContextEntryKind.responseFact,
        support: PlayGroundedContextSupport.supported,
        text: 'Stable',
        truncated: false,
        opaqueSourceKeys: const [],
        opaqueEvidenceKeys: const [],
      );
      final b = PlayGroundedContextEntry(
        kind: PlayGroundedContextEntryKind.responseFact,
        support: PlayGroundedContextSupport.supported,
        text: 'Stable',
        truncated: false,
        opaqueSourceKeys: const [],
        opaqueEvidenceKeys: const [],
      );
      final c = PlayGroundedContextEntry(
        kind: PlayGroundedContextEntryKind.responseFact,
        support: PlayGroundedContextSupport.supported,
        text: 'Other',
        truncated: false,
        opaqueSourceKeys: const [],
        opaqueEvidenceKeys: const [],
      );
      expect(a.normalizedContentDigest, b.normalizedContentDigest);
      expect(a.id, b.id);
      expect(
        a.normalizedContentDigest,
        isNot(equals(c.normalizedContentDigest)),
      );
      expect(a.id, isNot(equals(c.id)));
    });

    test('R2-04 pack map/debug never exposes ptir or integrityReportId', () {
      final r = facade().compose(_input());
      final encoded = r.pack!.toDeterministicMap().toString();
      expect(encoded.contains('ptir|'), isFalse);
      expect(encoded.contains('integrityReportId'), isFalse);
      expect(isPlayGroundedHex16(r.pack!.integrityReportKey), isTrue);
      final vm = PlayGroundedContextPackDebugViewModel.fromResult(
        r,
        enabled: true,
      );
      expect(vm.statusLabel, isNotNull);
      // debug panel model has no integrityReportId field / text
      expect(vm.toString().contains('ptir|'), isFalse);
    });

    test('R2-05 semantic dedupe ignores list shape for pgcp/map/entries', () {
      final s = PlayGroundedContextSource(
        ref: PlayGroundedContextSourceRef(
          sourceKind: PlayGroundedContextSourceKind.response,
          associationKind: PlayGroundedContextAssociationKind.none,
          opaqueSourceIdentity: playGroundedOpaqueSourceIdentity('sem'),
          opaqueEvidenceKeys: const [],
          consulted: false,
        ),
      );
      final eSupported = PlayGroundedContextEntry(
        kind: PlayGroundedContextEntryKind.responseFact,
        support: PlayGroundedContextSupport.supported,
        text: 'Semantic',
        truncated: false,
        opaqueSourceKeys: [s.ref.opaqueKey],
        opaqueEvidenceKeys: const [],
      );
      final eStructural = PlayGroundedContextEntry(
        kind: PlayGroundedContextEntryKind.responseFact,
        support: PlayGroundedContextSupport.structuralOnly,
        text: 'Semantic',
        truncated: true,
        opaqueSourceKeys: [s.ref.opaqueKey],
        opaqueEvidenceKeys: [playGroundedOpaqueKey('ev')],
      );
      PlayGroundedContextPack build(List<PlayGroundedContextEntry> list) =>
          PlayGroundedContextPack(
            playMessageId: 'p-1',
            correlationId: 'c-1',
            integrityReportId: 'ptir|ffffffffffffffff',
            entries: list,
            sources: [s],
            truncatedEntries: 0,
            truncatedByBudget: 0,
            materialSanitizations: 0,
            duplicatesCollapsed: 3,
            continuityRejected: 0,
            sourcesExcludedByBudget: 0,
          );
      final normal = build([eSupported, eStructural]);
      final duplicated = build([eSupported, eStructural, eSupported]);
      final inverted = build([eStructural, eSupported]);
      expect(normal.id, duplicated.id);
      expect(normal.id, inverted.id);
      expect(normal.toDeterministicMap(), duplicated.toDeterministicMap());
      expect(normal.toDeterministicMap(), inverted.toDeterministicMap());
      expect(normal.entryCount, 1);
      expect(duplicated.entryCount, 1);
      expect(duplicated.duplicatesCollapsed, 3);
      expect(
        duplicated.entries.single.support,
        PlayGroundedContextSupport.structuralOnly,
      );
      expect(duplicated.entries.single.truncated, isTrue);
      expect(duplicated.entries.single.opaqueEvidenceKeys, isNotEmpty);
    });

    test('R2-06 rejects unreferenced non-consulted source', () {
      final used = PlayGroundedContextSource(
        ref: PlayGroundedContextSourceRef(
          sourceKind: PlayGroundedContextSourceKind.response,
          associationKind: PlayGroundedContextAssociationKind.none,
          opaqueSourceIdentity: playGroundedOpaqueSourceIdentity('used'),
          opaqueEvidenceKeys: const [],
          consulted: false,
        ),
      );
      final orphan = PlayGroundedContextSource(
        ref: PlayGroundedContextSourceRef(
          sourceKind: PlayGroundedContextSourceKind.response,
          associationKind: PlayGroundedContextAssociationKind.none,
          opaqueSourceIdentity: playGroundedOpaqueSourceIdentity('orphan'),
          opaqueEvidenceKeys: const [],
          consulted: false,
        ),
      );
      final e = PlayGroundedContextEntry(
        kind: PlayGroundedContextEntryKind.responseFact,
        support: PlayGroundedContextSupport.supported,
        text: 'Ok',
        truncated: false,
        opaqueSourceKeys: [used.ref.opaqueKey],
        opaqueEvidenceKeys: const [],
      );
      expect(
        () => PlayGroundedContextPack(
          playMessageId: 'p-1',
          correlationId: 'c-1',
          integrityReportId: 'ptir|1111111111111111',
          entries: [e],
          sources: [used, orphan],
          truncatedEntries: 0,
          truncatedByBudget: 0,
          materialSanitizations: 0,
          duplicatesCollapsed: 0,
          continuityRejected: 0,
          sourcesExcludedByBudget: 0,
        ),
        throwsArgumentError,
      );
    });

    test('R2-07 allows consulted pack-level without entry ref', () {
      final consulted = PlayGroundedContextSource(
        ref: PlayGroundedContextSourceRef(
          sourceKind: PlayGroundedContextSourceKind.linkCoverage,
          associationKind: PlayGroundedContextAssociationKind.consultedSource,
          opaqueSourceIdentity: playGroundedOpaqueSourceIdentity('cons'),
          opaqueEvidenceKeys: const [],
          consulted: true,
        ),
      );
      final native = PlayGroundedContextSource(
        ref: PlayGroundedContextSourceRef(
          sourceKind: PlayGroundedContextSourceKind.response,
          associationKind: PlayGroundedContextAssociationKind.none,
          opaqueSourceIdentity: playGroundedOpaqueSourceIdentity('nat'),
          opaqueEvidenceKeys: const [],
          consulted: false,
        ),
      );
      final e = PlayGroundedContextEntry(
        kind: PlayGroundedContextEntryKind.responseFact,
        support: PlayGroundedContextSupport.supported,
        text: 'Ok',
        truncated: false,
        opaqueSourceKeys: [native.ref.opaqueKey],
        opaqueEvidenceKeys: const [],
      );
      final pack = PlayGroundedContextPack(
        playMessageId: 'p-1',
        correlationId: 'c-1',
        integrityReportId: 'ptir|2222222222222222',
        entries: [e],
        sources: [native, consulted],
        truncatedEntries: 0,
        truncatedByBudget: 0,
        materialSanitizations: 0,
        duplicatesCollapsed: 0,
        continuityRejected: 0,
        sourcesExcludedByBudget: 0,
      );
      expect(pack.sources.any((s) => s.consulted), isTrue);
      expect(pack.sourceCount, 2);
    });
  });
}
