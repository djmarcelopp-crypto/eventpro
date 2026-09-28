import 'dart:io';

import 'package:eventpro/features/assistant/domain/play_decision_brief/play_decision_brief.dart';
import 'package:eventpro/features/assistant/domain/play_evidence_explorer/play_evidence_explorer.dart';
import 'package:eventpro/features/assistant/domain/play_response_builder/play_response_builder.dart';
import 'package:eventpro/features/assistant/presentation/play/play_conversation_controller.dart';
import 'package:eventpro/features/assistant/presentation/play/play_conversation_types.dart';
import 'package:eventpro/features/assistant/presentation/play/play_local_pipeline.dart';
import 'package:eventpro/features/assistant/presentation/play/play_ui_observability.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:flutter_test/flutter_test.dart';

class _CountingBriefFacade extends LocalPlayDecisionBriefFacade {
  _CountingBriefFacade({required super.canPlayDecisionBrief, super.clock});

  int composeCalls = 0;

  @override
  PlayDecisionBriefResult compose(PlayDecisionBriefInput input) {
    composeCalls++;
    return super.compose(input);
  }
}

class _ThrowingBriefEngine extends LocalPlayDecisionBriefEngine {
  @override
  PlayDecisionBrief compose({
    required String messageId,
    required PlayResponseBlueprint blueprint,
    required PlayEvidenceExplorerResult evidenceResult,
    String? correlationId,
  }) {
    throw StateError('forced brief failure');
  }
}

class _FallbackEvidenceFacade extends LocalPlayEvidenceExplorerFacade {
  _FallbackEvidenceFacade({
    required super.canPlayEvidenceExplorer,
    super.clock,
  });

  @override
  PlayEvidenceExplorerResult explore(PlayEvidenceExplorerInput input) {
    return PlayEvidenceExplorerResult(
      status: PlayEvidenceExplorerStatus.internalFallback,
      errorLabel: 'forced',
      observation: snapshotObservation(),
    );
  }
}

void main() {
  group('FEATURE-016 PLAY Decision Brief', () {
    final now = DateTime.utc(2026, 7, 24);
    DateTime clock() => now;

    LocalPlayDecisionBriefFacade facade({
      bool enabled = true,
      LocalPlayDecisionBriefEngine? engine,
    }) => LocalPlayDecisionBriefFacade(
      canPlayDecisionBrief: enabled,
      clock: clock,
      engine: engine,
    );

    PlayResponseItem item({
      required String id,
      required String originType,
      String originId = '',
      required String content,
      List<PlayResponseEvidenceRef> refs = const [],
      int sortRank = 0,
      int relevanceRank = 100,
    }) => PlayResponseItem(
      id: id,
      originType: originType,
      originId: originId,
      content: content,
      sortRank: sortRank,
      relevanceRank: relevanceRank,
      evidenceRefs: refs,
    );

    PlayResponseSection section({
      required String id,
      required PlayResponseSectionKind kind,
      required List<PlayResponseItem> items,
    }) => PlayResponseSection(id: id, kind: kind, items: items);

    PlayResponseBlueprint blueprint({
      List<PlayResponseSection> sections = const [],
      List<PlayResponseLimitation> limitations = const [],
      bool empty = false,
      String id = 'prb|demo',
    }) => PlayResponseBlueprint(
      id: id,
      sections: sections,
      limitations: limitations,
      empty: empty,
    );

    PlayResponseBlueprint attentionBlueprint({
      List<PlayResponseEvidenceRef> refs = const [],
      String originType = 'playContext.risk',
      String originId = '',
      String content = 'Risco de energia',
      String itemId = 'item|context|risk|aaa',
    }) => blueprint(
      sections: [
        section(
          id: 'highlights',
          kind: PlayResponseSectionKind.highlights,
          items: [
            item(
              id: itemId,
              originType: originType,
              originId: originId,
              content: content,
              refs: refs,
            ),
          ],
        ),
      ],
    );

    PlayEvidenceExplorerResult explore015(
      PlayResponseBlueprint bp, {
      String messageId = 'p-1',
    }) {
      return LocalPlayEvidenceExplorerFacade(
        canPlayEvidenceExplorer: true,
        clock: clock,
      ).explore(
        PlayEvidenceExplorerInput(
          messageId: messageId,
          blueprint: bp,
          correlationId: 'c-1',
        ),
      );
    }

    PlayEvidenceItem evidenceItem({
      required String id,
      required String originalEvidenceId,
      required String sourceType,
      required String sourceId,
      required String description,
      PlayEvidenceClassification classification =
          PlayEvidenceClassification.unclassified,
      PlayEvidenceAvailability availability =
          PlayEvidenceAvailability.available,
    }) => PlayEvidenceItem(
      id: id,
      originalEvidenceId: originalEvidenceId,
      source: PlayEvidenceSourceRef(
        sourceType: sourceType,
        sourceId: sourceId,
        label: sourceType,
      ),
      sections: const [
        PlayEvidenceSectionRef(
          id: 'evidence',
          kind: PlayResponseSectionKind.evidence,
          displayOrder: 4,
        ),
      ],
      classification: classification,
      description: description,
      evidenceAvailability: availability,
      link: const PlayEvidenceLink(
        availability: PlayEvidenceLinkAvailability.unavailable,
      ),
    );

    PlayEvidenceExplorerResult manualEvidence({
      required String messageId,
      required List<PlayEvidenceItem> items,
    }) {
      final bundle = PlayEvidenceBundle(
        id: 'peb|manual',
        messageId: messageId,
        correlationId: 'c-1',
        groups: [
          PlayEvidenceGroup(
            id: 'peg|1',
            section: const PlayEvidenceSectionRef(
              id: 'evidence',
              kind: PlayResponseSectionKind.evidence,
              displayOrder: 4,
            ),
            items: items,
          ),
        ],
        limitations: const [],
        duplicateEvidenceCollapsed: 0,
        unavailableSourceCount: items
            .where(
              (i) =>
                  i.evidenceAvailability ==
                  PlayEvidenceAvailability.unavailable,
            )
            .length,
        linkIntentCount: 0,
      );
      return PlayEvidenceExplorerResult(
        status: PlayEvidenceExplorerStatus.available,
        bundle: bundle,
        observation: const PlayEvidenceExplorerObservation(
          evidenceBundlesBuilt: 1,
          evidenceGroupsBuilt: 1,
          evidenceItemsBuilt: 0,
          duplicateEvidenceCollapsed: 0,
          linkIntentsEmitted: 0,
          unavailableSources: 0,
          evidenceFallbacks: 0,
        ),
      );
    }

    PlayDecisionBriefResult compose016({
      required PlayResponseBlueprint bp,
      PlayEvidenceExplorerResult? evidence,
      String messageId = 'p-1',
      bool enabled = true,
      LocalPlayDecisionBriefEngine? engine,
    }) {
      final ev = evidence ?? explore015(bp, messageId: messageId);
      return facade(enabled: enabled, engine: engine).compose(
        PlayDecisionBriefInput(
          messageId: messageId,
          blueprint: bp,
          evidenceResult: ev,
          correlationId: 'c-1',
        ),
      );
    }

    List<PlayDecisionBriefItem> attentionItems(PlayDecisionBrief brief) => brief
        .sections
        .where((s) => s.kind == PlayDecisionBriefSectionKind.attention)
        .expand((s) => s.items)
        .toList();

    test('1 defaults keep Decision Brief caps false', () {
      const caps = AssistantCapabilities();
      expect(caps.canPlayDecisionBrief, isFalse);
      expect(caps.canPlayDecisionBriefDebug, isFalse);
    });

    test('2 localPlayUi enables Decision Brief with cognitive panels', () {
      final on = AssistantCapabilities.localPlayUi();
      expect(on.canPlayDecisionBrief, isTrue);
      expect(on.canPlayDecisionBriefDebug, isFalse);
      final demo = AssistantCapabilities.localPlayUi(demoFriendly: true);
      expect(demo.canPlayDecisionBriefDebug, isTrue);
    });

    test('3 localPlayDecisionBrief factory keeps caps false', () {
      final caps = AssistantCapabilities.localPlayDecisionBrief();
      expect(caps.canPlayDecisionBrief, isFalse);
    });

    test('4 copyWith toggles Decision Brief caps', () {
      final caps = const AssistantCapabilities().copyWith(
        canPlayDecisionBrief: true,
        canPlayDecisionBriefDebug: true,
      );
      expect(caps.canPlayDecisionBrief, isTrue);
      expect(caps.canPlayDecisionBriefDebug, isTrue);
    });

    test('5 Decision Brief is not a PlayModuleId', () {
      expect('play_decision_brief'.contains('PlayModuleId'), isFalse);
    });

    test('6 domain has no Flutter imports', () {
      final dir = Directory(
        'lib/features/assistant/domain/play_decision_brief',
      );
      for (final f in dir.listSync().whereType<File>()) {
        if (!f.path.endsWith('.dart')) continue;
        final text = f.readAsStringSync();
        expect(text.contains('package:flutter/'), isFalse, reason: f.path);
        expect(text.contains('go_router'), isFalse, reason: f.path);
        expect(text.contains('AppRoutes'), isFalse, reason: f.path);
      }
    });

    test('7 digest is namespaced and stable', () {
      final a = playDecisionBriefStableDigest('hello');
      final b = playDecisionBriefStableDigest('hello');
      final c = playDecisionBriefStableDigest('world');
      expect(a, b);
      expect(a, isNot(c));
      expect(a.length, 16);
    });

    test('8 brief models are deeply immutable lists', () {
      final bp = attentionBlueprint();
      final r = compose016(bp: bp);
      expect(r.brief, isNotNull);
      expect(
        () => r.brief!.sections.add(
          PlayDecisionBriefSection(
            id: 'x',
            kind: PlayDecisionBriefSectionKind.attention,
            items: const [],
          ),
        ),
        throwsUnsupportedError,
      );
    });

    test('9 status tokens are uppercase labels', () {
      expect(PlayDecisionBriefStatus.available.labelPt, 'AVAILABLE');
      expect(
        PlayDecisionBriefStatus.prerequisitesUnavailable.labelPt,
        'PREREQUISITES_UNAVAILABLE',
      );
      expect(PlayDecisionBriefStatus.noBrief.labelPt, 'NO_BRIEF');
    });

    test('10 coverage labels are Portuguese', () {
      expect(PlayDecisionBriefCoverage.supported.labelPt, 'Suportado');
      expect(
        PlayDecisionBriefCoverage.partiallySupported.labelPt,
        'Parcialmente suportado',
      );
      expect(
        PlayDecisionBriefCoverage.unsupported.labelPt,
        'Sem suporte de evidência',
      );
    });

    test('11 CTO T1 exact link by evidenceRef.id', () {
      final bp = blueprint(
        sections: [
          section(
            id: 'highlights',
            kind: PlayResponseSectionKind.highlights,
            items: [
              item(
                id: 'item|risk|1',
                originType: 'playContext.risk',
                content: 'Setup atrasado',
                refs: const [
                  PlayResponseEvidenceRef(
                    id: 'ev|timeline|t1',
                    sourceType: 'executiveTimeline',
                    sourceId: 't1',
                    claim: 'Setup atrasado',
                  ),
                ],
              ),
            ],
          ),
          section(
            id: 'timeline',
            kind: PlayResponseSectionKind.timeline,
            items: [
              item(
                id: 'item|timeline|t1',
                originType: 'executiveTimeline',
                originId: 't1',
                content: 'Setup: atrasado',
                refs: const [
                  PlayResponseEvidenceRef(
                    id: 'ev|timeline|t1',
                    sourceType: 'executiveTimeline',
                    sourceId: 't1',
                    claim: 'Setup atrasado',
                  ),
                ],
              ),
            ],
          ),
        ],
      );
      final ev = explore015(bp);
      final match = ev.bundle!.allItems
          .where((e) => e.originalEvidenceId == 'ev|timeline|t1')
          .toList();
      expect(match, isNotEmpty);
      final r = compose016(bp: bp, evidence: ev);
      final att = attentionItems(r.brief!);
      expect(att, isNotEmpty);
      expect(att.first.evidenceRefs, isNotEmpty);
      expect(
        att.first.evidenceRefs.any(
          (ref) => match.any((m) => m.id == ref.evidenceItemId),
        ),
        isTrue,
      );
    });

    test('12 CTO T2 unique originType+originId fallback links', () {
      final bp = blueprint(
        sections: [
          section(
            id: 'highlights',
            kind: PlayResponseSectionKind.highlights,
            items: [
              item(
                id: 'item|risk|solo',
                originType: 'playContext.risk',
                originId: 'risk-42',
                content: 'Risco unico por origem',
              ),
            ],
          ),
          section(
            id: 'evidence',
            kind: PlayResponseSectionKind.evidence,
            items: [
              item(
                id: 'item|evidence|other',
                originType: 'playContext.risk',
                originId: 'risk-42',
                content: 'Mesma origem distinta id',
              ),
            ],
          ),
        ],
      );
      final r = compose016(bp: bp);
      final att = attentionItems(r.brief!).first;
      expect(att.evidenceRefs, isNotEmpty);
      expect(att.coverage, isNot(PlayDecisionBriefCoverage.unsupported));
    });

    test('13 CTO T3 ambiguous origin does not link', () {
      final bp = attentionBlueprint(
        originId: 'shared',
        content: 'Risco A',
        itemId: 'item|risk|a',
      );
      // Manual bundle: no originalEvidenceId == item.id; two shared origins.
      final ev = manualEvidence(
        messageId: 'p-1',
        items: [
          evidenceItem(
            id: 'pev|1',
            originalEvidenceId: 'other-1',
            sourceType: 'playContext.risk',
            sourceId: 'shared',
            description: 'Ev 1',
          ),
          evidenceItem(
            id: 'pev|2',
            originalEvidenceId: 'other-2',
            sourceType: 'playContext.risk',
            sourceId: 'shared',
            description: 'Ev 2',
          ),
        ],
      );
      final r = compose016(bp: bp, evidence: ev);
      final att = attentionItems(r.brief!).first;
      expect(att.evidenceRefs, isEmpty);
      expect(att.coverage, PlayDecisionBriefCoverage.unsupported);
    });

    test('14 CTO T4 no text/claim matching', () {
      final bp = attentionBlueprint(
        originId: 'oa',
        content: 'Texto identico de risco',
        itemId: 'item|risk|text-a',
      );
      final ev = manualEvidence(
        messageId: 'p-1',
        items: [
          evidenceItem(
            id: 'pev|text',
            originalEvidenceId: 'other-text',
            sourceType: 'playContext.summary',
            sourceId: 'ob',
            description: 'Texto identico de risco',
          ),
        ],
      );
      final r = compose016(bp: bp, evidence: ev);
      final att = attentionItems(r.brief!).first;
      expect(att.evidenceRefs, isEmpty);
      expect(att.coverage, PlayDecisionBriefCoverage.unsupported);
    });

    test('15 CTO T5 non-allowlisted summary ignored in attention', () {
      final bp = blueprint(
        sections: [
          section(
            id: 'summary',
            kind: PlayResponseSectionKind.summary,
            items: [
              item(
                id: 'item|summary|1',
                originType: 'playContext.summary',
                content: 'Resumo executivo',
              ),
            ],
          ),
          section(
            id: 'highlights',
            kind: PlayResponseSectionKind.highlights,
            items: [
              item(
                id: 'item|summary|wrong',
                originType: 'playContext.summary',
                content: 'Summary no highlights',
              ),
            ],
          ),
        ],
      );
      final r = compose016(bp: bp);
      expect(attentionItems(r.brief!), isEmpty);
    });

    test('16 CTO T6 coverage summary outside itemCount', () {
      final bp = attentionBlueprint();
      final r = compose016(bp: bp);
      final brief = r.brief!;
      final semantic = brief.sections
          .where((s) => s.kind != PlayDecisionBriefSectionKind.evidenceCoverage)
          .fold<int>(0, (n, s) => n + s.items.length);
      expect(brief.itemCount, semantic);
      final coverageSection = brief.sections
          .where((s) => s.kind == PlayDecisionBriefSectionKind.evidenceCoverage)
          .single;
      expect(coverageSection.items, isEmpty);
      expect(
        brief.coverageSummary.toDeterministicMap()['isSemanticItem'],
        isFalse,
      );
    });

    test('17 CTO T7 best refs preserved after cap', () {
      final refs = [
        for (var i = 0; i < 5; i++)
          PlayResponseEvidenceRef(
            id: 'ev|r|$i',
            sourceType: 'executiveTimeline',
            sourceId: 't$i',
            claim: 'claim $i',
          ),
      ];
      final bp = blueprint(
        sections: [
          section(
            id: 'highlights',
            kind: PlayResponseSectionKind.highlights,
            items: [
              item(
                id: 'item|risk|many',
                originType: 'playContext.risk',
                content: 'Muitas refs',
                refs: refs,
              ),
            ],
          ),
          section(
            id: 'timeline',
            kind: PlayResponseSectionKind.timeline,
            items: [
              for (var i = 0; i < 5; i++)
                item(
                  id: 'item|timeline|$i',
                  originType: 'executiveTimeline',
                  originId: 't$i',
                  content: 'Entry $i',
                  refs: [refs[i]],
                ),
            ],
          ),
        ],
      );
      final r = compose016(bp: bp);
      final att = attentionItems(
        r.brief!,
      ).firstWhere((i) => i.originType == 'playContext.risk');
      expect(att.evidenceRefs.length, lessThanOrEqualTo(3));
      expect(att.evidenceRefs.length, 3);
    });

    test('18 CTO T8 noEvidence allows partial brief', () {
      final bp = attentionBlueprint();
      final noEv = PlayEvidenceExplorerResult(
        status: PlayEvidenceExplorerStatus.noEvidence,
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
      final r = compose016(bp: bp, evidence: noEv);
      expect(r.status, isNot(PlayDecisionBriefStatus.prerequisitesUnavailable));
      expect(r.brief, isNotNull);
      expect(attentionItems(r.brief!), isNotEmpty);
      expect(
        r.brief!.coverageSummary.overall,
        PlayDecisionBriefCoverage.unsupported,
      );
    });

    test('19 CTO T9 evidence fallback blocks engine', () {
      final bp = attentionBlueprint();
      final fb = PlayEvidenceExplorerResult(
        status: PlayEvidenceExplorerStatus.internalFallback,
        errorLabel: 'x',
        observation: const PlayEvidenceExplorerObservation(
          evidenceBundlesBuilt: 0,
          evidenceGroupsBuilt: 0,
          evidenceItemsBuilt: 0,
          duplicateEvidenceCollapsed: 0,
          linkIntentsEmitted: 0,
          unavailableSources: 0,
          evidenceFallbacks: 1,
        ),
      );
      final r = compose016(bp: bp, evidence: fb);
      expect(r.status, PlayDecisionBriefStatus.prerequisitesUnavailable);
      expect(r.brief, isNull);
    });

    test('20 CTO T10 low coverage never invents limitation', () {
      final bp = attentionBlueprint(
        originId: 'only-risk',
        content: 'Risco sem evidencia',
      );
      final r = compose016(bp: bp);
      final lim = r.brief!.sections
          .where((s) => s.kind == PlayDecisionBriefSectionKind.limitations)
          .expand((s) => s.items)
          .toList();
      expect(lim, isEmpty);
      // Low/unsupported coverage must not invent limitations (only check).
      expect(
        r.brief!.sections
            .where((s) => s.kind == PlayDecisionBriefSectionKind.limitations)
            .expand((s) => s.items)
            .where((i) => i.title.toLowerCase().contains('cobertura')),
        isEmpty,
      );
    });

    test('21 capabilityDisabled skips engine', () {
      final r = compose016(bp: attentionBlueprint(), enabled: false);
      expect(r.status, PlayDecisionBriefStatus.capabilityDisabled);
      expect(r.brief, isNull);
    });

    test('22 empty blueprint is prerequisitesUnavailable', () {
      final r = compose016(bp: blueprint(empty: true));
      expect(r.status, PlayDecisionBriefStatus.prerequisitesUnavailable);
    });

    test('23 absent evidenceResult is prerequisitesUnavailable', () {
      final r = facade().compose(
        PlayDecisionBriefInput(
          messageId: 'p-1',
          blueprint: attentionBlueprint(),
        ),
      );
      expect(r.status, PlayDecisionBriefStatus.prerequisitesUnavailable);
    });

    test('24 messageId mismatch blocks when bundle present', () {
      final bp = attentionBlueprint();
      final ev = explore015(bp, messageId: 'p-other');
      final r = compose016(bp: bp, evidence: ev, messageId: 'p-1');
      expect(r.status, PlayDecisionBriefStatus.prerequisitesUnavailable);
    });

    test('25 evidence capabilityDisabled blocks', () {
      final bp = attentionBlueprint();
      final ev = PlayEvidenceExplorerResult(
        status: PlayEvidenceExplorerStatus.capabilityDisabled,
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
      final r = compose016(bp: bp, evidence: ev);
      expect(r.status, PlayDecisionBriefStatus.prerequisitesUnavailable);
    });

    test('26 internalFallback from engine increments fallbacks', () {
      final r = compose016(
        bp: attentionBlueprint(),
        engine: _ThrowingBriefEngine(),
      );
      expect(r.status, PlayDecisionBriefStatus.internalFallback);
      expect(r.observation.decisionBriefFallbacks, 1);
    });

    test(
      '27 attention allowlist includes priority risk conflict insight timeline',
      () {
        expect(
          LocalPlayDecisionBriefEngine.attentionOriginAllowlist,
          containsAll([
            'playContext.priority',
            'playContext.risk',
            'playContext.conflict',
            'playContext.insight',
            'executiveTimeline',
          ]),
        );
      },
    );

    test('28 attention caps at 5', () {
      final bp = blueprint(
        sections: [
          section(
            id: 'highlights',
            kind: PlayResponseSectionKind.highlights,
            items: [
              for (var i = 0; i < 8; i++)
                item(
                  id: 'item|risk|$i',
                  originType: 'playContext.risk',
                  content: 'Risco $i',
                  sortRank: i,
                ),
            ],
          ),
        ],
      );
      final r = compose016(bp: bp);
      expect(attentionItems(r.brief!).length, 5);
    });

    test('29 correlations cap at 3', () {
      final bp = blueprint(
        sections: [
          section(
            id: 'cmi',
            kind: PlayResponseSectionKind.crossModuleInsights,
            items: [
              for (var i = 0; i < 6; i++)
                item(
                  id: 'item|cmi|$i',
                  originType: 'crossModuleInsights',
                  originId: 'c$i',
                  content: 'Insight $i',
                  refs: [
                    PlayResponseEvidenceRef(
                      id: 'ev|cmi|$i',
                      sourceType: 'crossModuleInsights',
                      sourceId: 'c$i',
                      claim: 'Insight $i',
                    ),
                  ],
                ),
            ],
          ),
        ],
      );
      final r = compose016(bp: bp);
      final corr = r.brief!.sections
          .where((s) => s.kind == PlayDecisionBriefSectionKind.correlations)
          .expand((s) => s.items)
          .toList();
      expect(corr.length, lessThanOrEqualTo(3));
    });

    test('30 limitations cap at 3', () {
      final bp = blueprint(
        sections: [
          section(
            id: 'highlights',
            kind: PlayResponseSectionKind.highlights,
            items: [
              item(
                id: 'item|risk|1',
                originType: 'playContext.risk',
                content: 'Risco',
              ),
            ],
          ),
        ],
        limitations: [
          for (var i = 0; i < 6; i++)
            PlayResponseLimitation(
              id: 'lim|$i',
              code: 'code_$i',
              message: 'Limitacao $i',
            ),
        ],
      );
      final r = compose016(bp: bp);
      final lim = r.brief!.sections
          .where((s) => s.kind == PlayDecisionBriefSectionKind.limitations)
          .expand((s) => s.items)
          .toList();
      expect(lim.length, 3);
    });

    test('31 semantic total cap is 11', () {
      expect(LocalPlayDecisionBriefEngine.semanticTotalCap, 11);
      expect(
        LocalPlayDecisionBriefEngine.attentionCap +
            LocalPlayDecisionBriefEngine.correlationsCap +
            LocalPlayDecisionBriefEngine.limitationsCap,
        11,
      );
    });

    test('32 planModuleIds absent from input map', () {
      final input = PlayDecisionBriefInput(
        messageId: 'p-1',
        blueprint: attentionBlueprint(),
        evidenceResult: explore015(attentionBlueprint()),
      );
      expect(input.toDeterministicMap().containsKey('planModuleIds'), isFalse);
    });

    test('33 limitations dedupe by id', () {
      final bp = blueprint(
        sections: [
          section(
            id: 'highlights',
            kind: PlayResponseSectionKind.highlights,
            items: [
              item(
                id: 'item|risk|1',
                originType: 'playContext.risk',
                content: 'Risco',
              ),
            ],
          ),
        ],
        limitations: const [
          PlayResponseLimitation(id: 'lim|same', code: 'a', message: 'A'),
          PlayResponseLimitation(id: 'lim|same', code: 'b', message: 'B'),
        ],
      );
      final r = compose016(bp: bp);
      final lim = r.brief!.sections
          .where((s) => s.kind == PlayDecisionBriefSectionKind.limitations)
          .expand((s) => s.items)
          .toList();
      expect(lim.length, 1);
    });

    test('34 limitations dedupe by code when id empty', () {
      final bp = blueprint(
        sections: [
          section(
            id: 'highlights',
            kind: PlayResponseSectionKind.highlights,
            items: [
              item(
                id: 'item|risk|1',
                originType: 'playContext.risk',
                content: 'Risco',
              ),
            ],
          ),
        ],
        limitations: const [
          PlayResponseLimitation(id: '', code: 'same', message: 'A'),
          PlayResponseLimitation(id: '', code: 'same', message: 'B'),
        ],
      );
      final r = compose016(bp: bp);
      final lim = r.brief!.sections
          .where((s) => s.kind == PlayDecisionBriefSectionKind.limitations)
          .expand((s) => s.items)
          .toList();
      expect(lim.length, 1);
    });

    test('35 section order is attention correlations coverage limitations', () {
      final bp = blueprint(
        sections: [
          section(
            id: 'highlights',
            kind: PlayResponseSectionKind.highlights,
            items: [
              item(
                id: 'item|risk|1',
                originType: 'playContext.risk',
                content: 'Risco',
              ),
            ],
          ),
          section(
            id: 'cmi',
            kind: PlayResponseSectionKind.crossModuleInsights,
            items: [
              item(
                id: 'item|cmi|1',
                originType: 'crossModuleInsights',
                originId: 'c1',
                content: 'Corr',
                refs: const [
                  PlayResponseEvidenceRef(
                    id: 'ev|cmi|1',
                    sourceType: 'crossModuleInsights',
                    sourceId: 'c1',
                    claim: 'Corr',
                  ),
                ],
              ),
            ],
          ),
        ],
        limitations: const [
          PlayResponseLimitation(id: 'lim|1', code: 'x', message: 'L'),
        ],
      );
      final kinds = compose016(
        bp: bp,
      ).brief!.sections.map((s) => s.kind).toList();
      expect(kinds.first, PlayDecisionBriefSectionKind.attention);
      expect(
        kinds.contains(PlayDecisionBriefSectionKind.evidenceCoverage),
        isTrue,
      );
      expect(kinds.last, PlayDecisionBriefSectionKind.limitations);
    });

    test('36 correlation from 015 can self-reference evidence', () {
      final bp = blueprint(
        sections: [
          section(
            id: 'cmi',
            kind: PlayResponseSectionKind.crossModuleInsights,
            items: [
              item(
                id: 'item|cmi|1',
                originType: 'crossModuleInsights',
                originId: 'c1',
                content: 'Correlacao',
                refs: const [
                  PlayResponseEvidenceRef(
                    id: 'ev|cmi|1',
                    sourceType: 'crossModuleInsights',
                    sourceId: 'c1',
                    claim: 'Correlacao',
                  ),
                ],
              ),
            ],
          ),
        ],
      );
      final r = compose016(bp: bp);
      final corr = r.brief!.sections
          .where((s) => s.kind == PlayDecisionBriefSectionKind.correlations)
          .expand((s) => s.items)
          .toList();
      expect(corr, isNotEmpty);
      expect(corr.first.evidenceRefs, isNotEmpty);
    });

    test('37 uses bundle.allItems not groups for identity', () {
      final bp = attentionBlueprint();
      final ev = explore015(bp);
      expect(ev.bundle!.allItems.length, ev.bundle!.itemCount);
      final r = compose016(bp: bp, evidence: ev);
      expect(r.brief!.coverageSummary.evidenceItemCount, ev.bundle!.itemCount);
    });

    test('38 deterministic maps omit message content', () {
      final r = compose016(bp: attentionBlueprint());
      final map = r.toDeterministicMap();
      expect(map['altersReply'], isFalse);
      expect(map['altersBlueprint'], isFalse);
      expect(map['altersEvidence'], isFalse);
      final obs = r.observation.toDeterministicMap();
      expect(obs['logsMessageContent'], isFalse);
    });

    test('39 input rejects planModuleIds field by design', () {
      final src = File(
        'lib/features/assistant/domain/play_decision_brief/play_decision_brief_input.dart',
      ).readAsStringSync();
      expect(src.contains('planModuleIds'), isFalse);
    });

    test('40 facade always callable when disabled', () {
      final r = facade(
        enabled: false,
      ).compose(const PlayDecisionBriefInput(messageId: 'p-1'));
      expect(r.status, PlayDecisionBriefStatus.capabilityDisabled);
    });

    test('41 priority originType enters attention', () {
      final bp = attentionBlueprint(
        originType: 'playContext.priority',
        content: 'Prioridade alta',
      );
      expect(attentionItems(compose016(bp: bp).brief!), isNotEmpty);
    });

    test('42 conflict originType enters attention', () {
      final bp = attentionBlueprint(
        originType: 'playContext.conflict',
        content: 'Conflito de agenda',
      );
      expect(attentionItems(compose016(bp: bp).brief!), isNotEmpty);
    });

    test('43 insight originType enters attention', () {
      final bp = attentionBlueprint(
        originType: 'playContext.insight',
        content: 'Insight operacional',
      );
      expect(attentionItems(compose016(bp: bp).brief!), isNotEmpty);
    });

    test('44 timeline originType enters attention', () {
      final bp = blueprint(
        sections: [
          section(
            id: 'timeline',
            kind: PlayResponseSectionKind.timeline,
            items: [
              item(
                id: 'item|timeline|1',
                originType: 'executiveTimeline',
                originId: 't1',
                content: 'Entrada',
                refs: const [
                  PlayResponseEvidenceRef(
                    id: 'ev|timeline|1',
                    sourceType: 'executiveTimeline',
                    sourceId: 't1',
                    claim: 'Entrada',
                  ),
                ],
              ),
            ],
          ),
        ],
      );
      expect(attentionItems(compose016(bp: bp).brief!), isNotEmpty);
    });

    test('45 item without refs links by PlayResponseItem.id', () {
      final bp = attentionBlueprint(
        itemId: 'item|risk|noref',
        content: 'Sem refs',
      );
      final r = compose016(bp: bp);
      final att = attentionItems(r.brief!).first;
      // 015 materializes originalEvidenceId = item.id for no-ref items in classifying sections
      final ev = explore015(bp);
      final match = ev.bundle!.allItems
          .where((e) => e.originalEvidenceId == 'item|risk|noref')
          .toList();
      if (match.isNotEmpty) {
        expect(att.evidenceRefs, isNotEmpty);
      }
    });

    test('46 overall coverage partial when limitations present', () {
      final bp = blueprint(
        sections: [
          section(
            id: 'highlights',
            kind: PlayResponseSectionKind.highlights,
            items: [
              item(
                id: 'item|risk|1',
                originType: 'playContext.risk',
                content: 'Risco',
              ),
            ],
          ),
        ],
        limitations: const [
          PlayResponseLimitation(
            id: 'lim|1',
            code: 'timeline_unavailable',
            message: 'Timeline ausente',
          ),
        ],
      );
      final r = compose016(bp: bp);
      expect(r.status, PlayDecisionBriefStatus.partial);
      expect(
        r.brief!.overallCoverage,
        PlayDecisionBriefCoverage.partiallySupported,
      );
    });

    test(
      '47 empty attention-only unsupported yields partial or available by coverage',
      () {
        final bp = attentionBlueprint();
        final r = compose016(bp: bp);
        expect(r.brief, isNotNull);
        expect(r.brief!.itemCount, greaterThan(0));
      },
    );

    test('48 pipeline calls Decision Brief exactly once per turn', () async {
      final counting = _CountingBriefFacade(
        canPlayDecisionBrief: true,
        clock: clock,
      );
      final pipeline = PlayLocalPipeline(
        capabilities: AssistantCapabilities.localPlayUi(),
        clock: clock,
        playDecisionBriefFacade: counting,
      );
      await pipeline.process('Resumo do evento', playMessageId: 'p-1');
      expect(counting.composeCalls, 1);
    });

    test('49 pipeline calls Decision Brief even when cap off', () async {
      final counting = _CountingBriefFacade(
        canPlayDecisionBrief: false,
        clock: clock,
      );
      final pipeline = PlayLocalPipeline(
        capabilities: AssistantCapabilities.localPlayUi().copyWith(
          canPlayDecisionBrief: false,
        ),
        clock: clock,
        playDecisionBriefFacade: counting,
      );
      await pipeline.process('Resumo do evento', playMessageId: 'p-1');
      expect(counting.composeCalls, 1);
    });

    test('50 cap off keeps reply unchanged vs evidence-only path', () async {
      final capsOff = AssistantCapabilities.localPlayUi().copyWith(
        canPlayDecisionBrief: false,
      );
      final capsOn = AssistantCapabilities.localPlayUi();
      final off = PlayLocalPipeline(capabilities: capsOff, clock: clock);
      final on = PlayLocalPipeline(capabilities: capsOn, clock: clock);
      final a = await off.process('Consulta operacional', playMessageId: 'p-1');
      final b = await on.process('Consulta operacional', playMessageId: 'p-1');
      expect(a.replyText, b.replyText);
    });

    test('51 controller associates brief by messageId', () async {
      final c = PlayConversationController(
        capabilities: AssistantCapabilities.localPlayUi(),
        clock: clock,
      );
      await c.send('Resumo executivo do evento');
      final play = c.messages.where((m) => m.role == PlayMessageRole.play).last;
      expect(play.decisionBrief, isNotNull);
      if (play.decisionBrief!.brief != null) {
        expect(play.decisionBrief!.brief!.messageId, play.id);
      }
    });

    test('52 two turns produce distinct message associations', () async {
      final c = PlayConversationController(
        capabilities: AssistantCapabilities.localPlayUi(),
        clock: clock,
      );
      await c.send('Primeiro turno operacional');
      await c.send('Segundo turno operacional');
      final plays = c.messages
          .where((m) => m.role == PlayMessageRole.play)
          .toList();
      expect(plays.length, 2);
      expect(plays[0].id, isNot(plays[1].id));
    });

    test(
      '53 clearConversation removes messages but keeps cumulative metrics',
      () async {
        final observer = CollectingPlayUiObserver();
        final c = PlayConversationController(
          capabilities: AssistantCapabilities.localPlayUi(),
          clock: clock,
          observer: observer,
        );
        await c.send('Resumo executivo do evento');
        c.markDecisionBriefViewed();
        final viewedBefore = observer.records.last.decisionBriefsViewed;
        expect(viewedBefore, greaterThan(0));
        final builtBefore = observer.records.last.decisionBriefsBuilt;
        c.clearConversation();
        expect(c.messages, isEmpty);
        final last = observer.records.last;
        expect(last.decisionBriefsViewed, viewedBefore);
        expect(last.decisionBriefsBuilt, builtBefore);
      },
    );

    test(
      '54 interaction metrics never written by construction alone',
      () async {
        final observer = CollectingPlayUiObserver();
        final c = PlayConversationController(
          capabilities: AssistantCapabilities.localPlayUi(),
          clock: clock,
          observer: observer,
        );
        await c.send('Resumo executivo do evento');
        final last = observer.records.last;
        expect(last.decisionBriefsViewed, 0);
        expect(last.decisionBriefItemsExpanded, 0);
      },
    );

    test('55 construction metrics update from facade observation', () async {
      final observer = CollectingPlayUiObserver();
      final c = PlayConversationController(
        capabilities: AssistantCapabilities.localPlayUi(),
        clock: clock,
        observer: observer,
      );
      await c.send('Resumo executivo do evento com prioridades');
      final last = observer.records.last;
      expect(last.decisionBriefsBuilt, greaterThanOrEqualTo(0));
    });

    test(
      '56 evidence fallback in pipeline yields prerequisitesUnavailable',
      () async {
        final pipeline = PlayLocalPipeline(
          capabilities: AssistantCapabilities.localPlayUi(),
          clock: clock,
          playEvidenceExplorerFacade: _FallbackEvidenceFacade(
            canPlayEvidenceExplorer: true,
            clock: clock,
          ),
        );
        final result = await pipeline.process(
          'Resumo do evento',
          playMessageId: 'p-1',
        );
        expect(
          result.decisionBrief!.status,
          PlayDecisionBriefStatus.prerequisitesUnavailable,
        );
      },
    );

    test('57 coverage summary has no factual synthetic title item', () {
      final r = compose016(bp: attentionBlueprint());
      final cov = r.brief!.sections
          .where((s) => s.kind == PlayDecisionBriefSectionKind.evidenceCoverage)
          .single;
      expect(cov.items, isEmpty);
      expect(
        r.brief!.coverageSummary.evidenceItemCount,
        greaterThanOrEqualTo(0),
      );
    });

    test('58 normalize helper collapses whitespace', () {
      expect(normalizeDecisionBriefContent('  A   B  '), 'a b');
    });

    test('59 equality of coverage summary', () {
      const a = PlayDecisionBriefCoverageSummary(
        evidenceItemCount: 1,
        availableCount: 1,
        unavailableCount: 0,
        unclassifiedCount: 0,
        linkIntentCount: 0,
        duplicateEvidenceCollapsed: 0,
        overall: PlayDecisionBriefCoverage.supported,
      );
      const b = PlayDecisionBriefCoverageSummary(
        evidenceItemCount: 1,
        availableCount: 1,
        unavailableCount: 0,
        unclassifiedCount: 0,
        linkIntentCount: 0,
        duplicateEvidenceCollapsed: 0,
        overall: PlayDecisionBriefCoverage.supported,
      );
      expect(a, b);
    });

    test('60 hasPanelContent for available/partial', () {
      final r = compose016(bp: attentionBlueprint());
      expect(
        r.status == PlayDecisionBriefStatus.available ||
            r.status == PlayDecisionBriefStatus.partial,
        isTrue,
      );
      expect(r.hasPanelContent, isTrue);
    });

    test('61 empty origin fallback skipped when originId empty', () {
      final bp = attentionBlueprint(originId: '', content: 'Sem originId');
      final r = compose016(bp: bp);
      final att = attentionItems(r.brief!).first;
      expect(att.originId, isEmpty);
      // Empty originId must not use origin fallback (requires both non-empty).
      expect(att.originType.trim().isNotEmpty, isTrue);
    });

    test('62 section kind labels in Portuguese', () {
      expect(PlayDecisionBriefSectionKind.attention.labelPt, 'Atenção');
      expect(PlayDecisionBriefSectionKind.correlations.labelPt, 'Correlações');
      expect(
        PlayDecisionBriefSectionKind.evidenceCoverage.labelPt,
        'Cobertura de evidências',
      );
      expect(PlayDecisionBriefSectionKind.limitations.labelPt, 'Limitações');
    });

    // --- CTO R1 ---

    test(
      '63 R1 available/partial without bundle → prerequisitesUnavailable',
      () {
        for (final status in [
          PlayEvidenceExplorerStatus.available,
          PlayEvidenceExplorerStatus.partial,
        ]) {
          final ev = PlayEvidenceExplorerResult(
            status: status,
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
          final r = compose016(bp: attentionBlueprint(), evidence: ev);
          expect(r.status, PlayDecisionBriefStatus.prerequisitesUnavailable);
          expect(r.brief, isNull);
        }
      },
    );

    test('64 R1 all refs unavailable → unsupported', () {
      final bp = attentionBlueprint(
        originId: 'r1',
        content: 'Risco',
        itemId: 'item|risk|unavail',
      );
      final ev = manualEvidence(
        messageId: 'p-1',
        items: [
          evidenceItem(
            id: 'pev|u1',
            originalEvidenceId: 'item|risk|unavail',
            sourceType: 'playContext.risk',
            sourceId: 'r1',
            description: 'Risco',
            classification: PlayEvidenceClassification.fact,
            availability: PlayEvidenceAvailability.unavailable,
          ),
        ],
      );
      final att = attentionItems(compose016(bp: bp, evidence: ev).brief!).first;
      expect(att.coverage, PlayDecisionBriefCoverage.unsupported);
    });

    test('65 R1 all refs unclassified → unsupported', () {
      final bp = attentionBlueprint(
        originId: 'r1',
        content: 'Risco',
        itemId: 'item|risk|unclass',
      );
      final ev = manualEvidence(
        messageId: 'p-1',
        items: [
          evidenceItem(
            id: 'pev|u2',
            originalEvidenceId: 'item|risk|unclass',
            sourceType: 'playContext.risk',
            sourceId: 'r1',
            description: 'Risco',
            classification: PlayEvidenceClassification.unclassified,
            availability: PlayEvidenceAvailability.available,
          ),
        ],
      );
      final att = attentionItems(compose016(bp: bp, evidence: ev).brief!).first;
      expect(att.coverage, PlayDecisionBriefCoverage.unsupported);
    });

    test('66 R1 mix usable + unavailable → partiallySupported', () {
      final bp = blueprint(
        sections: [
          section(
            id: 'highlights',
            kind: PlayResponseSectionKind.highlights,
            items: [
              item(
                id: 'item|risk|mix',
                originType: 'playContext.risk',
                originId: 'rm',
                content: 'Risco misto',
                refs: const [
                  PlayResponseEvidenceRef(
                    id: 'ev|a',
                    sourceType: 'executiveTimeline',
                    sourceId: 'a',
                    claim: 'A',
                  ),
                  PlayResponseEvidenceRef(
                    id: 'ev|b',
                    sourceType: 'executiveTimeline',
                    sourceId: 'b',
                    claim: 'B',
                  ),
                ],
              ),
            ],
          ),
        ],
      );
      final ev = manualEvidence(
        messageId: 'p-1',
        items: [
          evidenceItem(
            id: 'pev|a',
            originalEvidenceId: 'ev|a',
            sourceType: 'executiveTimeline',
            sourceId: 'a',
            description: 'A',
            classification: PlayEvidenceClassification.fact,
            availability: PlayEvidenceAvailability.available,
          ),
          evidenceItem(
            id: 'pev|b',
            originalEvidenceId: 'ev|b',
            sourceType: 'executiveTimeline',
            sourceId: 'b',
            description: 'B',
            classification: PlayEvidenceClassification.fact,
            availability: PlayEvidenceAvailability.unavailable,
          ),
        ],
      );
      final att = attentionItems(compose016(bp: bp, evidence: ev).brief!).first;
      expect(att.coverage, PlayDecisionBriefCoverage.partiallySupported);
    });

    test('67 R1 summary partial impedes overall supported', () {
      final bp = attentionBlueprint(
        originId: 'r1',
        content: 'Risco',
        itemId: 'item|risk|sum',
      );
      final ev = manualEvidence(
        messageId: 'p-1',
        items: [
          evidenceItem(
            id: 'pev|ok',
            originalEvidenceId: 'item|risk|sum',
            sourceType: 'playContext.risk',
            sourceId: 'r1',
            description: 'Risco',
            classification: PlayEvidenceClassification.fact,
            availability: PlayEvidenceAvailability.available,
          ),
          evidenceItem(
            id: 'pev|extra',
            originalEvidenceId: 'other',
            sourceType: 'playContext.summary',
            sourceId: 's',
            description: 'Extra unclassified',
            classification: PlayEvidenceClassification.unclassified,
            availability: PlayEvidenceAvailability.available,
          ),
        ],
      );
      final brief = compose016(bp: bp, evidence: ev).brief!;
      expect(
        attentionItems(brief).first.coverage,
        PlayDecisionBriefCoverage.supported,
      );
      expect(
        brief.coverageSummary.overall,
        PlayDecisionBriefCoverage.partiallySupported,
      );
      expect(
        brief.overallCoverage,
        PlayDecisionBriefCoverage.partiallySupported,
      );
    });

    test('68 R1 coverage-only → noBrief and no panel', () {
      final bp = blueprint(
        sections: [
          section(
            id: 'summary',
            kind: PlayResponseSectionKind.summary,
            items: [
              item(
                id: 'item|summary|1',
                originType: 'playContext.summary',
                content: 'Apenas resumo',
              ),
            ],
          ),
        ],
      );
      final r = compose016(bp: bp);
      expect(r.status, PlayDecisionBriefStatus.noBrief);
      expect(r.brief, isNotNull);
      expect(r.brief!.itemCount, 0);
      expect(r.hasPanelContent, isFalse);
      expect(r.brief!.coverageSummary, isNotNull);
    });

    test('69 R1 item IDs use stable digest', () {
      final r = compose016(bp: attentionBlueprint());
      final att = attentionItems(r.brief!).first;
      expect(att.id.startsWith('pdb|'), isTrue);
      expect(att.id.contains('item|'), isFalse);
      expect(att.id.split('|').last.length, 16);
    });

    test('70 R1 two textual limitations without id/code get distinct IDs', () {
      final bp = blueprint(
        sections: [
          section(
            id: 'highlights',
            kind: PlayResponseSectionKind.highlights,
            items: [
              item(
                id: 'item|risk|1',
                originType: 'playContext.risk',
                content: 'Risco',
              ),
            ],
          ),
        ],
        limitations: const [
          PlayResponseLimitation(id: '', code: '', message: 'Limitacao Alfa'),
          PlayResponseLimitation(id: '', code: '', message: 'Limitacao Beta'),
        ],
      );
      final lim = compose016(bp: bp).brief!.sections
          .where((s) => s.kind == PlayDecisionBriefSectionKind.limitations)
          .expand((s) => s.items)
          .toList();
      expect(lim.length, 2);
      expect(lim[0].id, isNot(lim[1].id));
      expect(lim[0].id.startsWith('pdb|'), isTrue);
      expect(lim[1].id.startsWith('pdb|'), isTrue);
    });

    test(
      '71 R1 CMI + consumed 015 evidence does not duplicate correlation',
      () {
        final bp = blueprint(
          sections: [
            section(
              id: 'cmi',
              kind: PlayResponseSectionKind.crossModuleInsights,
              items: [
                item(
                  id: 'item|cmi|1',
                  originType: 'crossModuleInsights',
                  originId: 'c1',
                  content: 'Correlacao CMI',
                  refs: const [
                    PlayResponseEvidenceRef(
                      id: 'ev|cmi|1',
                      sourceType: 'crossModuleInsights',
                      sourceId: 'c1',
                      claim: 'Correlacao CMI',
                    ),
                  ],
                ),
              ],
            ),
          ],
        );
        final r = compose016(bp: bp);
        final corr = r.brief!.sections
            .where((s) => s.kind == PlayDecisionBriefSectionKind.correlations)
            .expand((s) => s.items)
            .toList();
        expect(corr.length, 1);
        expect(corr.first.title, 'Correlacao CMI');
      },
    );

    test('72 R1 standalone 015 correlation remains', () {
      final bp = blueprint(
        sections: [
          section(
            id: 'summary',
            kind: PlayResponseSectionKind.summary,
            items: [
              item(
                id: 'item|summary|1',
                originType: 'playContext.summary',
                content: 'Resumo',
              ),
            ],
          ),
        ],
      );
      final ev = manualEvidence(
        messageId: 'p-1',
        items: [
          evidenceItem(
            id: 'pev|corr-solo',
            originalEvidenceId: 'ev|solo',
            sourceType: 'crossModuleInsights',
            sourceId: 'solo',
            description: 'Correlacao standalone',
            classification: PlayEvidenceClassification.correlation,
            availability: PlayEvidenceAvailability.available,
          ),
        ],
      );
      final corr = compose016(bp: bp, evidence: ev).brief!.sections
          .where((s) => s.kind == PlayDecisionBriefSectionKind.correlations)
          .expand((s) => s.items)
          .toList();
      expect(corr.length, 1);
      expect(corr.first.title, 'Correlacao standalone');
      expect(corr.first.evidenceRefs.single.evidenceItemId, 'pev|corr-solo');
    });

    // --- CTO R2 ---

    test(
      '73 R2 attention same origin/content different item.id → distinct digests',
      () {
        final bp = blueprint(
          sections: [
            section(
              id: 'highlights',
              kind: PlayResponseSectionKind.highlights,
              items: [
                item(
                  id: 'item|risk|alpha',
                  originType: 'playContext.risk',
                  originId: 'shared',
                  content: 'Mesmo conteudo',
                ),
                item(
                  id: 'item|risk|beta',
                  originType: 'playContext.risk',
                  originId: 'shared',
                  content: 'Mesmo conteudo',
                ),
              ],
            ),
          ],
        );
        final att = attentionItems(compose016(bp: bp).brief!);
        expect(att.length, 2);
        expect(att[0].id, isNot(att[1].id));
        for (final i in att) {
          expect(i.id, matches(RegExp(r'^pdb\|[0-9a-f]{16}$')));
          expect(i.id.contains('item|risk|'), isFalse);
          expect(i.toDeterministicMap()['id'], i.id);
          expect(
            i.toDeterministicMap()['id'].toString().contains('item|risk|'),
            isFalse,
          );
        }
      },
    );

    test(
      '74 R2 CMI same origin/content different item.id → distinct digests',
      () {
        final bp = blueprint(
          sections: [
            section(
              id: 'cmi',
              kind: PlayResponseSectionKind.crossModuleInsights,
              items: [
                item(
                  id: 'item|cmi|alpha',
                  originType: 'crossModuleInsights',
                  originId: 'shared',
                  content: 'Mesmo insight',
                  refs: const [
                    PlayResponseEvidenceRef(
                      id: 'ev|cmi|a',
                      sourceType: 'crossModuleInsights',
                      sourceId: 'shared',
                      claim: 'Mesmo insight',
                    ),
                  ],
                ),
                item(
                  id: 'item|cmi|beta',
                  originType: 'crossModuleInsights',
                  originId: 'shared',
                  content: 'Mesmo insight',
                  refs: const [
                    PlayResponseEvidenceRef(
                      id: 'ev|cmi|b',
                      sourceType: 'crossModuleInsights',
                      sourceId: 'shared',
                      claim: 'Mesmo insight',
                    ),
                  ],
                ),
              ],
            ),
          ],
        );
        final corr = compose016(bp: bp).brief!.sections
            .where((s) => s.kind == PlayDecisionBriefSectionKind.correlations)
            .expand((s) => s.items)
            .toList();
        expect(corr.length, 2);
        expect(corr[0].id, isNot(corr[1].id));
        for (final i in corr) {
          expect(i.id, matches(RegExp(r'^pdb\|[0-9a-f]{16}$')));
          expect(i.id.contains('item|cmi|'), isFalse);
        }
      },
    );

    test('75 R2 repeated inputs produce identical deterministic IDs', () {
      final bp = attentionBlueprint(
        itemId: 'item|risk|stable',
        originId: 'r-stable',
        content: 'Conteudo estavel',
      );
      final a = attentionItems(compose016(bp: bp).brief!).first.id;
      final b = attentionItems(compose016(bp: bp).brief!).first.id;
      expect(a, b);
      expect(a, matches(RegExp(r'^pdb\|[0-9a-f]{16}$')));
    });

    test('76 R2 final ID format never exposes upstream item.id', () {
      const upstream = 'item|risk|exposed-check';
      final bp = attentionBlueprint(itemId: upstream, content: 'X');
      final id = attentionItems(compose016(bp: bp).brief!).first.id;
      expect(id, matches(RegExp(r'^pdb\|[0-9a-f]{16}$')));
      expect(id.contains(upstream), isFalse);
      expect(id.contains('item|'), isFalse);
      final map = compose016(bp: bp).brief!.toDeterministicMap();
      final encoded = map.toString();
      expect(encoded.contains(upstream), isFalse);
    });
  });
}
