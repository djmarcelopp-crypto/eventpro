import 'package:eventpro/features/assistant/domain/play_orchestrator/play_orchestrator.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('FEATURE-010 PLAY Session Orchestrator', () {
    final now = DateTime.utc(2026, 7, 23, 18);
    DateTime clock() => now;

    LocalPlaySessionPlanner planner() => LocalPlaySessionPlanner(clock: clock);

    test('1 capability default false', () {
      expect(const AssistantCapabilities().canPlayOrchestrator, isFalse);
      expect(const AssistantCapabilities().canPlayOrchestratorDebug, isFalse);
    });

    test('2 plan kinds', () {
      expect(PlayPlanKind.sequential.labelPt, 'Sequential');
      expect(PlayPlanKind.values.length, 4);
    });

    test('3 simple single daily plan', () {
      final plan = planner().buildPlan(
        const PlayIntent(
          id: 'i1',
          sourceText: 'Como está meu dia?',
          intentTypeName: 'unknown',
        ),
      );
      expect(plan.kind, PlayPlanKind.single);
      expect(plan.moduleIds, ['daily']);
    });

    test('4 montagem sequential plan', () {
      final plan = planner().buildPlan(
        const PlayIntent(
          id: 'i2',
          sourceText: 'Posso começar a montagem?',
          intentTypeName: 'unknown',
        ),
      );
      expect(plan.kind, PlayPlanKind.sequential);
      expect(plan.moduleIds, ['lifecycle', 'preparation', 'daily', 'brain']);
    });

    test('5 parallel plan', () {
      final plan = planner().buildPlan(
        const PlayIntent(
          id: 'i3',
          sourceText: 'Consulta paralela comercial',
          intentTypeName: 'unknown',
        ),
      );
      expect(plan.kind, PlayPlanKind.parallel);
      expect(plan.moduleIds.toSet().length, plan.moduleIds.length);
      expect(plan.moduleIds, containsAll(['daily', 'commercial', 'proposal']));
    });

    test('6 no duplicate modules', () {
      final plan = planner().buildPlan(
        const PlayIntent(
          id: 'i4',
          sourceText: 'Existe algum bloqueio?',
          intentTypeName: 'unknown',
        ),
      );
      expect(plan.moduleIds.toSet().length, plan.moduleIds.length);
    });

    test('7 merged executive plan', () {
      final plan = planner().buildPlan(
        const PlayIntent(
          id: 'i5',
          sourceText: 'Qual é a situação geral?',
          intentTypeName: 'unknown',
        ),
      );
      expect(plan.kind, PlayPlanKind.merged);
      expect(plan.moduleIds, contains('brain'));
    });

    test('8 orchestrator disabled returns null', () {
      final orch = LocalPlaySessionOrchestrator(
        clock: clock,
        canPlayOrchestrator: false,
      );
      final handoff = orch.runSession(
        intent: const PlayIntent(
          id: 'i',
          sourceText: 'Como está meu dia?',
          intentTypeName: 'unknown',
        ),
      );
      expect(handoff, isNull);
    });

    test('9 orchestrator simple execution', () {
      final orch = LocalPlaySessionOrchestrator(
        clock: clock,
        canPlayOrchestrator: true,
      );
      final handoff = orch.runSession(
        intent: const PlayIntent(
          id: 'i',
          sourceText: 'Como está meu dia?',
          intentTypeName: 'unknown',
        ),
      )!;
      expect(handoff.execution.modulesExecuted, contains('daily'));
      expect(
        handoff.execution.toDeterministicMap()['executesActions'],
        isFalse,
      );
      expect(handoff.session.status, PlaySessionStatus.completed);
    });

    test('10 multi sequential execution', () {
      final orch = LocalPlaySessionOrchestrator(
        clock: clock,
        canPlayOrchestrator: true,
      );
      final handoff = orch.runSession(
        intent: const PlayIntent(
          id: 'i',
          sourceText: 'Posso iniciar a montagem?',
          intentTypeName: 'unknown',
        ),
      )!;
      expect(handoff.plan.kind, PlayPlanKind.sequential);
      expect(handoff.execution.modulesExecuted.length, greaterThanOrEqualTo(3));
    });

    test('11 parallel execution', () {
      final orch = LocalPlaySessionOrchestrator(
        clock: clock,
        canPlayOrchestrator: true,
      );
      final handoff = orch.runSession(
        intent: const PlayIntent(
          id: 'i',
          sourceText: 'Consulta paralela',
          intentTypeName: 'unknown',
        ),
      )!;
      expect(handoff.plan.kind, PlayPlanKind.parallel);
      expect(handoff.context.modulesConsulted, isNotEmpty);
    });

    test('12 context merge safety', () {
      final orch = LocalPlaySessionOrchestrator(
        clock: clock,
        canPlayOrchestrator: true,
      );
      final handoff = orch.runSession(
        intent: const PlayIntent(
          id: 'i',
          sourceText: 'Qual é a situação geral?',
          intentTypeName: 'unknown',
        ),
      )!;
      final map = handoff.context.toDeterministicMap();
      expect(map['altersErp'], isFalse);
      expect(map['persists'], isFalse);
    });

    test('13 observation counters', () {
      final observer = CollectingPlayOrchestratorObserver();
      final orch = LocalPlaySessionOrchestrator(
        clock: clock,
        canPlayOrchestrator: true,
        observer: observer,
      );
      orch.runSession(
        intent: const PlayIntent(
          id: 'i',
          sourceText: 'Como está meu dia?',
          intentTypeName: 'unknown',
        ),
      );
      final last = observer.records.last;
      expect(last.sessionStarted, greaterThan(0));
      expect(last.planBuilt, greaterThan(0));
      expect(last.modulesExecuted, greaterThan(0));
      expect(last.contextMerged, greaterThan(0));
      expect(last.sessionCompleted, greaterThan(0));
      expect(last.toDeterministicMap().containsKey('message'), isFalse);
    });

    test('14 session safety flags', () {
      final orch = LocalPlaySessionOrchestrator(
        clock: clock,
        canPlayOrchestrator: true,
      );
      final handoff = orch.runSession(
        intent: const PlayIntent(
          id: 'i',
          sourceText: 'Consulta múltipla do evento',
          intentTypeName: 'unknown',
        ),
      )!;
      final map = handoff.toDeterministicMap();
      expect(map['altersErp'], isFalse);
      expect(map['createsTask'], isFalse);
      expect(map['firesSafeAction'], isFalse);
    });

    test('15 localPlayUi enables orchestrator', () {
      expect(AssistantCapabilities.localPlayUi().canPlayOrchestrator, isTrue);
      expect(
        AssistantCapabilities.localPlayUi().canPlayOrchestratorDebug,
        isFalse,
      );
      expect(
        AssistantCapabilities.localPlayUi(
          demoFriendly: true,
        ).canPlayOrchestratorDebug,
        isTrue,
      );
      expect(
        AssistantCapabilities.localPlayOrchestrator().canPlayOrchestrator,
        isFalse,
      );
    });
  });
}
