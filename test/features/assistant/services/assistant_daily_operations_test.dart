import 'package:eventpro/features/assistant/domain/daily_operations/daily_operations.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('FEATURE-006 Daily Operations Copilot', () {
    final now = DateTime.utc(2026, 7, 23, 18);
    DateTime clock() => now;

    LocalDailyOperationsEngine engine() =>
        LocalDailyOperationsEngine(clock: clock);

    test('1 capability default false', () {
      expect(const AssistantCapabilities().canDailyOperations, isFalse);
    });

    test('2 priority levels', () {
      expect(DailyPriorityLevel.critical.labelPt, 'CRITICAL');
      expect(DailyPriorityLevel.values.length, 4);
    });

    test('3 quiet day summary', () {
      final snap = engine().buildSnapshot(
        const DailyOperationsAnalyzeInput(
          sourceText: 'Como está meu dia?',
          capabilityEnabled: true,
        ),
        at: now,
      )!;
      expect(snap.eventsToday, isEmpty);
      expect(snap.executiveSummary.activeEventsCount, 0);
      expect(
        snap.executiveSummary.text.toLowerCase(),
        contains('não há eventos'),
      );
    });

    test('4 multiple events day', () {
      final snap = engine().buildSnapshot(
        DailyOperationsAnalyzeInput(
          sourceText: 'Como está meu dia?',
          eventsToday: const [
            DailyEventRef(id: '1', title: 'Alpha'),
            DailyEventRef(id: '2', title: 'Beta', needsAttention: true),
            DailyEventRef(id: '3', title: 'Gamma'),
            DailyEventRef(id: '4', title: 'Delta'),
          ],
          capabilityEnabled: true,
        ),
        at: now,
      )!;
      expect(snap.eventsToday.length, 4);
      expect(snap.executiveSummary.activeEventsCount, 4);
      expect(snap.alerts.any((a) => a.title.contains('Múltiplos')), isTrue);
    });

    test('5 critical risk day', () {
      final snap = engine().buildSnapshot(
        DailyOperationsAnalyzeInput(
          sourceText: 'O que precisa da minha atenção?',
          eventsToday: const [
            DailyEventRef(
              id: '1',
              title: 'Evento Alpha',
              needsAttention: true,
              hasCriticalRisk: true,
            ),
          ],
          proposedFields: {'energiaPendente': true},
          capabilityEnabled: true,
        ),
        at: now,
      )!;
      expect(snap.executiveSummary.criticalRiskCount, greaterThan(0));
      expect(
        snap.priorities.any((p) => p.level == DailyPriorityLevel.critical),
        isTrue,
      );
    });

    test('6 alerts justified', () {
      final snap = engine().buildSnapshot(
        const DailyOperationsAnalyzeInput(
          sourceText: 'Como está meu dia? energia pendente equipe pendente',
          proposedFields: {
            'evento': 'Alpha',
            'energiaPendente': true,
            'equipePendente': true,
          },
          capabilityEnabled: true,
        ),
        at: now,
      )!;
      expect(snap.alerts, isNotEmpty);
      expect(snap.alerts.every((a) => a.reason.isNotEmpty), isTrue);
    });

    test('7 priorities have justification', () {
      final snap = engine().buildSnapshot(
        const DailyOperationsAnalyzeInput(
          sourceText: 'Qual evento é prioridade? cliente aguardando resposta',
          proposedFields: {'clienteAguardando': true, 'evento': 'Beta'},
          capabilityEnabled: true,
        ),
        at: now,
      )!;
      expect(snap.priorities, isNotEmpty);
      expect(snap.priorities.every((p) => p.justification.isNotEmpty), isTrue);
    });

    test('8 executive summary mentions top priority', () {
      final snap = engine().buildSnapshot(
        DailyOperationsAnalyzeInput(
          sourceText: 'Como está meu dia?',
          eventsToday: const [
            DailyEventRef(
              id: '1',
              title: 'Evento Alpha',
              hasCriticalRisk: true,
              needsAttention: true,
            ),
          ],
          proposedFields: const {'energiaPendente': true},
          capabilityEnabled: true,
        ),
        at: now,
      )!;
      expect(snap.executiveSummary.topPriorityLabel, isNotNull);
      expect(snap.executiveSummary.text, isNotEmpty);
    });

    test('9 next steps never execute', () {
      final snap = engine().buildSnapshot(
        const DailyOperationsAnalyzeInput(
          sourceText: 'Como está meu dia?',
          capabilityEnabled: true,
        ),
        at: now,
      )!;
      expect(snap.nextSteps, isNotEmpty);
      expect(snap.nextSteps.first.toDeterministicMap()['executes'], isFalse);
    });

    test('10 snapshot safety flags', () {
      final snap = engine().buildSnapshot(
        const DailyOperationsAnalyzeInput(
          sourceText: 'Como está meu dia?',
          capabilityEnabled: true,
        ),
        at: now,
      )!;
      final map = snap.toDeterministicMap();
      expect(map['altersErp'], isFalse);
      expect(map['createsTask'], isFalse);
      expect(map['sendsMessage'], isFalse);
      expect(map['firesSafeAction'], isFalse);
    });

    test('11 facade disabled', () {
      final facade = LocalDailyOperationsFacade(
        clock: clock,
        canDailyOperations: false,
      );
      final handoff = facade.analyze(
        sourceText: 'Como está meu dia?',
        enrichFromUpstream: false,
      );
      expect(handoff.snapshot, isNull);
    });

    test('12 facade observation counters', () {
      final observer = CollectingDailyOperationsObserver();
      final facade = LocalDailyOperationsFacade(
        clock: clock,
        canDailyOperations: true,
        observer: observer,
      );
      facade.markOpened();
      facade.analyze(
        sourceText: 'Como está meu dia?',
        enrichFromUpstream: false,
      );
      facade.markSummaryViewed();
      facade.markAlertsViewed();
      facade.markPrioritiesViewed();
      final last = observer.records.last;
      expect(last.dailyOpened, greaterThan(0));
      expect(last.dailySummaryViewed, greaterThan(0));
      expect(last.alertsViewed, greaterThan(0));
      expect(last.prioritiesViewed, greaterThan(0));
      expect(last.toDeterministicMap().containsKey('message'), isFalse);
    });

    test('13 alert examples covered', () {
      final snap = engine().buildSnapshot(
        const DailyOperationsAnalyzeInput(
          sourceText:
              'Como está meu dia? sem equipe energia pendente '
              'cliente aguardando equipamento pendente cronograma apertado',
          proposedFields: {
            'evento': 'Alpha',
            'equipePendente': true,
            'energiaPendente': true,
            'clienteAguardando': true,
            'equipamentoPendente': true,
            'cronogramaApertado': true,
          },
          capabilityEnabled: true,
        ),
        at: now,
      )!;
      final titles = snap.alerts.map((a) => a.title).join(' | ');
      expect(titles, contains('equipe'));
      expect(titles.toLowerCase(), contains('energia'));
      expect(titles.toLowerCase(), contains('cliente'));
      expect(titles.toLowerCase(), contains('equipamento'));
      expect(titles.toLowerCase(), contains('cronograma'));
    });

    test('14 week events preserved', () {
      final snap = engine().buildSnapshot(
        DailyOperationsAnalyzeInput(
          sourceText: 'Como está meu dia?',
          eventsThisWeek: const [
            DailyEventRef(id: 'w1', title: 'Semanal 1'),
            DailyEventRef(id: 'w2', title: 'Semanal 2'),
          ],
          capabilityEnabled: true,
        ),
        at: now,
      )!;
      expect(snap.eventsThisWeek.length, 2);
    });

    test('15 localPlayUi enables daily ops', () {
      expect(AssistantCapabilities.localPlayUi().canDailyOperations, isTrue);
      expect(
        AssistantCapabilities.localDailyOperations().canDailyOperations,
        isFalse,
      );
    });
  });
}
