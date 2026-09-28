import 'dart:io';
import 'package:eventpro/features/assistant/domain/play_decision_brief/play_decision_brief.dart';
import 'package:eventpro/features/assistant/domain/play_evidence_explorer/play_evidence_explorer.dart';
import 'package:eventpro/features/assistant/domain/play_guided_follow_ups/play_guided_follow_ups.dart';
import 'package:eventpro/features/assistant/domain/play_response_builder/play_response_builder.dart';
import 'package:flutter_test/flutter_test.dart';

class _ThrowingEngine extends LocalPlayGuidedFollowUpsEngine {
  @override
  PlayGuidedFollowUpsSet compose(PlayGuidedFollowUpsInput input) =>
      throw StateError('forced');
}

void main() {
  group('FEATURE-017 PLAY Guided Follow-ups', () {
    final now = DateTime.utc(2026, 7, 24);
    DateTime clock() => now;

    PlayResponseBlueprint blueprint({
      List<PlayResponseLimitation> limitations = const [],
      int items = 0,
    }) => PlayResponseBlueprint(
      id: 'prb|1',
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
                  content: 'IGNORED $i',
                  sortRank: i,
                  relevanceRank: 1,
                ),
            ],
          ),
      ],
    );

    PlayEvidenceExplorerResult evidence({
      String messageId = 'p-1',
      String? correlationId = 'c-1',
      PlayEvidenceExplorerStatus status = PlayEvidenceExplorerStatus.available,
      List<PlayEvidenceItem> items = const [],
    }) {
      final bundle =
          status == PlayEvidenceExplorerStatus.noEvidence && items.isEmpty
          ? null
          : PlayEvidenceBundle(
              id: 'peb|1',
              messageId: messageId,
              correlationId: correlationId,
              groups: [
                PlayEvidenceGroup(
                  id: 'peg|1',
                  section: const PlayEvidenceSectionRef(
                    id: 'evidence',
                    kind: PlayResponseSectionKind.evidence,
                    displayOrder: 1,
                  ),
                  items: items,
                ),
              ],
              limitations: const [],
              duplicateEvidenceCollapsed: 0,
              unavailableSourceCount: items
                  .where(
                    (item) =>
                        item.evidenceAvailability ==
                        PlayEvidenceAvailability.unavailable,
                  )
                  .length,
              linkIntentCount: 0,
            );
      return PlayEvidenceExplorerResult(
        status: status,
        bundle: bundle,
        observation: const PlayEvidenceExplorerObservation(
          evidenceBundlesBuilt: 0,
          evidenceGroupsBuilt: 0,
          evidenceItemsBuilt: 0,
          duplicateEvidenceCollapsed: 0,
          linkIntentsEmitted: 0,
          unavailableSources: 0,
          evidenceFallbacks: 0,
        ),
      );
    }

    PlayEvidenceItem evidenceItem({
      PlayEvidenceAvailability availability =
          PlayEvidenceAvailability.available,
      PlayEvidenceClassification classification =
          PlayEvidenceClassification.fact,
      String description = 'IGNORED DESCRIPTION',
    }) => PlayEvidenceItem(
      id: 'pev|1',
      originalEvidenceId: 'ev|1',
      source: const PlayEvidenceSourceRef(
        sourceType: 'source',
        sourceId: '1',
        label: 'IGNORED SOURCE',
      ),
      sections: const [
        PlayEvidenceSectionRef(
          id: 'evidence',
          kind: PlayResponseSectionKind.evidence,
          displayOrder: 1,
        ),
      ],
      classification: classification,
      description: description,
      evidenceAvailability: availability,
      link: const PlayEvidenceLink(
        availability: PlayEvidenceLinkAvailability.unavailable,
      ),
    );

    PlayDecisionBriefResult brief({
      String messageId = 'p-1',
      String? correlationId = 'c-1',
      PlayDecisionBriefStatus status = PlayDecisionBriefStatus.available,
      PlayDecisionBriefCoverage coverage = PlayDecisionBriefCoverage.supported,
      List<PlayDecisionBriefItem> items = const [],
      bool present = true,
    }) {
      final value = !present
          ? null
          : PlayDecisionBrief(
              id: 'pdb|1',
              messageId: messageId,
              correlationId: correlationId,
              sections: [
                PlayDecisionBriefSection(
                  id: 'pdbs|1',
                  kind: PlayDecisionBriefSectionKind.attention,
                  items: items,
                ),
              ],
              coverageSummary: PlayDecisionBriefCoverageSummary(
                evidenceItemCount: 0,
                availableCount: 0,
                unavailableCount: 0,
                unclassifiedCount: 0,
                linkIntentCount: 0,
                duplicateEvidenceCollapsed: 0,
                overall: coverage,
              ),
              overallCoverage: coverage,
              duplicateItemsCollapsed: 0,
            );
      return PlayDecisionBriefResult(
        status: status,
        brief: value,
        observation: const PlayDecisionBriefObservation(
          decisionBriefsBuilt: 0,
          decisionBriefSectionsBuilt: 0,
          decisionBriefItemsBuilt: 0,
          decisionBriefEvidenceRefsLinked: 0,
          decisionBriefDuplicatesCollapsed: 0,
          decisionBriefPartial: 0,
          decisionBriefFallbacks: 0,
        ),
      );
    }

    PlayDecisionBriefItem briefItem(PlayDecisionBriefCoverage coverage) =>
        PlayDecisionBriefItem(
          id: 'pdbi|1',
          title: 'IGNORED TITLE',
          originType: 'playContext.risk',
          originId: 'risk|1',
          coverage: coverage,
          sectionKind: PlayDecisionBriefSectionKind.attention,
          sortRank: 1,
          relevanceRank: 1,
        );

    PlayGuidedFollowUpsResult compose(
      PlayGuidedFollowUpsInput input, {
      bool enabled = true,
      LocalPlayGuidedFollowUpsEngine? engine,
    }) => LocalPlayGuidedFollowUpsFacade(
      canPlayGuidedFollowUps: enabled,
      clock: clock,
      engine: engine,
    ).compose(input);

    PlayGuidedFollowUpsInput input({
      PlayResponseBlueprint? bp,
      PlayEvidenceExplorerResult? ev,
      PlayDecisionBriefResult? db,
      String id = 'p-1',
      String? correlationId = 'c-1',
    }) => PlayGuidedFollowUpsInput(
      messageId: id,
      correlationId: correlationId,
      blueprint: bp,
      evidenceResult: ev,
      decisionBriefResult: db,
    );

    test('1 insufficient_context maps to provideEventContext', () {
      final r = compose(
        input(
          bp: blueprint(
            limitations: const [
              PlayResponseLimitation(
                id: 'lim|1',
                code: 'insufficient_context',
                message: 'ANY TEXT IGNORED',
              ),
            ],
          ),
        ),
      );
      expect(
        r.followUps!.items.single.kind,
        PlayGuidedFollowUpKind.provideEventContext,
      );
    });
    test('2 timeline_unavailable maps to specifyTimelineScope', () {
      final r = compose(
        input(
          bp: blueprint(
            limitations: const [
              PlayResponseLimitation(
                id: 'lim|1',
                code: 'timeline_unavailable',
                message: 'X',
              ),
            ],
          ),
        ),
      );
      expect(
        r.followUps!.items.single.kind,
        PlayGuidedFollowUpKind.specifyTimelineScope,
      );
    });
    test('3 insights_unavailable maps to chooseModulesToCompare', () {
      final r = compose(
        input(
          bp: blueprint(
            limitations: const [
              PlayResponseLimitation(
                id: 'lim|1',
                code: 'insights_unavailable',
                message: 'X',
              ),
            ],
          ),
        ),
      );
      expect(
        r.followUps!.items.single.kind,
        PlayGuidedFollowUpKind.chooseModulesToCompare,
      );
    });
    test('4 unknown limitation creates no follow-up', () {
      final r = compose(
        input(
          bp: blueprint(
            limitations: const [
              PlayResponseLimitation(
                id: 'lim|1',
                code: 'unknown',
                message: 'X',
              ),
            ],
          ),
        ),
      );
      expect(r.status, PlayGuidedFollowUpsStatus.noFollowUps);
    });
    test('5 unavailable evidence maps to clarifyEvidenceSource', () {
      final r = compose(
        input(
          ev: evidence(
            items: [
              evidenceItem(availability: PlayEvidenceAvailability.unavailable),
            ],
          ),
        ),
      );
      expect(
        r.followUps!.items.single.kind,
        PlayGuidedFollowUpKind.clarifyEvidenceSource,
      );
    });
    test('6 unclassified evidence maps to requestSupportingInformation', () {
      final r = compose(
        input(
          ev: evidence(
            items: [
              evidenceItem(
                classification: PlayEvidenceClassification.unclassified,
              ),
            ],
          ),
        ),
      );
      expect(
        r.followUps!.items.single.kind,
        PlayGuidedFollowUpKind.requestSupportingInformation,
      );
    });
    test('7 unsupported brief maps to requestSupportingInformation', () {
      final r = compose(
        input(db: brief(coverage: PlayDecisionBriefCoverage.unsupported)),
      );
      expect(
        r.followUps!.items.single.kind,
        PlayGuidedFollowUpKind.requestSupportingInformation,
      );
    });
    test('8 partial brief maps to narrowDecisionScope', () {
      final r = compose(
        input(
          db: brief(coverage: PlayDecisionBriefCoverage.partiallySupported),
        ),
      );
      expect(
        r.followUps!.items.single.kind,
        PlayGuidedFollowUpKind.narrowDecisionScope,
      );
    });
    test('9 unsupported brief item maps to requestSupportingInformation', () {
      final r = compose(
        input(
          db: brief(items: [briefItem(PlayDecisionBriefCoverage.unsupported)]),
        ),
      );
      expect(
        r.followUps!.items.single.kind,
        PlayGuidedFollowUpKind.requestSupportingInformation,
      );
    });
    test('10 partial brief item maps to narrowDecisionScope', () {
      final r = compose(
        input(
          db: brief(
            items: [briefItem(PlayDecisionBriefCoverage.partiallySupported)],
          ),
        ),
      );
      expect(
        r.followUps!.items.single.kind,
        PlayGuidedFollowUpKind.narrowDecisionScope,
      );
    });
    test('11 noEvidence requires another usable source', () {
      final r = compose(
        input(ev: evidence(status: PlayEvidenceExplorerStatus.noEvidence)),
      );
      expect(r.status, PlayGuidedFollowUpsStatus.noFollowUps);
    });
    test('12 noEvidence with blueprint maps to clarifyEvidenceSource', () {
      final r = compose(
        input(
          bp: blueprint(items: 1),
          ev: evidence(status: PlayEvidenceExplorerStatus.noEvidence),
        ),
      );
      expect(
        r.followUps!.items.map((i) => i.kind),
        contains(PlayGuidedFollowUpKind.clarifyEvidenceSource),
      );
    });
    test('13 noEvidence with brief maps to clarifyEvidenceSource', () {
      final r = compose(
        input(
          db: brief(),
          ev: evidence(status: PlayEvidenceExplorerStatus.noEvidence),
        ),
      );
      expect(
        r.followUps!.items.map((i) => i.kind),
        contains(PlayGuidedFollowUpKind.clarifyEvidenceSource),
      );
    });
    test('14 unavailable and noEvidence use same evidence kind', () {
      final r = compose(
        input(
          bp: blueprint(items: 1),
          ev: evidence(status: PlayEvidenceExplorerStatus.noEvidence),
        ),
      );
      expect(
        r.followUps!.items.single.kind,
        PlayGuidedFollowUpKind.clarifyEvidenceSource,
      );
    });
    test('15 G5 and G7 merge triggers', () {
      final r = compose(
        input(
          db: brief(
            coverage: PlayDecisionBriefCoverage.unsupported,
            items: [briefItem(PlayDecisionBriefCoverage.unsupported)],
          ),
          ev: evidence(
            items: [
              evidenceItem(
                classification: PlayEvidenceClassification.unclassified,
              ),
            ],
          ),
        ),
      );
      expect(
        r.followUps!.items.single.triggers.length,
        greaterThanOrEqualTo(2),
      );
    });
    test('16 duplicate collapse is recorded', () {
      final r = compose(
        input(
          db: brief(
            coverage: PlayDecisionBriefCoverage.unsupported,
            items: [briefItem(PlayDecisionBriefCoverage.unsupported)],
          ),
        ),
      );
      expect(r.followUps!.duplicatesCollapsed, greaterThan(0));
    });
    test('17 priority order favors limitation context', () {
      final r = compose(
        input(
          bp: blueprint(
            limitations: const [
              PlayResponseLimitation(
                id: 'lim|1',
                code: 'insufficient_context',
                message: 'X',
              ),
            ],
          ),
          ev: evidence(
            items: [
              evidenceItem(availability: PlayEvidenceAvailability.unavailable),
            ],
          ),
        ),
      );
      expect(
        r.followUps!.items.first.kind,
        PlayGuidedFollowUpKind.provideEventContext,
      );
    });
    test('18 follow-ups cap at three', () {
      final r = compose(
        input(
          bp: blueprint(
            limitations: const [
              PlayResponseLimitation(
                id: 'a',
                code: 'insufficient_context',
                message: 'X',
              ),
              PlayResponseLimitation(
                id: 'b',
                code: 'timeline_unavailable',
                message: 'X',
              ),
              PlayResponseLimitation(
                id: 'c',
                code: 'insights_unavailable',
                message: 'X',
              ),
            ],
          ),
          ev: evidence(
            items: [
              evidenceItem(availability: PlayEvidenceAvailability.unavailable),
              evidenceItem(
                classification: PlayEvidenceClassification.unclassified,
              ),
            ],
          ),
          db: brief(coverage: PlayDecisionBriefCoverage.partiallySupported),
        ),
      );
      expect(r.followUps!.items.length, 3);
      expect(r.followUps!.limited, isTrue);
    });
    test(
      '19 exact catalog text for provide context',
      () => expect(
        PlayGuidedFollowUpCatalog.textOf(
          PlayGuidedFollowUpKind.provideEventContext,
        ),
        'Quais são o evento, a data e o cliente que devo considerar nesta consulta?',
      ),
    );
    test(
      '20 exact catalog text for timeline',
      () => expect(
        PlayGuidedFollowUpCatalog.textOf(
          PlayGuidedFollowUpKind.specifyTimelineScope,
        ),
        'Qual período, agenda ou marcos você quer que eu analise?',
      ),
    );
    test(
      '21 exact catalog text for modules',
      () => expect(
        PlayGuidedFollowUpCatalog.textOf(
          PlayGuidedFollowUpKind.chooseModulesToCompare,
        ),
        'Quais áreas ou módulos você quer comparar nesta consulta?',
      ),
    );
    test(
      '22 exact catalog text for evidence',
      () => expect(
        PlayGuidedFollowUpCatalog.textOf(
          PlayGuidedFollowUpKind.clarifyEvidenceSource,
        ),
        'Qual informação ou fonte está faltando para eu continuar com evidências?',
      ),
    );
    test(
      '23 exact catalog text for support',
      () => expect(
        PlayGuidedFollowUpCatalog.textOf(
          PlayGuidedFollowUpKind.requestSupportingInformation,
        ),
        'Quais informações adicionais posso usar para sustentar melhor esta análise?',
      ),
    );
    test(
      '24 exact catalog text for scope',
      () => expect(
        PlayGuidedFollowUpCatalog.textOf(
          PlayGuidedFollowUpKind.narrowDecisionScope,
        ),
        'Qual decisão ou parte do resumo você quer priorizar agora?',
      ),
    );
    test('25 capability disabled takes precedence', () {
      final r = compose(
        const PlayGuidedFollowUpsInput(messageId: 'p-1'),
        enabled: false,
      );
      expect(r.status, PlayGuidedFollowUpsStatus.capabilityDisabled);
    });
    test('26 empty input has unavailable prerequisites', () {
      expect(
        compose(const PlayGuidedFollowUpsInput(messageId: 'p-1')).status,
        PlayGuidedFollowUpsStatus.prerequisitesUnavailable,
      );
    });
    test('27 empty blueprint is not usable', () {
      expect(input(bp: blueprint()).hasUsableBlueprint, isFalse);
    });
    test('28 limitations make blueprint usable', () {
      expect(
        input(
          bp: blueprint(
            limitations: const [
              PlayResponseLimitation(
                id: 'lim|1',
                code: 'unknown',
                message: 'X',
              ),
            ],
          ),
        ).hasUsableBlueprint,
        isTrue,
      );
    });
    test(
      '29 items make blueprint usable',
      () => expect(input(bp: blueprint(items: 1)).hasUsableBlueprint, isTrue),
    );
    test(
      '30 evidence disabled is unusable',
      () => expect(
        input(
          ev: evidence(status: PlayEvidenceExplorerStatus.capabilityDisabled),
        ).hasUsableEvidence,
        isFalse,
      ),
    );
    test(
      '31 evidence fallback is unusable',
      () => expect(
        input(
          ev: evidence(status: PlayEvidenceExplorerStatus.internalFallback),
        ).hasUsableEvidence,
        isFalse,
      ),
    );
    test('32 available evidence needs bundle', () {
      const result = PlayEvidenceExplorerResult(
        status: PlayEvidenceExplorerStatus.available,
        observation: PlayEvidenceExplorerObservation(
          evidenceBundlesBuilt: 0,
          evidenceGroupsBuilt: 0,
          evidenceItemsBuilt: 0,
          duplicateEvidenceCollapsed: 0,
          linkIntentsEmitted: 0,
          unavailableSources: 0,
          evidenceFallbacks: 0,
        ),
      );
      expect(input(ev: result).hasUsableEvidence, isFalse);
    });
    test(
      '33 partial evidence with bundle is usable',
      () => expect(
        input(
          ev: evidence(status: PlayEvidenceExplorerStatus.partial),
        ).hasUsableEvidence,
        isTrue,
      ),
    );
    test(
      '34 noBrief without brief is unreadable',
      () => expect(
        input(
          db: brief(status: PlayDecisionBriefStatus.noBrief, present: false),
        ).hasReadableDecisionBrief,
        isFalse,
      ),
    );
    test(
      '35 noBrief with aligned brief is readable',
      () => expect(
        input(
          db: brief(status: PlayDecisionBriefStatus.noBrief),
        ).hasReadableDecisionBrief,
        isTrue,
      ),
    );
    test(
      '36 available without brief is unreadable',
      () => expect(
        input(db: brief(present: false)).hasReadableDecisionBrief,
        isFalse,
      ),
    );
    test(
      '37 partial with aligned brief is readable',
      () => expect(
        input(
          db: brief(status: PlayDecisionBriefStatus.partial),
        ).hasReadableDecisionBrief,
        isTrue,
      ),
    );
    test(
      '38 decision brief disabled is unreadable',
      () => expect(
        input(
          db: brief(status: PlayDecisionBriefStatus.capabilityDisabled),
        ).hasReadableDecisionBrief,
        isFalse,
      ),
    );
    test(
      '39 decision brief fallback is unreadable',
      () => expect(
        input(
          db: brief(status: PlayDecisionBriefStatus.internalFallback),
        ).hasReadableDecisionBrief,
        isFalse,
      ),
    );
    test('50 supported coverage suppresses only coverage triggers', () {
      final r = compose(
        input(
          bp: blueprint(
            limitations: const [
              PlayResponseLimitation(
                id: 'a',
                code: 'insufficient_context',
                message: 'X',
              ),
            ],
          ),
          ev: evidence(
            items: [
              evidenceItem(availability: PlayEvidenceAvailability.unavailable),
            ],
          ),
          db: brief(),
        ),
      );
      expect(
        r.followUps!.items.map((i) => i.kind),
        containsAll([
          PlayGuidedFollowUpKind.provideEventContext,
          PlayGuidedFollowUpKind.clarifyEvidenceSource,
        ]),
      );
      expect(
        r.followUps!.items.map((i) => i.kind),
        isNot(contains(PlayGuidedFollowUpKind.requestSupportingInformation)),
      );
    });
    test('51 supported coverage suppresses partial scope trigger', () {
      final r = compose(input(db: brief()));
      expect(r.status, PlayGuidedFollowUpsStatus.noFollowUps);
    });
    test('52 no link intent alone creates no follow-up', () {
      final r = compose(input(ev: evidence(items: [evidenceItem()])));
      expect(r.status, PlayGuidedFollowUpsStatus.noFollowUps);
    });
    test('53 engine exception becomes internal fallback', () {
      final r = compose(
        input(bp: blueprint(items: 1)),
        engine: _ThrowingEngine(),
      );
      expect(r.status, PlayGuidedFollowUpsStatus.internalFallback);
      expect(r.observation.guidedFollowUpFallbacks, 1);
    });
    test('56 result never alters upstream artifacts', () {
      final map = compose(input(bp: blueprint(items: 1))).toDeterministicMap();
      expect(map['altersReply'], isFalse);
      expect(map['altersBlueprint'], isFalse);
      expect(map['altersEvidence'], isFalse);
      expect(map['altersDecisionBrief'], isFalse);
    });
    test('57 generated id uses pgf hexadecimal format', () {
      final id = compose(
        input(
          bp: blueprint(
            limitations: const [
              PlayResponseLimitation(
                id: 'a',
                code: 'insufficient_context',
                message: 'X',
              ),
            ],
          ),
        ),
      ).followUps!.items.single.id;
      expect(id, matches(RegExp(r'^pgf\|[0-9a-f]{16}$')));
    });
    test('58 generated id is stable', () {
      final a = compose(input(bp: blueprint(items: 1))).followUps;
      final b = compose(input(bp: blueprint(items: 1))).followUps;
      expect(a!.id, b!.id);
    });
    test('59 generated id includes trigger material', () {
      final a = compose(
        input(
          bp: blueprint(
            limitations: const [
              PlayResponseLimitation(
                id: 'a',
                code: 'insufficient_context',
                message: 'X',
              ),
            ],
          ),
        ),
      ).followUps!.items.single.id;
      final b = compose(
        input(
          bp: blueprint(
            limitations: const [
              PlayResponseLimitation(
                id: 'b',
                code: 'timeline_unavailable',
                message: 'X',
              ),
            ],
          ),
        ),
      ).followUps!.items.single.id;
      expect(a, isNot(b));
    });
    test('61 mismatched evidence messageId fails whole composition', () {
      final r = compose(
        input(
          bp: blueprint(items: 1),
          ev: evidence(messageId: 'p-other'),
        ),
      );
      expect(r.status, PlayGuidedFollowUpsStatus.prerequisitesUnavailable);
      expect(r.followUps, isNull);
    });
    test('62 mismatched brief messageId fails whole composition', () {
      final r = compose(
        input(
          bp: blueprint(items: 1),
          db: brief(messageId: 'p-other'),
        ),
      );
      expect(r.status, PlayGuidedFollowUpsStatus.prerequisitesUnavailable);
    });
    test(
      '63 bilateral evidence correlation conflict fails whole composition',
      () {
        final r = compose(
          input(
            bp: blueprint(items: 1),
            ev: evidence(correlationId: 'other'),
          ),
        );
        expect(r.status, PlayGuidedFollowUpsStatus.prerequisitesUnavailable);
      },
    );
    test('64 bilateral brief correlation conflict fails whole composition', () {
      final r = compose(
        input(
          bp: blueprint(items: 1),
          db: brief(correlationId: 'other'),
        ),
      );
      expect(r.status, PlayGuidedFollowUpsStatus.prerequisitesUnavailable);
    });
    test('65 no input correlation does not conflict', () {
      final r = compose(
        input(
          bp: blueprint(items: 1),
          ev: evidence(correlationId: 'other'),
          correlationId: null,
        ),
      );
      expect(r.status, PlayGuidedFollowUpsStatus.noFollowUps);
    });
    test(
      '66 message content changes do not alter trigger copy or priority',
      () {
        final a = compose(
          input(
            bp: blueprint(
              limitations: const [
                PlayResponseLimitation(
                  id: 'lim|1',
                  code: 'insufficient_context',
                  message: 'FIRST SECRET',
                ),
              ],
            ),
          ),
        ).followUps!.items.single;
        final b = compose(
          input(
            bp: blueprint(
              limitations: const [
                PlayResponseLimitation(
                  id: 'lim|1',
                  code: 'insufficient_context',
                  message: 'SECOND SECRET',
                ),
              ],
            ),
          ),
        ).followUps!.items.single;
        expect(a.text, b.text);
        expect(a.priorityRank, b.priorityRank);
        expect(a.id, b.id);
      },
    );

    test('70 empty triggers are rejected', () {
      expect(
        () => PlayGuidedFollowUp(
          messageId: 'p-1',
          kind: PlayGuidedFollowUpKind.provideEventContext,
          triggers: const [],
          priorityRank: 1,
        ),
        throwsArgumentError,
      );
    });

    test('71 text is always derived from catalog', () {
      final item = PlayGuidedFollowUp(
        messageId: 'p-1',
        kind: PlayGuidedFollowUpKind.narrowDecisionScope,
        triggers: const [
          PlayGuidedFollowUpTrigger(
            source: PlayGuidedFollowUpTriggerSource.coverage,
            coverage: PlayDecisionBriefCoverage.partiallySupported,
            priorityRank: 7,
          ),
        ],
        priorityRank: 7,
      );
      expect(item.text, PlayGuidedFollowUpCatalog.textOf(item.kind));
      expect(
        item.text,
        'Qual decisão ou parte do resumo você quer priorizar agora?',
      );
    });

    test('72 factory source has no public text parameter', () {
      final source = File(
        'lib/features/assistant/domain/play_guided_follow_ups/play_guided_follow_up.dart',
      ).readAsStringSync();
      expect(source.contains('required String text'), isFalse);
      expect(source.contains('PlayGuidedFollowUpCatalog.textOf(kind)'), isTrue);
    });

    test('73 set rejects more than three items', () {
      PlayGuidedFollowUp item(PlayGuidedFollowUpKind kind, String code) =>
          PlayGuidedFollowUp(
            messageId: 'p-1',
            kind: kind,
            triggers: [
              PlayGuidedFollowUpTrigger(
                source: PlayGuidedFollowUpTriggerSource.limitation,
                code: code,
                priorityRank: 1,
              ),
            ],
            priorityRank: 1,
          );
      expect(
        () => PlayGuidedFollowUpsSet(
          id: 'pgfs|x',
          messageId: 'p-1',
          correlationId: null,
          items: [
            item(
              PlayGuidedFollowUpKind.provideEventContext,
              'insufficient_context',
            ),
            item(
              PlayGuidedFollowUpKind.specifyTimelineScope,
              'timeline_unavailable',
            ),
            item(
              PlayGuidedFollowUpKind.chooseModulesToCompare,
              'insights_unavailable',
            ),
            item(
              PlayGuidedFollowUpKind.clarifyEvidenceSource,
              'insufficient_context',
            ),
          ],
          duplicatesCollapsed: 0,
        ),
        throwsArgumentError,
      );
    });

    test('74 set rejects item messageId mismatch', () {
      final item = PlayGuidedFollowUp(
        messageId: 'p-other',
        kind: PlayGuidedFollowUpKind.provideEventContext,
        triggers: const [
          PlayGuidedFollowUpTrigger(
            source: PlayGuidedFollowUpTriggerSource.limitation,
            code: 'insufficient_context',
            priorityRank: 1,
          ),
        ],
        priorityRank: 1,
      );
      expect(
        () => PlayGuidedFollowUpsSet(
          id: 'pgfs|x',
          messageId: 'p-1',
          correlationId: null,
          items: [item],
          duplicatesCollapsed: 0,
        ),
        throwsArgumentError,
      );
    });

    test('75 set rejects duplicate item ids', () {
      final a = PlayGuidedFollowUp(
        messageId: 'p-1',
        kind: PlayGuidedFollowUpKind.provideEventContext,
        triggers: const [
          PlayGuidedFollowUpTrigger(
            source: PlayGuidedFollowUpTriggerSource.limitation,
            code: 'insufficient_context',
            priorityRank: 1,
          ),
        ],
        priorityRank: 1,
      );
      expect(
        () => PlayGuidedFollowUpsSet(
          id: 'pgfs|x',
          messageId: 'p-1',
          correlationId: null,
          items: [a, a],
          duplicatesCollapsed: 0,
        ),
        throwsArgumentError,
      );
    });

    test('76 set rejects negative duplicatesCollapsed', () {
      expect(
        () => PlayGuidedFollowUpsSet(
          id: 'pgfs|x',
          messageId: 'p-1',
          correlationId: null,
          items: const [],
          duplicatesCollapsed: -1,
        ),
        throwsArgumentError,
      );
    });
  });
}
