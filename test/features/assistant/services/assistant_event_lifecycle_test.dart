import 'package:eventpro/features/assistant/domain/lifecycle/lifecycle.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('FEATURE-005 Event Lifecycle Copilot', () {
    final now = DateTime.utc(2026, 7, 23, 16);
    DateTime clock() => now;

    LocalLifecycleEngine engine() => LocalLifecycleEngine(clock: clock);

    Map<String, Object?> startingFields() => {
      'client': 'Acme',
      'event': 'Kickoff',
    };

    Map<String, Object?> planningFields() => {
      'client': 'Acme',
      'event': 'Gala',
      'venue': 'Centro',
      'date': '2026-09-01',
      'time': '19:00',
      'owner': 'Maria',
      'phase': 'PLANNING',
    };

    Map<String, Object?> setupFields() => {
      ...planningFields(),
      'power': '63A',
      'team': '4 técnicos',
      'equipment': 'PA+LED',
      'setup': '08:00',
      'phase': 'SETUP',
    };

    test('1 capability default false', () {
      expect(const AssistantCapabilities().canEventLifecycle, isFalse);
    });

    test('2 phases cover required kinds', () {
      expect(EventPhaseKind.values.length, 13);
      expect(EventPhaseKind.lead.labelPt, 'LEAD');
      expect(EventPhaseKind.closed.labelPt, 'CLOSED');
    });

    test('3 status labels', () {
      expect(EventLifecycleStatus.blocked.labelPt, 'BLOCKED');
      expect(EventLifecycleStatus.inProgress.labelPt, 'IN_PROGRESS');
    });

    test('4 starting event → lead/discovery + blockers', () {
      final snap = engine().buildSnapshot(
        LifecycleAnalyzeInput(
          sourceText: 'Como está meu evento?',
          proposedFields: startingFields(),
          capabilityEnabled: true,
        ),
        at: now,
      )!;
      expect(
        snap.lifecycle.currentPhase == EventPhaseKind.lead ||
            snap.lifecycle.currentPhase == EventPhaseKind.discovery,
        isTrue,
      );
      expect(snap.blockers, isNotEmpty);
      expect(snap.progress.overallPercent, lessThan(60));
    });

    test('5 planning event → planning phase', () {
      final snap = engine().buildSnapshot(
        LifecycleAnalyzeInput(
          sourceText: 'Como está meu evento? planejamento',
          proposedFields: planningFields(),
          capabilityEnabled: true,
        ),
        at: now,
      )!;
      expect(snap.lifecycle.currentPhase, EventPhaseKind.planning);
      expect(snap.progress.planningPercent, greaterThan(0));
    });

    test('6 near execution → setup phase', () {
      final snap = engine().buildSnapshot(
        LifecycleAnalyzeInput(
          sourceText: 'Estamos atrasados na montagem?',
          proposedFields: setupFields(),
          capabilityEnabled: true,
        ),
        at: now,
      )!;
      expect(snap.lifecycle.currentPhase, EventPhaseKind.setup);
    });

    test('7 progress uses only known dimensions', () {
      final snap = engine().buildSnapshot(
        LifecycleAnalyzeInput(
          sourceText: 'Como está meu evento?',
          proposedFields: planningFields(),
          commercialPercent: 90,
          operationalPercent: 80,
          proposalPercent: 100,
          checklistPercent: 70,
          capabilityEnabled: true,
        ),
        at: now,
      )!;
      expect(snap.progress.commercialPercent, 90);
      expect(snap.progress.operationalPercent, 80);
      expect(snap.progress.proposalPercent, 100);
      expect(snap.progress.checklistPercent, 70);
    });

    test('8 blockers always justified', () {
      final snap = engine().buildSnapshot(
        const LifecycleAnalyzeInput(
          sourceText: 'Existe algum bloqueio?',
          capabilityEnabled: true,
        ),
        at: now,
      )!;
      expect(snap.blockers, isNotEmpty);
      expect(snap.blockers.every((b) => b.reason.isNotEmpty), isTrue);
    });

    test('9 dependencies are non-fictional set', () {
      final snap = engine().buildSnapshot(
        LifecycleAnalyzeInput(
          sourceText: 'Qual o próximo passo?',
          proposedFields: setupFields(),
          capabilityEnabled: true,
        ),
        at: now,
      )!;
      expect(snap.dependencies, isNotEmpty);
      expect(
        snap.dependencies.any((d) => d.reason.contains('Energia depende')),
        isTrue,
      );
    });

    test('10 milestones include required titles', () {
      final snap = engine().buildSnapshot(
        LifecycleAnalyzeInput(
          sourceText: 'Como está meu evento?',
          proposedFields: planningFields(),
          capabilityEnabled: true,
        ),
        at: now,
      )!;
      final titles = snap.milestones.map((m) => m.title).toSet();
      expect(titles.contains('Lead criado'), isTrue);
      expect(titles.contains('Proposta pronta'), isTrue);
      expect(titles.contains('Evento encerrado'), isTrue);
    });

    test('11 next action is single prioritized string', () {
      final snap = engine().buildSnapshot(
        const LifecycleAnalyzeInput(
          sourceText: 'Qual o próximo passo?',
          capabilityEnabled: true,
        ),
        at: now,
      )!;
      expect(snap.nextAction.label, isNotEmpty);
      expect(snap.nextAction.toDeterministicMap()['executes'], isFalse);
    });

    test('12 health levels from known risks/blockers', () {
      final snap = engine().buildSnapshot(
        const LifecycleAnalyzeInput(
          sourceText: 'Como está meu evento?',
          capabilityEnabled: true,
        ),
        at: now,
      )!;
      expect(EventHealthLevel.values.contains(snap.health.level), isTrue);
      expect(snap.health.score, inInclusiveRange(0, 100));
    });

    test('13 facade disabled returns null', () {
      final facade = LocalLifecycleFacade(
        clock: clock,
        canEventLifecycle: false,
      );
      final handoff = facade.analyze(
        sourceText: 'Como está meu evento?',
        enrichFromUpstream: false,
      );
      expect(handoff.snapshot, isNull);
      expect(handoff.toDeterministicMap()['altersErp'], isFalse);
      expect(handoff.toDeterministicMap()['changesPhase'], isFalse);
    });

    test('14 facade observation counters', () {
      final observer = CollectingLifecycleObserver();
      final facade = LocalLifecycleFacade(
        clock: clock,
        canEventLifecycle: true,
        observer: observer,
      );
      facade.markOpened();
      facade.analyze(
        sourceText: 'Como está meu evento?',
        proposedFields: startingFields(),
        enrichFromUpstream: false,
      );
      facade.markTimelineViewed();
      facade.markHealthViewed();
      facade.markBlockersViewed();
      facade.markNextActionViewed();
      final last = observer.records.last;
      expect(last.lifecycleOpened, greaterThan(0));
      expect(last.summaryGenerated, greaterThan(0));
      expect(last.timelineViewed, greaterThan(0));
      expect(last.toDeterministicMap().containsKey('message'), isFalse);
    });

    test('15 localPlayUi enables lifecycle + catalog safety flags', () {
      expect(AssistantCapabilities.localPlayUi().canEventLifecycle, isTrue);
      expect(
        AssistantCapabilities.localEventLifecycle().canEventLifecycle,
        isFalse,
      );
      final snap = engine().buildSnapshot(
        LifecycleAnalyzeInput(
          sourceText: 'Como está meu evento?',
          proposedFields: setupFields(),
          capabilityEnabled: true,
        ),
        at: now,
      )!;
      final map = snap.toDeterministicMap();
      expect(map['createsQuote'], isFalse);
      expect(map['createsContract'], isFalse);
      expect(map['firesSafeAction'], isFalse);
      expect(map['movesWorkflow'], isFalse);
      expect(map['changesPhase'], isFalse);
    });
  });
}
