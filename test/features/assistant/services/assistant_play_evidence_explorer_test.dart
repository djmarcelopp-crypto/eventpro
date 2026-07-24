import 'dart:io';

import 'package:eventpro/features/assistant/domain/play_evidence_explorer/play_evidence_explorer.dart';
import 'package:eventpro/features/assistant/domain/play_orchestrator/play_orchestrator.dart';
import 'package:eventpro/features/assistant/domain/play_response_builder/play_response_builder.dart';
import 'package:eventpro/features/assistant/presentation/play/play_conversation_controller.dart';
import 'package:eventpro/features/assistant/presentation/play/play_conversation_types.dart';
import 'package:eventpro/features/assistant/presentation/play/play_evidence_route_resolver.dart';
import 'package:eventpro/features/assistant/presentation/play/play_local_pipeline.dart';
import 'package:eventpro/features/assistant/presentation/play/play_ui_observability.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:eventpro/app/router/app_router.dart';
import 'package:flutter_test/flutter_test.dart';

class _CountingEvidenceFacade extends LocalPlayEvidenceExplorerFacade {
  _CountingEvidenceFacade({
    required super.canPlayEvidenceExplorer,
    super.clock,
  });

  int exploreCalls = 0;

  @override
  PlayEvidenceExplorerResult explore(PlayEvidenceExplorerInput input) {
    exploreCalls++;
    return super.explore(input);
  }
}

class _ThrowingEvidenceEngine extends LocalPlayEvidenceExplorerEngine {
  @override
  PlayEvidenceBundle explore({
    required PlayResponseBlueprint blueprint,
    required String messageId,
    String? correlationId,
  }) {
    throw StateError('forced evidence failure');
  }
}

void main() {
  group('FEATURE-015 PLAY Evidence Explorer', () {
    final now = DateTime.utc(2026, 7, 23, 23);
    DateTime clock() => now;

    LocalPlayEvidenceExplorerFacade facade({
      bool enabled = true,
      LocalPlayEvidenceExplorerEngine? engine,
    }) => LocalPlayEvidenceExplorerFacade(
      canPlayEvidenceExplorer: enabled,
      clock: clock,
      engine: engine,
    );

    PlayResponseItem item({
      required String id,
      required String originType,
      String originId = '',
      required String content,
      List<PlayResponseEvidenceRef> refs = const [],
    }) => PlayResponseItem(
      id: id,
      originType: originType,
      originId: originId,
      content: content,
      sortRank: 0,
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

    PlayResponseBlueprint factualBlueprint() => blueprint(
      sections: [
        section(
          id: 'summary',
          kind: PlayResponseSectionKind.summary,
          items: [
            item(
              id: 'i1',
              originType: 'playContext.summary',
              content: 'Evento Alpha em preparação',
            ),
          ],
        ),
      ],
    );

    PlayResponseBlueprint timelineBlueprint() => blueprint(
      sections: [
        section(
          id: 'timeline',
          kind: PlayResponseSectionKind.timeline,
          items: [
            item(
              id: 'i2',
              originType: 'executiveTimeline',
              originId: 'te|1',
              content: 'Montagem',
              refs: const [
                PlayResponseEvidenceRef(
                  id: 'er|1',
                  sourceType: 'executiveTimeline',
                  sourceId: 'te|1',
                  claim: 'Montagem às 10h',
                ),
              ],
            ),
          ],
        ),
      ],
    );

    PlayResponseBlueprint cmiLifecycleBlueprint() => blueprint(
      sections: [
        section(
          id: 'cmi',
          kind: PlayResponseSectionKind.crossModuleInsights,
          items: [
            item(
              id: 'i3',
              originType: 'crossModuleInsights',
              originId: 'cmi|1',
              content: 'Lifecycle vs preparação',
              refs: const [
                PlayResponseEvidenceRef(
                  id: 'er|life',
                  sourceType: 'lifecycle',
                  sourceId: 'lc|1',
                  claim: 'Etapa lifecycle aberta',
                ),
              ],
            ),
          ],
        ),
      ],
    );

    PlayResponseBlueprint limitationsBlueprint() => blueprint(
      sections: [
        section(
          id: 'limitations',
          kind: PlayResponseSectionKind.limitations,
          items: [
            item(
              id: 'lim-item',
              originType: 'limitation',
              originId: 'insufficient_context',
              content: 'Contexto insuficiente',
            ),
          ],
        ),
      ],
      limitations: const [
        PlayResponseLimitation(
          id: 'lim|1',
          code: 'insufficient_context',
          message: 'Contexto insuficiente para composição completa',
        ),
      ],
    );

    PlayResponseBlueprint linkableBlueprint() => blueprint(
      sections: [
        section(
          id: 'summary',
          kind: PlayResponseSectionKind.summary,
          items: [
            item(
              id: 'i-client',
              originType: 'client',
              originId: 'cli-1',
              content: 'Cliente Acme',
              refs: const [
                PlayResponseEvidenceRef(
                  id: 'er|cli',
                  sourceType: 'client',
                  sourceId: 'cli-1',
                  claim: 'Cliente Acme',
                ),
              ],
            ),
          ],
        ),
      ],
    );

    // --- Caps ---
    test('1 capability default false', () {
      expect(const AssistantCapabilities().canPlayEvidenceExplorer, isFalse);
      expect(
        const AssistantCapabilities().canPlayEvidenceExplorerDebug,
        isFalse,
      );
    });

    test('2 localPlayUi enables explorer', () {
      final caps = AssistantCapabilities.localPlayUi();
      expect(caps.canPlayEvidenceExplorer, isTrue);
      expect(caps.canPlayEvidenceExplorerDebug, isFalse);
    });

    test('3 demoFriendly enables debug', () {
      final caps = AssistantCapabilities.localPlayUi(demoFriendly: true);
      expect(caps.canPlayEvidenceExplorerDebug, isTrue);
    });

    test('4 factory keeps caps off', () {
      expect(
        AssistantCapabilities.localPlayEvidenceExplorer()
            .canPlayEvidenceExplorer,
        isFalse,
      );
    });

    test('5 not a PlayModuleId', () {
      final ids = PlayModuleId.values.map((e) => e.name).toSet();
      expect(ids.contains('evidenceExplorer'), isFalse);
      expect(ids.contains('playEvidenceExplorer'), isFalse);
      expect(ids.contains('evidence'), isFalse);
    });

    // --- Domain import guard ---
    test('6 domain folder has no Flutter/GoRouter/AppRoutes imports', () {
      final dir = Directory(
        'lib/features/assistant/domain/play_evidence_explorer',
      );
      expect(dir.existsSync(), isTrue);
      final forbidden = <String>[];
      for (final f in dir.listSync().whereType<File>()) {
        if (!f.path.endsWith('.dart')) continue;
        final src = f.readAsStringSync();
        for (final line in src.split('\n')) {
          final trimmed = line.trimLeft();
          if (!trimmed.startsWith('import ')) continue;
          for (final needle in [
            'package:flutter/',
            'package:go_router/',
            'app_router.dart',
            'AppRoutes',
            '/presentation/',
          ]) {
            if (trimmed.contains(needle)) {
              forbidden.add('${f.path}: $needle');
            }
          }
        }
      }
      expect(forbidden, isEmpty, reason: forbidden.join('\n'));
    });

    // --- Models / immutability ---
    test('7 bundle immutability', () {
      final b = const LocalPlayEvidenceExplorerEngine().explore(
        blueprint: factualBlueprint(),
        messageId: 'p-1',
      );
      expect(() => b.groups.add(b.groups.first), throwsUnsupportedError);
    });

    test('8 item immutability', () {
      final b = const LocalPlayEvidenceExplorerEngine().explore(
        blueprint: factualBlueprint(),
        messageId: 'p-1',
      );
      final item0 = b.allItems.first;
      expect(
        () => item0.sections.add(item0.sections.first),
        throwsUnsupportedError,
      );
    });

    test('9 deterministic maps omit raw claim text', () {
      final b = const LocalPlayEvidenceExplorerEngine().explore(
        blueprint: factualBlueprint(),
        messageId: 'p-1',
      );
      final map = b.allItems.first.toDeterministicMap();
      expect(map.containsKey('description'), isFalse);
      expect(map['descriptionLength'], isA<int>());
    });

    test('10 digest reuses FEATURE-014 helper namespace', () {
      final a = playEvidenceStableDigest('hello');
      final b = playEvidenceStableDigest('hello');
      final c = playResponseStableDigest('playEvidence|hello');
      expect(a, b);
      expect(a, c);
      expect(a.length, 16);
    });

    test('11 normalizeEvidenceContent collapses whitespace', () {
      expect(normalizeEvidenceContent('  A   B  '), 'a b');
    });

    test('12 link intent has no path', () {
      final intent = PlayEvidenceLinkIntent.tryCreate(
        kindName: 'client',
        entityId: 'c1',
      )!;
      expect(intent.toDeterministicMap()['hasPath'], isFalse);
    });

    // --- Classification ---
    test('13 summary section → fact', () {
      final b = const LocalPlayEvidenceExplorerEngine().explore(
        blueprint: factualBlueprint(),
        messageId: 'p-1',
      );
      expect(b.allItems.single.classification, PlayEvidenceClassification.fact);
    });

    test('14 timeline section → fact', () {
      final b = const LocalPlayEvidenceExplorerEngine().explore(
        blueprint: timelineBlueprint(),
        messageId: 'p-1',
      );
      expect(b.allItems.single.classification, PlayEvidenceClassification.fact);
      expect(b.groups.single.sectionKind, PlayResponseSectionKind.timeline);
      expect(b.groups.single.title, 'Linha do tempo');
    });

    test('15 CMI section → correlation', () {
      final b = const LocalPlayEvidenceExplorerEngine().explore(
        blueprint: cmiLifecycleBlueprint(),
        messageId: 'p-1',
      );
      expect(
        b.allItems.single.classification,
        PlayEvidenceClassification.correlation,
      );
    });

    test('16 lifecycle under CMI stays correlation (section precedence)', () {
      final b = const LocalPlayEvidenceExplorerEngine().explore(
        blueprint: cmiLifecycleBlueprint(),
        messageId: 'p-1',
      );
      expect(b.allItems.single.source.sourceType, 'lifecycle');
      expect(
        b.allItems.single.classification,
        PlayEvidenceClassification.correlation,
      );
    });

    test('17 limitations from blueprint.limitations → limitation', () {
      final b = const LocalPlayEvidenceExplorerEngine().explore(
        blueprint: limitationsBlueprint(),
        messageId: 'p-1',
      );
      expect(b.limitations, hasLength(1));
      expect(b.limitations.single.code, 'insufficient_context');
      final lims = b.allItems
          .where(
            (i) => i.classification == PlayEvidenceClassification.limitation,
          )
          .toList();
      expect(lims, hasLength(1));
      expect(lims.single.description, contains('Contexto insuficiente'));
    });

    test('18 limitations section items are not duplicated', () {
      final b = const LocalPlayEvidenceExplorerEngine().explore(
        blueprint: limitationsBlueprint(),
        messageId: 'p-1',
      );
      final lims = b.allItems
          .where(
            (i) => i.classification == PlayEvidenceClassification.limitation,
          )
          .toList();
      expect(lims.length, 1);
    });

    // --- Engine ---
    test('19 PlayContext without id is available fact without link', () {
      final b = const LocalPlayEvidenceExplorerEngine().explore(
        blueprint: factualBlueprint(),
        messageId: 'p-1',
      );
      final i = b.allItems.single;
      expect(i.classification, PlayEvidenceClassification.fact);
      expect(i.evidenceAvailability, PlayEvidenceAvailability.available);
      expect(i.link.availability, PlayEvidenceLinkAvailability.unavailable);
      expect(i.link.intent, isNull);
    });

    test('20 missing link does not mark evidence unavailable', () {
      final b = const LocalPlayEvidenceExplorerEngine().explore(
        blueprint: timelineBlueprint(),
        messageId: 'p-1',
      );
      expect(
        b.allItems.single.evidenceAvailability,
        PlayEvidenceAvailability.available,
      );
      expect(b.unavailableSourceCount, 0);
    });

    test('21 dedupe collapses duplicate refs', () {
      final bp = blueprint(
        sections: [
          section(
            id: 'summary',
            kind: PlayResponseSectionKind.summary,
            items: [
              item(
                id: 'a',
                originType: 'playContext.summary',
                content: 'Mesmo texto',
              ),
              item(
                id: 'b',
                originType: 'playContext.summary',
                content: 'Mesmo texto',
              ),
            ],
          ),
        ],
      );
      final b = const LocalPlayEvidenceExplorerEngine().explore(
        blueprint: bp,
        messageId: 'p-1',
      );
      expect(b.itemCount, 1);
      expect(b.duplicateEvidenceCollapsed, greaterThanOrEqualTo(1));
    });

    test('22 bundle binds messageId', () {
      final b = const LocalPlayEvidenceExplorerEngine().explore(
        blueprint: factualBlueprint(),
        messageId: 'p-42',
        correlationId: 'corr-9',
      );
      expect(b.messageId, 'p-42');
      expect(b.correlationId, 'corr-9');
    });

    test('23 empty blueprint yields empty bundle', () {
      final b = const LocalPlayEvidenceExplorerEngine().explore(
        blueprint: blueprint(empty: true),
        messageId: 'p-1',
      );
      expect(b.empty, isTrue);
    });

    test('24 allowlist rejects event kind', () {
      expect(
        PlayEvidenceLinkIntent.tryCreate(kindName: 'event', entityId: 'e1'),
        isNull,
      );
    });

    test('25 allowlist accepts six kinds', () {
      for (final k in PlayEvidenceAllowedEntityKind.values) {
        expect(
          PlayEvidenceLinkIntent.tryCreate(kindName: k.name, entityId: 'id-1'),
          isNotNull,
        );
      }
      expect(PlayEvidenceAllowedEntityKind.values, hasLength(6));
    });

    test('26 invalid entity ids rejected', () {
      for (final bad in [
        '',
        'a/b',
        r'a\b',
        'a..b',
        'a?b',
        'a#b',
        'a%20',
        'a b',
        'a.b|c',
        'x|y',
      ]) {
        expect(
          PlayEvidenceLinkIntent.tryCreate(kindName: 'client', entityId: bad),
          isNull,
          reason: bad,
        );
      }
    });

    test('27 valid entity ids accepted', () {
      for (final ok in ['cli-1', 'uuid_abc', 'a.b_c', 'INV-9']) {
        expect(
          PlayEvidenceLinkIntent.tryCreate(kindName: 'invoice', entityId: ok),
          isNotNull,
          reason: ok,
        );
      }
    });

    test('28 linkable client emits intent', () {
      final b = const LocalPlayEvidenceExplorerEngine().explore(
        blueprint: linkableBlueprint(),
        messageId: 'p-1',
      );
      expect(b.linkIntentCount, 1);
      expect(
        b.allItems.single.link.intent!.kind,
        PlayEvidenceAllowedEntityKind.client,
      );
    });

    // --- Facade statuses ---
    test('29 capabilityDisabled without engine side effects', () {
      final f = facade(enabled: false);
      final r = f.explore(
        PlayEvidenceExplorerInput(
          messageId: 'p-1',
          blueprint: factualBlueprint(),
        ),
      );
      expect(r.status, PlayEvidenceExplorerStatus.capabilityDisabled);
      expect(r.bundle, isNull);
      expect(f.evidenceBundlesBuilt, 0);
    });

    test('30 null blueprint → noEvidence', () {
      final r = facade().explore(
        const PlayEvidenceExplorerInput(messageId: 'p-1'),
      );
      expect(r.status, PlayEvidenceExplorerStatus.noEvidence);
      expect(r.bundle, isNull);
    });

    test('31 empty flag blueprint → noEvidence', () {
      final r = facade().explore(
        PlayEvidenceExplorerInput(
          messageId: 'p-1',
          blueprint: blueprint(empty: true),
        ),
      );
      expect(r.status, PlayEvidenceExplorerStatus.noEvidence);
    });

    test('32 available status when items present', () {
      final r = facade().explore(
        PlayEvidenceExplorerInput(
          messageId: 'p-1',
          blueprint: factualBlueprint(),
        ),
      );
      expect(r.status, PlayEvidenceExplorerStatus.available);
      expect(r.hasPanelContent, isTrue);
      expect(fEvidenceBuilt(r), greaterThan(0));
    });

    test('33 missing link alone is not partial', () {
      final r = facade().explore(
        PlayEvidenceExplorerInput(
          messageId: 'p-1',
          blueprint: factualBlueprint(),
        ),
      );
      expect(r.status, isNot(PlayEvidenceExplorerStatus.partial));
      expect(r.status, PlayEvidenceExplorerStatus.available);
      expect(r.bundle!.linkIntentCount, 0);
    });

    test('34 internalFallback on engine throw', () {
      final r = facade(engine: _ThrowingEvidenceEngine()).explore(
        PlayEvidenceExplorerInput(
          messageId: 'p-1',
          blueprint: factualBlueprint(),
        ),
      );
      expect(r.status, PlayEvidenceExplorerStatus.internalFallback);
      expect(r.bundle, isNull);
    });

    test('35 facade increments construction metrics once', () {
      final f = facade();
      f.explore(
        PlayEvidenceExplorerInput(
          messageId: 'p-1',
          blueprint: factualBlueprint(),
        ),
      );
      expect(f.evidenceBundlesBuilt, 1);
      expect(f.evidenceItemsBuilt, greaterThan(0));
      f.explore(
        PlayEvidenceExplorerInput(
          messageId: 'p-2',
          blueprint: factualBlueprint(),
        ),
      );
      expect(f.evidenceBundlesBuilt, 2);
    });

    // --- Presentation resolver ---
    test('36 resolver maps six kinds to AppRoutes', () {
      const resolver = PlayEvidenceRouteResolver();
      expect(
        resolver.resolve(
          const PlayEvidenceLinkIntent(
            kind: PlayEvidenceAllowedEntityKind.client,
            entityId: 'c1',
          ),
        ),
        AppRoutes.clientsDetail('c1'),
      );
      expect(
        resolver.resolve(
          const PlayEvidenceLinkIntent(
            kind: PlayEvidenceAllowedEntityKind.quote,
            entityId: 'q1',
          ),
        ),
        AppRoutes.quotesDetail('q1'),
      );
      expect(
        resolver.resolve(
          const PlayEvidenceLinkIntent(
            kind: PlayEvidenceAllowedEntityKind.agendaBlock,
            entityId: 'a1',
          ),
        ),
        AppRoutes.agendaDetail('a1'),
      );
      expect(
        resolver.resolve(
          const PlayEvidenceLinkIntent(
            kind: PlayEvidenceAllowedEntityKind.equipment,
            entityId: 'e1',
          ),
        ),
        AppRoutes.equipmentDetail('e1'),
      );
      expect(
        resolver.resolve(
          const PlayEvidenceLinkIntent(
            kind: PlayEvidenceAllowedEntityKind.contract,
            entityId: 'ct1',
          ),
        ),
        AppRoutes.contractDetail('ct1'),
      );
      expect(
        resolver.resolve(
          const PlayEvidenceLinkIntent(
            kind: PlayEvidenceAllowedEntityKind.invoice,
            entityId: 'inv1',
          ),
        ),
        AppRoutes.invoiceDetail('inv1'),
      );
    });

    test('37 resolver returns null for null/invalid', () {
      const resolver = PlayEvidenceRouteResolver();
      expect(resolver.resolve(null), isNull);
      expect(
        resolver.resolve(
          const PlayEvidenceLinkIntent(
            kind: PlayEvidenceAllowedEntityKind.client,
            entityId: 'bad/id',
          ),
        ),
        isNull,
      );
    });

    // --- Pipeline once-per-turn ---
    test('38 pipeline calls facade exactly once per turn', () async {
      final counting = _CountingEvidenceFacade(
        canPlayEvidenceExplorer: true,
        clock: clock,
      );
      final pipeline = PlayLocalPipeline(
        capabilities: AssistantCapabilities.localPlayUi(),
        playEvidenceExplorerFacade: counting,
        clock: clock,
      );
      await pipeline.process(
        'Resumir situação do evento',
        playMessageId: 'p-1',
      );
      expect(counting.exploreCalls, 1);
      await pipeline.process('Mostrar pendências', playMessageId: 'p-2');
      expect(counting.exploreCalls, 2);
    });

    test('39 pipeline still calls facade when cap off', () async {
      final counting = _CountingEvidenceFacade(
        canPlayEvidenceExplorer: false,
        clock: clock,
      );
      final pipeline = PlayLocalPipeline(
        capabilities: const AssistantCapabilities(),
        playEvidenceExplorerFacade: counting,
        clock: clock,
      );
      final r = await pipeline.process('oi', playMessageId: 'p-1');
      expect(counting.exploreCalls, 1);
      expect(
        r.evidenceExplorer!.status,
        PlayEvidenceExplorerStatus.capabilityDisabled,
      );
    });

    test('40 reply unchanged by evidence explorer', () async {
      final off = await PlayLocalPipeline(
        capabilities: AssistantCapabilities.localPlayUi().copyWith(
          canPlayEvidenceExplorer: false,
        ),
        clock: clock,
      ).process('Resumir situação do evento', playMessageId: 'p-a');
      final on = await PlayLocalPipeline(
        capabilities: AssistantCapabilities.localPlayUi(),
        clock: clock,
      ).process('Resumir situação do evento', playMessageId: 'p-b');
      expect(on.replyText, off.replyText);
    });

    // --- Message association ---
    test('41 two turns keep distinct evidence bundles', () async {
      final observer = CollectingPlayUiObserver();
      final c = PlayConversationController(
        capabilities: AssistantCapabilities.localPlayUi(),
        observer: observer,
        clock: clock,
      );
      await c.send('Resumir situação do evento Alpha');
      await c.send('Mostrar pendências do evento');
      final playMsgs = c.messages
          .where((m) => m.role == PlayMessageRole.play)
          .toList();
      expect(playMsgs.length, greaterThanOrEqualTo(2));
      final a = playMsgs[0].evidenceExplorer?.bundle;
      final b = playMsgs[1].evidenceExplorer?.bundle;
      if (a != null && b != null) {
        expect(a.messageId, isNot(b.messageId));
        expect(a.messageId, playMsgs[0].id);
        expect(b.messageId, playMsgs[1].id);
      } else {
        // Cap/path may yield noEvidence; association still per message result.
        expect(playMsgs[0].evidenceExplorer, isNotNull);
        expect(playMsgs[1].evidenceExplorer, isNotNull);
        expect(playMsgs[0].id, isNot(playMsgs[1].id));
      }
    });

    test('42 clearConversation removes associations', () async {
      final c = PlayConversationController(
        capabilities: AssistantCapabilities.localPlayUi(),
        clock: clock,
      );
      await c.send('Resumir situação do evento');
      expect(c.messages.where((m) => m.evidenceExplorer != null), isNotEmpty);
      c.clearConversation();
      expect(c.messages, isEmpty);
    });

    test('43 interaction metrics start at zero after build', () async {
      final observer = CollectingPlayUiObserver();
      final c = PlayConversationController(
        capabilities: AssistantCapabilities.localPlayUi(),
        observer: observer,
        clock: clock,
      );
      await c.send('Resumir situação do evento');
      final last = observer.records.last;
      expect(last.evidencePanelsViewed, 0);
      expect(last.evidenceItemsExpanded, 0);
    });

    test('44 interaction metrics increment only on UI hooks', () async {
      final observer = CollectingPlayUiObserver();
      final c = PlayConversationController(
        capabilities: AssistantCapabilities.localPlayUi(),
        observer: observer,
        clock: clock,
      );
      await c.send('Resumir situação do evento');
      c.markEvidencePanelViewed();
      c.markEvidenceItemExpanded();
      final last = observer.records.last;
      expect(last.evidencePanelsViewed, 1);
      expect(last.evidenceItemsExpanded, 1);
    });

    test('45 highlights section → fact', () {
      final bp = blueprint(
        sections: [
          section(
            id: 'hl',
            kind: PlayResponseSectionKind.highlights,
            items: [
              item(
                id: 'h1',
                originType: 'playContext.risk',
                content: 'Risco de energia',
              ),
            ],
          ),
        ],
      );
      final b = const LocalPlayEvidenceExplorerEngine().explore(
        blueprint: bp,
        messageId: 'p-1',
      );
      expect(b.allItems.single.classification, PlayEvidenceClassification.fact);
    });

    test('46 status labels are stable uppercase tokens', () {
      expect(PlayEvidenceExplorerStatus.available.labelPt, 'AVAILABLE');
      expect(PlayEvidenceExplorerStatus.noEvidence.labelPt, 'NO_EVIDENCE');
      expect(
        PlayEvidenceExplorerStatus.capabilityDisabled.labelPt,
        'CAPABILITY_DISABLED',
      );
    });

    test('47 input deterministic map has no blueprint content', () {
      final map = PlayEvidenceExplorerInput(
        messageId: 'p-1',
        blueprint: factualBlueprint(),
      ).toDeterministicMap();
      expect(map['hasUsableBlueprint'], isTrue);
      expect(map.containsKey('blueprint'), isFalse);
    });

    test('48 contract route uses contractDetail', () {
      expect(AppRoutes.contractDetail('ct-9'), contains('ct-9'));
      const resolver = PlayEvidenceRouteResolver();
      expect(
        resolver.resolve(
          const PlayEvidenceLinkIntent(
            kind: PlayEvidenceAllowedEntityKind.contract,
            entityId: 'ct-9',
          ),
        ),
        AppRoutes.contractDetail('ct-9'),
      );
    });

    // --- CTO R1 ---
    test('49 R1 CMI+Evidence same ref stays correlation', () {
      const ref = PlayResponseEvidenceRef(
        id: 'er|shared',
        sourceType: 'lifecycle',
        sourceId: 'lc|1',
        claim: 'Etapa aberta compartilhada',
      );
      final bp = blueprint(
        sections: [
          section(
            id: 'cmi-z',
            kind: PlayResponseSectionKind.crossModuleInsights,
            items: [
              item(
                id: 'i-cmi',
                originType: 'crossModuleInsights',
                originId: 'cmi|1',
                content: 'Correlação',
                refs: const [ref],
              ),
            ],
          ),
          section(
            id: 'ev-a',
            kind: PlayResponseSectionKind.evidence,
            items: [
              item(
                id: 'i-ev',
                originType: 'evidence',
                originId: 'ev|1',
                content: 'Evidência',
                refs: const [ref],
              ),
            ],
          ),
        ],
      );
      final b = const LocalPlayEvidenceExplorerEngine().explore(
        blueprint: bp,
        messageId: 'p-1',
      );
      expect(b.itemCount, 1);
      expect(
        b.allItems.single.classification,
        PlayEvidenceClassification.correlation,
      );
      expect(
        b.allItems.single.evidenceAvailability,
        PlayEvidenceAvailability.available,
      );
    });

    test('50 R1 Evidence duplicate does not change availability', () {
      const ref = PlayResponseEvidenceRef(
        id: 'er|tl',
        sourceType: 'executiveTimeline',
        sourceId: 'te|9',
        claim: 'Montagem',
      );
      final bp = blueprint(
        sections: [
          section(
            id: 'tl-1',
            kind: PlayResponseSectionKind.timeline,
            items: [
              item(
                id: 'i-tl',
                originType: 'executiveTimeline',
                originId: 'te|9',
                content: 'Montagem',
                refs: const [ref],
              ),
            ],
          ),
          section(
            id: 'ev-1',
            kind: PlayResponseSectionKind.evidence,
            items: [
              item(
                id: 'i-ev',
                originType: 'evidence',
                content: 'dup',
                refs: const [ref],
              ),
            ],
          ),
        ],
      );
      final before = const LocalPlayEvidenceExplorerEngine().explore(
        blueprint: blueprint(
          sections: [
            section(
              id: 'tl-1',
              kind: PlayResponseSectionKind.timeline,
              items: [
                item(
                  id: 'i-tl',
                  originType: 'executiveTimeline',
                  originId: 'te|9',
                  content: 'Montagem',
                  refs: const [ref],
                ),
              ],
            ),
          ],
        ),
        messageId: 'p-1',
      );
      final after = const LocalPlayEvidenceExplorerEngine().explore(
        blueprint: bp,
        messageId: 'p-1',
      );
      expect(
        after.allItems.single.evidenceAvailability,
        before.allItems.single.evidenceAvailability,
      );
      expect(
        after.allItems.single.evidenceAvailability,
        PlayEvidenceAvailability.available,
      );
      expect(after.unavailableSourceCount, 0);
    });

    test('51 R1 timeline preserves sectionKind and canonical title', () {
      final b = const LocalPlayEvidenceExplorerEngine().explore(
        blueprint: timelineBlueprint(),
        messageId: 'p-1',
      );
      final g = b.groups.single;
      expect(g.sectionKind, PlayResponseSectionKind.timeline);
      expect(g.section.id, 'timeline');
      expect(g.displayOrder, PlayResponseSectionKind.timeline.displayOrder);
      expect(g.title, 'Linha do tempo');
    });

    test(
      '52 R1 arbitrary section ids follow displayOrder not lexicographic',
      () {
        final bp = blueprint(
          sections: [
            section(
              id: 'zzz-summary',
              kind: PlayResponseSectionKind.summary,
              items: [
                item(
                  id: 's1',
                  originType: 'playContext.summary',
                  content: 'Resumo Z',
                ),
              ],
            ),
            section(
              id: 'aaa-highlights',
              kind: PlayResponseSectionKind.highlights,
              items: [
                item(
                  id: 'h1',
                  originType: 'playContext.risk',
                  content: 'Destaque A',
                ),
              ],
            ),
          ],
        );
        final b = const LocalPlayEvidenceExplorerEngine().explore(
          blueprint: bp,
          messageId: 'p-1',
        );
        expect(b.groups.map((g) => g.sectionId).toList(), [
          'zzz-summary',
          'aaa-highlights',
        ]);
        expect(
          b.groups.first.displayOrder,
          lessThan(b.groups.last.displayOrder),
        );
        expect(b.groups.first.title, 'Resumo');
        expect(b.groups.last.title, 'Destaques');
      },
    );

    test('53 R1 intent emitted does not count as resolved route', () {
      final observer = CollectingPlayUiObserver();
      final c = PlayConversationController(
        capabilities: AssistantCapabilities.localPlayUi(),
        observer: observer,
        clock: clock,
      );
      // Force construction metrics via facade alone.
      final f = LocalPlayEvidenceExplorerFacade(
        canPlayEvidenceExplorer: true,
        clock: clock,
      );
      final r = f.explore(
        PlayEvidenceExplorerInput(
          messageId: 'p-1',
          blueprint: linkableBlueprint(),
        ),
      );
      expect(r.observation.linkIntentsEmitted, 1);
      expect(observer.records.last.sourceLinksResolved, 0);
      // Presentation resolve not called → still 0
      expect(
        c.resolveEvidenceLink(
          messageId: 'p-1',
          evidenceItemId: 'pev|x',
          intent: null,
        ),
        isNull,
      );
      expect(observer.records.last.sourceLinksResolved, 0);
      c.dispose();
    });

    test('54 R1 valid route counted once across rebuilds', () {
      final observer = CollectingPlayUiObserver();
      final c = PlayConversationController(
        capabilities: AssistantCapabilities.localPlayUi(),
        observer: observer,
        clock: clock,
      );
      const intent = PlayEvidenceLinkIntent(
        kind: PlayEvidenceAllowedEntityKind.client,
        entityId: 'cli-1',
      );
      final r1 = c.resolveEvidenceLink(
        messageId: 'p-1',
        evidenceItemId: 'pev|1',
        intent: intent,
      );
      final r2 = c.resolveEvidenceLink(
        messageId: 'p-1',
        evidenceItemId: 'pev|1',
        intent: intent,
      );
      final r3 = c.resolveEvidenceLink(
        messageId: 'p-1',
        evidenceItemId: 'pev|1',
        intent: intent,
      );
      expect(r1, AppRoutes.clientsDetail('cli-1'));
      expect(r2, r1);
      expect(r3, r1);
      expect(observer.records.last.sourceLinksResolved, 1);
      expect(observer.records.last.linkIntentsEmitted, 0);
      c.dispose();
    });

    test('55 R1 pipe character rejected in entityId', () {
      expect(
        PlayEvidenceLinkIntent.tryCreate(kindName: 'client', entityId: 'a.b|c'),
        isNull,
      );
      expect(isValidPlayEvidenceEntityId('a.b|c'), isFalse);
    });

    test('56 R1 PlayEvidenceLimitation materialized from blueprint', () {
      final b = const LocalPlayEvidenceExplorerEngine().explore(
        blueprint: limitationsBlueprint(),
        messageId: 'p-1',
      );
      expect(b.limitations, isNotEmpty);
      expect(b.limitations.single, isA<PlayEvidenceLimitation>());
      expect(b.limitations.single.toDeterministicMap()['inventsData'], isFalse);
    });

    test('57 R1 evidence section alone does not invent fact availability', () {
      const ref = PlayResponseEvidenceRef(
        id: 'er|only',
        sourceType: 'lifecycle',
        sourceId: 'lc|9',
        claim: 'Só na evidence',
      );
      final bp = blueprint(
        sections: [
          section(
            id: 'ev-only',
            kind: PlayResponseSectionKind.evidence,
            items: [
              item(
                id: 'i-only',
                originType: 'evidence',
                content: 'Só evidence',
                refs: const [ref],
              ),
            ],
          ),
        ],
      );
      final b = const LocalPlayEvidenceExplorerEngine().explore(
        blueprint: bp,
        messageId: 'p-1',
      );
      expect(b.itemCount, 1);
      expect(
        b.allItems.single.classification,
        PlayEvidenceClassification.unclassified,
      );
      expect(b.allItems.single.classification.badgeLabelPt, isNull);
      expect(
        b.allItems.single.evidenceAvailability,
        PlayEvidenceAvailability.unavailable,
      );
    });

    // --- CTO R2 ---
    test('58 R2 evidence-only is unclassified without Fato badge', () {
      const ref = PlayResponseEvidenceRef(
        id: 'er|ev',
        sourceType: 'lifecycle',
        sourceId: 'lc|2',
        claim: 'Neutro',
      );
      final b = const LocalPlayEvidenceExplorerEngine().explore(
        blueprint: blueprint(
          sections: [
            section(
              id: 'ev',
              kind: PlayResponseSectionKind.evidence,
              items: [
                item(
                  id: 'i',
                  originType: 'evidence',
                  content: 'x',
                  refs: const [ref],
                ),
              ],
            ),
          ],
        ),
        messageId: 'p-1',
      );
      final i = b.allItems.single;
      expect(i.classification, PlayEvidenceClassification.unclassified);
      expect(i.classification.badgeLabelPt, isNull);
      expect(i.classification.labelPt, isEmpty);
      expect(i.evidenceAvailability, PlayEvidenceAvailability.unavailable);
    });

    test('59 R2 Timeline+CMI same ref → correlation in both orders', () {
      const ref = PlayResponseEvidenceRef(
        id: 'er|both',
        sourceType: 'lifecycle',
        sourceId: 'lc|3',
        claim: 'Compartilhada',
      );
      PlayResponseBlueprint make({required bool cmiFirst}) {
        final cmi = section(
          id: 'cmi',
          kind: PlayResponseSectionKind.crossModuleInsights,
          items: [
            item(
              id: 'i-cmi',
              originType: 'crossModuleInsights',
              content: 'cmi',
              refs: const [ref],
            ),
          ],
        );
        final tl = section(
          id: 'tl',
          kind: PlayResponseSectionKind.timeline,
          items: [
            item(
              id: 'i-tl',
              originType: 'executiveTimeline',
              content: 'tl',
              refs: const [ref],
            ),
          ],
        );
        return blueprint(sections: cmiFirst ? [cmi, tl] : [tl, cmi]);
      }

      final a = const LocalPlayEvidenceExplorerEngine().explore(
        blueprint: make(cmiFirst: true),
        messageId: 'p-a',
      );
      final b = const LocalPlayEvidenceExplorerEngine().explore(
        blueprint: make(cmiFirst: false),
        messageId: 'p-b',
      );
      expect(
        a.allItems.single.classification,
        PlayEvidenceClassification.correlation,
      );
      expect(
        b.allItems.single.classification,
        PlayEvidenceClassification.correlation,
      );
      expect(a.allItems.single.id, b.allItems.single.id);
    });

    test('60 R2 same link on two items/messages counts two resolutions', () {
      final observer = CollectingPlayUiObserver();
      final c = PlayConversationController(
        capabilities: AssistantCapabilities.localPlayUi(),
        observer: observer,
        clock: clock,
      );
      const intent = PlayEvidenceLinkIntent(
        kind: PlayEvidenceAllowedEntityKind.client,
        entityId: 'cli-1',
      );
      c.resolveEvidenceLink(
        messageId: 'p-1',
        evidenceItemId: 'pev|a',
        intent: intent,
      );
      c.resolveEvidenceLink(
        messageId: 'p-2',
        evidenceItemId: 'pev|a',
        intent: intent,
      );
      c.resolveEvidenceLink(
        messageId: 'p-1',
        evidenceItemId: 'pev|b',
        intent: intent,
      );
      expect(observer.records.last.sourceLinksResolved, 3);
      c.dispose();
    });

    test('61 R2 rebuilds do not duplicate each occurrence', () {
      final observer = CollectingPlayUiObserver();
      final c = PlayConversationController(
        capabilities: AssistantCapabilities.localPlayUi(),
        observer: observer,
        clock: clock,
      );
      const intent = PlayEvidenceLinkIntent(
        kind: PlayEvidenceAllowedEntityKind.quote,
        entityId: 'q-1',
      );
      for (var i = 0; i < 5; i++) {
        c.resolveEvidenceLink(
          messageId: 'p-9',
          evidenceItemId: 'pev|same',
          intent: intent,
        );
      }
      expect(observer.records.last.sourceLinksResolved, 1);
      c.dispose();
    });

    test('62 R2 clear keeps historical count and allows new occurrence', () {
      final observer = CollectingPlayUiObserver();
      final c = PlayConversationController(
        capabilities: AssistantCapabilities.localPlayUi(),
        observer: observer,
        clock: clock,
      );
      const intent = PlayEvidenceLinkIntent(
        kind: PlayEvidenceAllowedEntityKind.invoice,
        entityId: 'inv-1',
      );
      c.resolveEvidenceLink(
        messageId: 'p-1',
        evidenceItemId: 'pev|1',
        intent: intent,
      );
      expect(observer.records.last.sourceLinksResolved, 1);
      c.clearConversation();
      expect(observer.records.last.sourceLinksResolved, 1);
      // Same logical destination after clear is a new occurrence key window.
      c.resolveEvidenceLink(
        messageId: 'p-1',
        evidenceItemId: 'pev|1',
        intent: intent,
      );
      expect(observer.records.last.sourceLinksResolved, 2);
      c.dispose();
    });
  });
}

int fEvidenceBuilt(PlayEvidenceExplorerResult r) =>
    r.observation.evidenceItemsBuilt;
