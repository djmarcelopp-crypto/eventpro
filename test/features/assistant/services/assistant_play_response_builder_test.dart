import 'package:eventpro/features/assistant/domain/cross_module_insights/cross_module_insights.dart';
import 'package:eventpro/features/assistant/domain/executive_timeline/executive_timeline.dart';
import 'package:eventpro/features/assistant/domain/play_orchestrator/play_orchestrator.dart';
import 'package:eventpro/features/assistant/domain/play_response_builder/play_response_builder.dart';
import 'package:eventpro/features/assistant/models/assistant_intent_type.dart';
import 'package:eventpro/features/assistant/presentation/play/play_local_pipeline.dart';
import 'package:eventpro/features/assistant/presentation/play/play_ui_observability.dart';
import 'package:eventpro/features/assistant/presentation/play/play_conversation_controller.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:eventpro/features/assistant/services/local_assistant_response_builder.dart';
import 'package:flutter_test/flutter_test.dart';

class _ThrowingEngine extends LocalPlayResponseBuilderEngine {
  @override
  PlayResponseCompositionResult compose(PlayResponseCompositionInput input) {
    throw StateError('forced composition failure');
  }
}

void main() {
  group('FEATURE-014 PLAY Response Builder', () {
    final now = DateTime.utc(2026, 7, 23, 20);
    DateTime clock() => now;

    LocalPlayResponseBuilderFacade facade({
      bool enabled = true,
      LocalPlayResponseBuilderEngine? engine,
      PlayResponseBuilderObserver? observer,
    }) => LocalPlayResponseBuilderFacade(
      canPlayResponseBuilder: enabled,
      clock: clock,
      engine: engine,
      observer: observer,
    );

    PlayContext sampleContext() => const PlayContext(
      summaries: ['Evento Alpha em preparação'],
      priorities: ['Confirmar equipe'],
      risks: ['Energia pendente'],
      conflicts: ['Agenda vs equipe'],
      insights: ['Cliente aguardando proposta'],
    );

    ExecutiveTimeline sampleTimeline({
      DateTime? at1,
      DateTime? at2,
      String id1 = 'te|1',
      String id2 = 'te|2',
    }) {
      final a = at1 ?? DateTime.utc(2026, 7, 24, 10);
      final b = at2 ?? DateTime.utc(2026, 7, 24, 12);
      return ExecutiveTimeline(
        id: 'tl|alpha',
        generatedAt: now,
        entries: [
          TimelineEntry(
            id: id1,
            title: 'Montagem',
            description: 'Início da montagem',
            source: TimelineSource.lifecycle,
            moment: TimelineMoment(at: a),
            status: TimelineEntryStatus.open,
            priority: TimelinePriority.high,
          ),
          TimelineEntry(
            id: id2,
            title: 'Som',
            description: 'Check de PA',
            source: TimelineSource.lifecycle,
            moment: TimelineMoment(at: b),
            status: TimelineEntryStatus.open,
            priority: TimelinePriority.high,
          ),
        ],
        sections: const [],
        sourcesUsed: const [TimelineSource.lifecycle],
      );
    }

    PlayResponseCompositionInput input({
      PlayContext? context,
      ExecutiveTimeline? timeline,
      CrossModuleInsights? insights,
      List<String> plan = const ['lifecycle'],
      String intent = 'unknown',
      String source = 'Resumo executivo do evento',
      String? correlationId = 'corr-1',
    }) => PlayResponseCompositionInput(
      intentTypeName: intent,
      sourceText: source,
      playContext: context,
      timeline: timeline,
      crossModuleInsights: insights,
      planModuleIds: plan,
      correlationId: correlationId,
    );

    // Fixed digests (SHA-256 hex prefix) — must match across platforms.
    const digestHello = '2cf24dba5fb0a30e';
    const fragEvento = '59fbb400db34f9c2';
    const fragConfirmar = 'eaff67757930092d';
    const fragEnergia = '978775100e3dc22c';

    test('1 capability default false', () {
      expect(const AssistantCapabilities().canPlayResponseBuilder, isFalse);
      expect(
        const AssistantCapabilities().canPlayResponseBuilderDebug,
        isFalse,
      );
    });

    test('2 localPlayUi enables builder', () {
      final caps = AssistantCapabilities.localPlayUi();
      expect(caps.canPlayResponseBuilder, isTrue);
      expect(caps.canPlayResponseBuilderDebug, isFalse);
    });

    test('3 factory keeps caps off', () {
      expect(
        AssistantCapabilities.localPlayResponseBuilder().canPlayResponseBuilder,
        isFalse,
      );
    });

    test('4 disabled facade does not run engine', () {
      final h = facade(enabled: false).compose(input());
      expect(h.result.status, PlayResponseCompositionStatus.capabilityDisabled);
      expect(h.result.shouldUseBlueprint, isFalse);
    });

    test('5 insufficient context yields limitations blueprint', () {
      final h = facade().compose(input());
      expect(
        h.result.status,
        PlayResponseCompositionStatus.insufficientContext,
      );
      expect(h.result.shouldUseBlueprint, isTrue);
      expect(h.blueprint!.limitations, isNotEmpty);
    });

    test('6 composed from play context without TL/CMI limitations', () {
      final h = facade().compose(input(context: sampleContext()));
      expect(h.result.status, PlayResponseCompositionStatus.composed);
      expect(
        h.blueprint!.limitations.any((l) => l.code == 'timeline_unavailable'),
        isFalse,
      );
      expect(
        h.blueprint!.limitations.any((l) => l.code == 'insights_unavailable'),
        isFalse,
      );
    });

    test('7 timeline planned but absent → timeline_unavailable', () {
      final h = facade().compose(
        input(
          context: sampleContext(),
          plan: const ['lifecycle', 'executiveTimeline'],
        ),
      );
      expect(
        h.blueprint!.limitations.any((l) => l.code == 'timeline_unavailable'),
        isTrue,
      );
      expect(
        h.blueprint!.limitations.any((l) => l.code == 'insights_unavailable'),
        isFalse,
      );
    });

    test('8 CMI planned but absent → insights_unavailable', () {
      final h = facade().compose(
        input(
          context: sampleContext(),
          plan: const ['lifecycle', 'crossModuleInsights'],
        ),
      );
      expect(
        h.blueprint!.limitations.any((l) => l.code == 'insights_unavailable'),
        isTrue,
      );
    });

    test('9 present timeline → no timeline_unavailable', () {
      final h = facade().compose(
        input(
          context: sampleContext(),
          timeline: sampleTimeline(),
          plan: const ['lifecycle', 'executiveTimeline'],
        ),
      );
      expect(
        h.blueprint!.limitations.any((l) => l.code == 'timeline_unavailable'),
        isFalse,
      );
    });

    test('10 stable digest has fixed expected value', () {
      expect(playResponseStableDigest('hello'), digestHello);
      expect(
        playResponseContentIdFragment('Evento Alpha em preparação'),
        fragEvento,
      );
      expect(playResponseContentIdFragment('Confirmar equipe'), fragConfirmar);
      expect(playResponseContentIdFragment('Energia pendente'), fragEnergia);
    });

    test('11 context item ids use digest not hashCode/position', () {
      final h = facade().compose(input(context: sampleContext()));
      final summary = h.blueprint!.sections
          .firstWhere((s) => s.kind == PlayResponseSectionKind.summary)
          .items
          .single;
      expect(summary.id, 'item|context|summary|$fragEvento');
      expect(summary.originId, isEmpty);
    });

    test('12 reordered summaries keep same ids', () {
      final a = facade().compose(
        input(context: const PlayContext(summaries: ['Alpha', 'Beta'])),
      );
      final b = facade().compose(
        input(context: const PlayContext(summaries: ['Beta', 'Alpha'])),
      );
      final idsA = a.blueprint!.sections
          .firstWhere((s) => s.kind == PlayResponseSectionKind.summary)
          .items
          .map((i) => i.id)
          .toSet();
      final idsB = b.blueprint!.sections
          .firstWhere((s) => s.kind == PlayResponseSectionKind.summary)
          .items
          .map((i) => i.id)
          .toSet();
      expect(idsA, idsB);
      expect(idsA.length, 2);
    });

    test('13 repeated summary collapses to one item', () {
      final h = facade().compose(
        input(
          context: const PlayContext(
            summaries: ['Mesmo resumo', 'Mesmo resumo'],
          ),
        ),
      );
      final items = h.blueprint!.sections
          .firstWhere((s) => s.kind == PlayResponseSectionKind.summary)
          .items;
      expect(items.length, 1);
    });

    test(
      '14 repeated risk collapses; same text across categories stays distinct',
      () {
        final h = facade().compose(
          input(
            context: const PlayContext(
              summaries: ['Energia pendente'],
              risks: ['Energia pendente', 'Energia pendente'],
            ),
          ),
        );
        final summary = h.blueprint!.sections
            .firstWhere((s) => s.kind == PlayResponseSectionKind.summary)
            .items;
        final highlights = h.blueprint!.sections
            .firstWhere((s) => s.kind == PlayResponseSectionKind.highlights)
            .items;
        expect(summary.length, 1);
        expect(highlights.length, 1);
        expect(summary.single.originType, 'playContext.summary');
        expect(highlights.single.originType, 'playContext.risk');
        expect(summary.single.id, isNot(highlights.single.id));
      },
    );

    test('15 same text different canonical IDs stay distinct', () {
      final h = facade().compose(
        input(
          context: sampleContext(),
          timeline: sampleTimeline(
            id1: 'te|a',
            id2: 'te|b',
            at1: DateTime.utc(2026, 7, 24, 10),
            at2: DateTime.utc(2026, 7, 24, 10),
          ),
        ),
      );
      // Force same content via custom timeline with same title/desc
      final tl = ExecutiveTimeline(
        id: 'tl|x',
        generatedAt: now,
        entries: [
          TimelineEntry(
            id: 'te|a',
            title: 'Montagem',
            description: 'Same',
            source: TimelineSource.lifecycle,
            moment: TimelineMoment(at: DateTime.utc(2026, 7, 24, 10)),
            status: TimelineEntryStatus.open,
            priority: TimelinePriority.high,
          ),
          TimelineEntry(
            id: 'te|b',
            title: 'Montagem',
            description: 'Same',
            source: TimelineSource.lifecycle,
            moment: TimelineMoment(at: DateTime.utc(2026, 7, 24, 10)),
            status: TimelineEntryStatus.open,
            priority: TimelinePriority.high,
          ),
        ],
        sections: const [],
        sourcesUsed: const [TimelineSource.lifecycle],
      );
      final composed = facade().compose(
        input(context: sampleContext(), timeline: tl),
      );
      final items = composed.blueprint!.sections
          .firstWhere((s) => s.kind == PlayResponseSectionKind.timeline)
          .items;
      expect(items.length, 2);
      expect(h, isNotNull);
    });

    test('16 same ID merges evidences', () {
      final pack = CrossModuleInsights(
        id: 'cmi|merge',
        generatedAt: now,
        insights: [
          CrossModuleInsight(
            id: 'shared',
            title: 'Montagem',
            description: 'desc',
            relationship: InsightRelationship.readinessGap,
            severity: InsightSeverity.high,
            evidences: const [
              InsightEvidence(
                id: 'ev|1',
                source: InsightSource.lifecycle,
                claim: 'claim-a',
              ),
            ],
            sources: const [InsightSource.lifecycle],
          ),
          CrossModuleInsight(
            id: 'shared',
            title: 'Montagem alt',
            description: 'desc2',
            relationship: InsightRelationship.readinessGap,
            severity: InsightSeverity.medium,
            evidences: const [
              InsightEvidence(
                id: 'ev|2',
                source: InsightSource.preparation,
                claim: 'claim-b',
              ),
            ],
            sources: const [InsightSource.preparation],
          ),
        ],
        groups: const [],
        sourcesUsed: const [InsightSource.lifecycle, InsightSource.preparation],
      );
      final h = facade().compose(
        input(context: sampleContext(), insights: pack),
      );
      final section = h.blueprint!.sections.firstWhere(
        (s) => s.kind == PlayResponseSectionKind.crossModuleInsights,
      );
      expect(section.items.length, 1);
      expect(section.items.single.evidenceRefs.map((e) => e.id).toSet(), {
        'ev|cmi|ev|1',
        'ev|cmi|ev|2',
      });
    });

    test('17 empty originId falls back to normalized text', () {
      final keyA = PlayResponseItem(
        id: '1',
        originType: 'playContext.summary',
        originId: '',
        content: '  Mesmo   Texto  ',
        sortRank: 0,
      ).dedupeKey;
      final keyB = PlayResponseItem(
        id: '2',
        originType: 'playContext.summary',
        originId: '   ',
        content: 'mesmo texto',
        sortRank: 1,
      ).dedupeKey;
      expect(keyA, keyB);
    });

    test(
      '18 deep immutability — mutating source lists does not change models',
      () {
        final sectionsMut = <PlayResponseSection>[
          PlayResponseSection(
            id: 'sec|summary',
            kind: PlayResponseSectionKind.summary,
            items: [
              PlayResponseItem(
                id: 'item|1',
                originType: 'playContext.summary',
                originId: '',
                content: 'A',
                sortRank: 0,
              ),
            ],
          ),
        ];
        final limsMut = <PlayResponseLimitation>[
          const PlayResponseLimitation(
            id: 'lim|1',
            code: 'insufficient_context',
            message: 'x',
          ),
        ];
        final bp = PlayResponseBlueprint(
          id: 'bp',
          sections: sectionsMut,
          limitations: limsMut,
        );
        sectionsMut.clear();
        limsMut.clear();
        expect(bp.sections, hasLength(1));
        expect(bp.limitations, hasLength(1));

        final planMut = <String>['lifecycle'];
        final inp = PlayResponseCompositionInput(
          intentTypeName: 'unknown',
          sourceText: 'x',
          planModuleIds: planMut,
        );
        planMut.add('executiveTimeline');
        expect(inp.planModuleIds, ['lifecycle']);
      },
    );

    test('19 deep immutability — exposed lists reject mutation', () {
      final bp = PlayResponseBlueprint(
        id: 'bp',
        sections: [
          PlayResponseSection(
            id: 'sec|summary',
            kind: PlayResponseSectionKind.summary,
            items: [
              PlayResponseItem(
                id: 'item|1',
                originType: 'playContext.summary',
                originId: '',
                content: 'A',
                sortRank: 0,
                evidenceRefs: const [
                  PlayResponseEvidenceRef(
                    id: 'ev|1',
                    sourceType: 'x',
                    sourceId: 'y',
                    claim: 'z',
                  ),
                ],
              ),
            ],
          ),
        ],
        limitations: const [
          PlayResponseLimitation(
            id: 'lim|1',
            code: 'insufficient_context',
            message: 'x',
          ),
        ],
      );
      expect(() => bp.sections.add(bp.sections.first), throwsUnsupportedError);
      expect(
        () => bp.limitations.add(bp.limitations.first),
        throwsUnsupportedError,
      );
      expect(
        () => bp.sections.first.items.add(bp.sections.first.items.first),
        throwsUnsupportedError,
      );
      expect(
        () => bp.sections.first.items.first.evidenceRefs.add(
          bp.sections.first.items.first.evidenceRefs.first,
        ),
        throwsUnsupportedError,
      );
    });

    test('20 sort: same priority → newer recency first → id tiebreak', () {
      final older = DateTime.utc(2026, 7, 24, 8);
      final newer = DateTime.utc(2026, 7, 24, 18);
      final tl = ExecutiveTimeline(
        id: 'tl|sort',
        generatedAt: now,
        entries: [
          TimelineEntry(
            id: 'te|old',
            title: 'Old',
            description: 'd',
            source: TimelineSource.lifecycle,
            moment: TimelineMoment(at: older),
            status: TimelineEntryStatus.open,
            priority: TimelinePriority.high,
          ),
          TimelineEntry(
            id: 'te|new',
            title: 'New',
            description: 'd',
            source: TimelineSource.lifecycle,
            moment: TimelineMoment(at: newer),
            status: TimelineEntryStatus.open,
            priority: TimelinePriority.high,
          ),
        ],
        sections: const [],
        sourcesUsed: const [TimelineSource.lifecycle],
      );
      final h = facade().compose(input(timeline: tl));
      final ids = h.blueprint!.sections
          .firstWhere((s) => s.kind == PlayResponseSectionKind.timeline)
          .items
          .map((i) => i.originId)
          .toList();
      expect(ids.first, 'te|new');
      expect(ids.last, 'te|old');
    });

    test('21 PlayModuleId has no playResponseBuilder', () {
      expect(
        PlayModuleId.values.map((m) => m.name),
        isNot(contains('playResponseBuilder')),
      );
    });

    test('22 planner never schedules response builder', () {
      final plan = LocalPlaySessionPlanner(clock: clock).buildPlan(
        const PlayIntent(
          id: 'i1',
          sourceText: 'Mostrar insights entre módulos e timeline',
          intentTypeName: 'unknown',
        ),
      );
      expect(plan.moduleIds, isNot(contains('playResponseBuilder')));
    });

    test('23 pipeline calls facade once per turn', () async {
      final counting = LocalPlayResponseBuilderFacade(
        canPlayResponseBuilder: true,
        clock: clock,
      );
      final pipeline = PlayLocalPipeline(
        capabilities: AssistantCapabilities.localPlayUi(),
        clock: clock,
        playResponseBuilderFacade: counting,
      );
      await pipeline.process('Resumir situação do evento Alpha');
      expect(counting.composeCalls, 1);
    });

    test('24 legacy path when capability off', () async {
      final caps = AssistantCapabilities.localPlayUi().copyWith(
        canPlayResponseBuilder: false,
      );
      final result = await PlayLocalPipeline(
        capabilities: caps,
        clock: clock,
        playResponseBuilderFacade: LocalPlayResponseBuilderFacade(
          canPlayResponseBuilder: false,
          clock: clock,
        ),
      ).process('Consulta estado operacional');
      expect(result.playResponseBuilderMetrics?.capabilityDisabled, isTrue);
      expect(result.replyText.contains('Limitações de contexto'), isFalse);
    });

    test('25 proposal + PlayContext keeps legacy and FEATURE-014', () async {
      final result = await PlayLocalPipeline(
        capabilities: AssistantCapabilities.localPlayUi(),
        clock: clock,
      ).process('Falta alguma informação para a proposta? cliente: Acme');
      // FASE CONVERSACIONAL — the internal module name ("Proposal Copilot") was
      // replaced by the user-facing wording ("Proposta"); the FEATURE-014
      // substance is still there.
      expect(result.replyText, contains('Proposta'));
      expect(result.replyText, contains('pendências'));
      expect(result.playResponseBuilderMetrics, isNotNull);
    });

    test('26 debug off → no blueprint content in debug VM', () async {
      final caps = AssistantCapabilities.localPlayUi(); // debug false
      expect(caps.canPlayResponseBuilderDebug, isFalse);
      final result = await PlayLocalPipeline(
        capabilities: caps,
        clock: clock,
      ).process('Falta alguma informação para a proposta? cliente: Acme');
      final vm = result.playResponseBuilder;
      expect(vm, isNotNull);
      expect(vm!.enabled, isFalse);
      expect(vm.blueprintId, isNull);
      expect(vm.itemLines, isEmpty);
      expect(vm.limitationCodes, isEmpty);
      expect(result.playResponseBuilderMetrics, isNotNull);
      expect(
        result.playResponseBuilderMetrics!.composed ||
            result.playResponseBuilderMetrics!.insufficientContext,
        isTrue,
      );
    });

    test('27 debug off metrics still recorded in controller', () async {
      final observer = CollectingPlayUiObserver();
      final c = PlayConversationController(
        capabilities: AssistantCapabilities.localPlayUi(),
        clock: clock,
        observer: observer,
      );
      await c.send('Falta alguma informação para a proposta? cliente: Acme');
      expect(c.playResponseBuilder?.enabled, isFalse);
      expect(observer.records.last.responsesComposed, greaterThanOrEqualTo(1));
    });

    test('28 debug on exposes panel content', () async {
      final result = await PlayLocalPipeline(
        capabilities: AssistantCapabilities.localPlayUi(demoFriendly: true),
        clock: clock,
      ).process('Falta alguma informação para a proposta? cliente: Acme');
      expect(result.playResponseBuilder?.enabled, isTrue);
      expect(result.playResponseBuilder?.statusLabel, isNotNull);
    });

    test('29 debug flag does not change blueprint/reply', () async {
      final base = AssistantCapabilities.localPlayUi();
      final off = await PlayLocalPipeline(
        capabilities: base.copyWith(canPlayResponseBuilderDebug: false),
        clock: clock,
      ).process('Falta alguma informação para a proposta? cliente: Acme');
      final on = await PlayLocalPipeline(
        capabilities: base.copyWith(canPlayResponseBuilderDebug: true),
        clock: clock,
      ).process('Falta alguma informação para a proposta? cliente: Acme');
      expect(off.replyText, on.replyText);
      expect(
        off.playResponseBuilderMetrics!.toDeterministicMap(),
        on.playResponseBuilderMetrics!.toDeterministicMap(),
      );
      expect(off.playResponseBuilder!.enabled, isFalse);
      expect(on.playResponseBuilder!.enabled, isTrue);
    });

    test('30 turno genérico sem contexto operacional → fallback conversacional '
        '(nunca limitações estruturais), com métricas do response builder '
        'preservadas', () async {
      final result = await PlayLocalPipeline(
        capabilities: AssistantCapabilities.localPlayUi().copyWith(
          canPlayOrchestrator: false,
          canProposalCopilot: false,
          canCommercialCopilot: false,
          canOperationalIntelligence: false,
          canEventLifecycle: false,
          canDailyOperations: false,
          canEventPreparation: false,
          canEventBrain: false,
          canExecutiveTimeline: false,
          canCrossModuleInsights: false,
        ),
        clock: clock,
      ).process('consulta genérica sem contexto');
      // O response builder ainda detecta a ausência de itens selecionáveis.
      expect(result.playResponseBuilderMetrics?.insufficientContext, isTrue);
      // Conversa casual: a resposta é o fallback conversacional do DJ PRO e
      // nunca o relatório estrutural de limitações.
      expect(result.replyText, contains('DJ PRO AI'));
      expect(result.replyText, isNot(contains('Limitações de contexto')));
      expect(result.replyText, isNot(contains('Fontes presentes')));
      expect(result.replyText, isNot(contains('Nenhuma ação automática')));
    });

    test('31 internalFallback on engine failure', () {
      final f = facade(engine: _ThrowingEngine());
      final h = f.compose(input(context: sampleContext()));
      expect(h.result.status, PlayResponseCompositionStatus.internalFallback);
      expect(f.compositionFallbacks, 1);
    });

    test('32 LocalAssistantResponseBuilder.labelForIntent unchanged', () {
      expect(
        LocalAssistantResponseBuilder.labelForIntent(
          AssistantIntentType.checkSchedule,
        ),
        isNotEmpty,
      );
      expect(
        LocalAssistantResponseBuilder.labelForIntent(
          AssistantIntentType.readQuote,
        ),
        'consulta de orçamento',
      );
    });

    test('33 observation never logs message content', () {
      final obs = CollectingPlayResponseBuilderObserver();
      facade(observer: obs).compose(input(context: sampleContext()));
      expect(
        obs.records.single.toDeterministicMap()['logsMessageContent'],
        isFalse,
      );
    });

    test('34 domain does not build replyText', () {
      final h = facade().compose(input(context: sampleContext()));
      expect(h.toDeterministicMap().containsKey('replyText'), isFalse);
    });

    test('35 blueprint never creates actions', () {
      final h = facade().compose(input(context: sampleContext()));
      expect(h.toDeterministicMap()['createsAction'], isFalse);
    });
  });
}
