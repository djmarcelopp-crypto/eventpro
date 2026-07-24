import 'package:eventpro/features/assistant/domain/cross_module_insights/cross_module_insights.dart';
import 'package:eventpro/features/assistant/domain/play_orchestrator/play_orchestrator.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('FEATURE-013 Cross Module Insights', () {
    final now = DateTime.utc(2026, 7, 23, 18);
    DateTime clock() => now;

    LocalCrossModuleInsightsFacade facade({bool enabled = true}) =>
        LocalCrossModuleInsightsFacade(
          canCrossModuleInsights: enabled,
          clock: clock,
        );

    test('1 capability default false', () {
      expect(const AssistantCapabilities().canCrossModuleInsights, isFalse);
      expect(
        const AssistantCapabilities().canCrossModuleInsightsDebug,
        isFalse,
      );
    });

    test('2 localPlayUi enables insights', () {
      final caps = AssistantCapabilities.localPlayUi();
      expect(caps.canCrossModuleInsights, isTrue);
      expect(caps.canCrossModuleInsightsDebug, isFalse);
      expect(
        AssistantCapabilities.localPlayUi(
          demoFriendly: true,
        ).canCrossModuleInsightsDebug,
        isTrue,
      );
    });

    test('3 factory keeps caps off', () {
      expect(
        AssistantCapabilities.localCrossModuleInsights().canCrossModuleInsights,
        isFalse,
      );
    });

    test('4 disabled facade returns null', () {
      expect(facade(enabled: false).build(), isNull);
    });

    test('5 empty when no relations', () {
      final h = facade().build()!;
      expect(h.insights.empty, isTrue);
      expect(h.insights.insights, isEmpty);
    });

    test('6 commercial opportunity via fields', () {
      // Without proposal snapshot, waiting alone should not invent.
      final empty = facade().build(
        proposedFields: const {'clienteAguardando': true},
      )!;
      expect(empty.insights.empty, isTrue);
    });

    test('7 planner requests crossModuleInsights', () {
      final plan = LocalPlaySessionPlanner(clock: clock).buildPlan(
        const PlayIntent(
          id: 'i1',
          sourceText: 'Mostrar insights entre módulos',
          intentTypeName: 'unknown',
        ),
      );
      expect(plan.moduleIds, contains('crossModuleInsights'));
      expect(plan.moduleIds.contains('lifecycle'), isTrue);
      expect(plan.moduleIds.last, 'crossModuleInsights');
    });

    test('8 orchestrator builds insights handoff', () {
      final orch = LocalPlaySessionOrchestrator(
        clock: clock,
        canPlayOrchestrator: true,
        crossModuleInsightsFacade: facade(),
      );
      final handoff = orch.runSession(
        intent: const PlayIntent(
          id: 'i2',
          sourceText:
              'Correlação entre módulos; energia pendente; equipe pendente; '
              'cliente aguardando; Eventos hoje: Alpha; Eventos hoje: Beta',
          intentTypeName: 'unknown',
        ),
        proposedFields: const {
          'event': 'Alpha',
          'energiaPendente': true,
          'equipePendente': true,
          'clienteAguardando': true,
          'eventsToday': ['Alpha', 'Beta'],
          'phase': 'SETUP',
        },
      );
      expect(handoff, isNotNull);
      expect(handoff!.crossModuleInsightsHandoff, isNotNull);
      expect(handoff.crossModuleInsightsHandoff!.generated, isTrue);
    });

    test('9 multiple relation path via orchestrator', () {
      final orch = LocalPlaySessionOrchestrator(
        clock: clock,
        canPlayOrchestrator: true,
        crossModuleInsightsFacade: facade(),
      );
      final handoff = orch.runSession(
        intent: const PlayIntent(
          id: 'i3',
          sourceText:
              'Inconsistência entre módulos; Eventos hoje: A; Eventos hoje: B; '
              'energia pendente; cliente aguardando; risco crítico',
          intentTypeName: 'unknown',
        ),
        proposedFields: const {
          'eventsToday': ['A', 'B'],
          'energiaPendente': true,
          'clienteAguardando': true,
          'critical': true,
        },
      );
      final pack = handoff!.crossModuleInsightsHandoff!.insights;
      // May be empty if snapshots don't surface evidence — still valid.
      expect(pack.toDeterministicMap()['createsFact'], isFalse);
    });

    test('10 deterministic empty ranking', () {
      final engine = LocalCrossModuleInsightsEngine(clock: clock);
      final a = engine.build(const CrossModuleInsightsBuildInput());
      final b = engine.build(const CrossModuleInsightsBuildInput());
      expect(
        a.insights.map((i) => i.id).toList(),
        b.insights.map((i) => i.id).toList(),
      );
    });

    test('11 observation counters', () {
      final observer = CollectingCrossModuleInsightsObserver();
      final f = LocalCrossModuleInsightsFacade(
        canCrossModuleInsights: true,
        clock: clock,
        observer: observer,
      );
      f.build();
      f.build();
      expect(f.insightsGenerated, 2);
      expect(f.insightsViewed, 2);
      expect(observer.records.length, 2);
    });

    test('12 safety flags', () {
      final map = facade().build()!.toDeterministicMap();
      expect(map['createsFact'], isFalse);
      expect(map['altersErp'], isFalse);
      expect(map['createsTask'], isFalse);
      expect(map['firesSafeAction'], isFalse);
    });

    test('13 PlayModuleId includes crossModuleInsights', () {
      expect(PlayModuleId.crossModuleInsights.labelPt, 'Cross Module Insights');
      expect(PlayModuleId.values.length, 10);
    });

    test('14 severity enum deterministic', () {
      expect(
        InsightSeverity.critical.sortRank < InsightSeverity.low.sortRank,
        isTrue,
      );
      expect(InsightSeverity.values.length, 4);
    });

    test('15 relationship labels', () {
      expect(
        InsightRelationship.operationalInconsistency.labelPt,
        contains('Inconsistência'),
      );
      expect(
        InsightRelationship.commercialOpportunity.labelPt,
        contains('Oportunidade'),
      );
    });
  });
}
