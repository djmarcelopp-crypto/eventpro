import 'package:eventpro/features/assistant/domain/executive_timeline/executive_timeline.dart';
import 'package:eventpro/features/assistant/domain/play_orchestrator/play_orchestrator.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('FEATURE-012 Executive Timeline', () {
    final now = DateTime.utc(2026, 7, 23, 18);
    DateTime clock() => now;

    LocalExecutiveTimelineFacade facade({bool enabled = true}) =>
        LocalExecutiveTimelineFacade(
          canExecutiveTimeline: enabled,
          clock: clock,
        );

    test('1 capability default false', () {
      expect(const AssistantCapabilities().canExecutiveTimeline, isFalse);
      expect(const AssistantCapabilities().canExecutiveTimelineDebug, isFalse);
    });

    test('2 localPlayUi enables timeline', () {
      final caps = AssistantCapabilities.localPlayUi();
      expect(caps.canExecutiveTimeline, isTrue);
      expect(caps.canExecutiveTimelineDebug, isFalse);
      expect(
        AssistantCapabilities.localPlayUi(
          demoFriendly: true,
        ).canExecutiveTimelineDebug,
        isTrue,
      );
    });

    test('3 localExecutiveTimeline factory keeps caps off', () {
      expect(
        AssistantCapabilities.localExecutiveTimeline().canExecutiveTimeline,
        isFalse,
      );
    });

    test('4 disabled facade returns null', () {
      expect(facade(enabled: false).build(), isNull);
    });

    test('5 empty timeline when no sources', () {
      final h = facade().build()!;
      expect(h.timeline.empty, isTrue);
      expect(h.timeline.entries, isEmpty);
      expect(h.generated, isTrue);
      expect(h.sorted, isTrue);
    });

    test('6 simple agenda entries', () {
      final h = facade().build(
        proposedFields: const {
          'eventsToday': ['Ensaio Alpha', 'Montagem Beta'],
        },
      )!;
      expect(h.timeline.entries.length, greaterThanOrEqualTo(2));
      expect(h.timeline.sourcesUsed, contains(TimelineSource.agenda));
    });

    test('7 planner requests executiveTimeline module', () {
      final plan = LocalPlaySessionPlanner(clock: clock).buildPlan(
        const PlayIntent(
          id: 'i1',
          sourceText: 'Mostrar linha do tempo do evento',
          intentTypeName: 'unknown',
        ),
      );
      expect(plan.moduleIds, contains('executiveTimeline'));
      expect(plan.moduleIds.first, 'lifecycle');
      expect(plan.moduleIds.last, 'executiveTimeline');
    });

    test('8 orchestrator builds timeline from modules', () {
      final orch = LocalPlaySessionOrchestrator(
        clock: clock,
        canPlayOrchestrator: true,
        executiveTimelineFacade: facade(),
      );
      final handoff = orch.runSession(
        intent: const PlayIntent(
          id: 'i2',
          sourceText: 'Linha do tempo; Evento: Alpha; Equipe: Norte',
          intentTypeName: 'unknown',
        ),
        proposedFields: const {
          'event': 'Alpha',
          'team': 'Norte',
          'eventsToday': ['Alpha'],
        },
      );
      expect(handoff, isNotNull);
      expect(handoff!.executiveTimelineHandoff, isNotNull);
      expect(handoff.executiveTimelineHandoff!.timeline.entries, isNotEmpty);
    });

    test('9 deterministic sort stable', () {
      final engine = LocalExecutiveTimelineEngine(clock: clock);
      final a = engine.build(
        const ExecutiveTimelineBuildInput(agendaLabels: ['Zulu', 'Alpha']),
      );
      final b = engine.build(
        const ExecutiveTimelineBuildInput(agendaLabels: ['Zulu', 'Alpha']),
      );
      expect(
        a.entries.map((e) => e.title).toList(),
        b.entries.map((e) => e.title).toList(),
      );
    });

    test('10 dedupe by source+time+title', () {
      final engine = LocalExecutiveTimelineEngine(clock: clock);
      final tl = engine.build(
        const ExecutiveTimelineBuildInput(agendaLabels: ['Alpha', 'Alpha']),
      );
      expect(tl.entries.where((e) => e.title == 'Alpha').length, 1);
    });

    test('11 sort order date then priority', () {
      final engine = LocalExecutiveTimelineEngine(clock: clock);
      final tl = engine.build(
        ExecutiveTimelineBuildInput(
          agendaLabels: const ['A'],
          proposedFields: const {
            'eventsToday': ['B'],
          },
        ),
      );
      for (var i = 1; i < tl.entries.length; i++) {
        final prev = tl.entries[i - 1];
        final cur = tl.entries[i];
        final cmp = prev.moment.dateKey.compareTo(cur.moment.dateKey);
        expect(cmp <= 0, isTrue);
        if (cmp == 0) {
          final t = prev.moment.timeKey.compareTo(cur.moment.timeKey);
          expect(t <= 0, isTrue);
        }
      }
    });

    test('12 observation counters', () {
      final observer = CollectingExecutiveTimelineObserver();
      final f = LocalExecutiveTimelineFacade(
        canExecutiveTimeline: true,
        clock: clock,
        observer: observer,
      );
      f.build(agendaLabels: const ['A']);
      f.build(agendaLabels: const ['B']);
      expect(f.timelineGenerated, 2);
      expect(f.timelineSorted, 2);
      expect(f.timelineViewed, 2);
      expect(observer.records.length, 2);
    });

    test('13 safety flags', () {
      final map = facade()
          .build(agendaLabels: const ['A'])!
          .toDeterministicMap();
      expect(map['altersAgenda'], isFalse);
      expect(map['createsFact'], isFalse);
      expect(map['executes'], isFalse);
    });

    test('14 merged flag when multiple sources', () {
      final orch = LocalPlaySessionOrchestrator(
        clock: clock,
        canPlayOrchestrator: true,
        executiveTimelineFacade: facade(),
      );
      final handoff = orch.runSession(
        intent: const PlayIntent(
          id: 'i3',
          sourceText: 'Cronologia do evento',
          intentTypeName: 'unknown',
        ),
        proposedFields: const {
          'event': 'Alpha',
          'eventsToday': ['Show'],
        },
      );
      expect(handoff!.executiveTimelineHandoff!.merged, isTrue);
    });

    test('15 PlayModuleId includes executiveTimeline', () {
      expect(PlayModuleId.executiveTimeline.labelPt, 'Executive Timeline');
      expect(PlayModuleId.values.length, 10);
    });
  });
}
