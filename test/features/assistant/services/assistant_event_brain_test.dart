import 'package:eventpro/features/assistant/domain/event_brain/event_brain.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('FEATURE-009 Event Brain', () {
    final now = DateTime.utc(2026, 7, 23, 18);
    DateTime clock() => now;

    LocalEventBrainEngine engine() => LocalEventBrainEngine(clock: clock);

    test('1 capability default false', () {
      expect(const AssistantCapabilities().canEventBrain, isFalse);
    });

    test('2 impact levels', () {
      expect(ExecutiveImpact.critical.labelPt, 'CRITICAL');
      expect(ExecutiveImpact.values.length, 4);
    });

    test('3 healthy summary', () {
      final snap = engine().buildSnapshot(
        const EventBrainAnalyzeInput(
          sourceText: 'Qual é a situação geral?',
          proposedFields: {'activeEvents': 2},
          upstream: EventBrainUpstreamSignals(
            activeEventsCount: 2,
            attentionCount: 0,
            preparationReady: true,
            sources: ['DailyOperations', 'Preparation'],
          ),
          capabilityEnabled: true,
        ),
        at: now,
      )!;
      expect(snap.summary.activeEventsCount, 2);
      expect(snap.summary.readyForSetupCount, 1);
      expect(snap.conflicts, isEmpty);
      expect(snap.summary.text, contains('Existem 2'));
    });

    test('4 conflict lifecycle vs preparation', () {
      final snap = engine().buildSnapshot(
        const EventBrainAnalyzeInput(
          sourceText:
              'Existe alguma inconsistência? lifecycle diz ready '
              'preparation diz blocked',
          capabilityEnabled: true,
        ),
        at: now,
      )!;
      expect(snap.conflicts, isNotEmpty);
      expect(snap.conflicts.any((c) => c.title.contains('Lifecycle')), isTrue);
    });

    test('5 critical risk day', () {
      final snap = engine().buildSnapshot(
        const EventBrainAnalyzeInput(
          sourceText:
              'O que mais preocupa hoje? evento: Alpha; energia pendente; '
              'risco crítico; infraestrutura elétrica',
          proposedFields: {'activeEvents': 5, 'energiaPendente': true},
          capabilityEnabled: true,
        ),
        at: now,
      )!;
      expect(snap.summary.criticalRiskCount, greaterThan(0));
      expect(
        snap.priorities.any((p) => p.impact == ExecutiveImpact.critical),
        isTrue,
      );
      expect(snap.summary.topPriorityLabel, isNotNull);
    });

    test('6 priorities deduplicated with justification', () {
      final snap = engine().buildSnapshot(
        EventBrainAnalyzeInput(
          sourceText: 'Qual decisão devo tomar agora?',
          upstream: EventBrainUpstreamSignals(
            priorityHints: [
              (
                title: 'Confirmar energia',
                origin: 'Daily',
                reason: 'Pendente',
                impact: ExecutiveImpact.high,
              ),
              (
                title: 'Confirmar energia',
                origin: 'Preparation',
                reason: 'Mesmo tema',
                impact: ExecutiveImpact.critical,
              ),
            ],
          ),
          capabilityEnabled: true,
        ),
        at: now,
      )!;
      expect(
        snap.priorities.where((p) => p.title == 'Confirmar energia').length,
        1,
      );
      expect(snap.priorities.every((p) => p.justification.isNotEmpty), isTrue);
    });

    test('7 risks grouped by category', () {
      final snap = engine().buildSnapshot(
        EventBrainAnalyzeInput(
          sourceText: 'O que mais preocupa hoje?',
          upstream: EventBrainUpstreamSignals(
            riskHints: [
              (
                category: 'Energia',
                title: 'Energia pendente',
                origin: 'Daily',
                reason: 'a',
              ),
              (
                category: 'Energia',
                title: 'Potência',
                origin: 'Preparation',
                reason: 'b',
              ),
            ],
          ),
          capabilityEnabled: true,
        ),
        at: now,
      )!;
      final energia = snap.risks.where((r) => r.category == 'Energia');
      expect(energia.length, 1);
      expect(energia.first.origins.length, greaterThanOrEqualTo(2));
    });

    test('8 proposal vs contract conflict', () {
      final snap = engine().buildSnapshot(
        const EventBrainAnalyzeInput(
          sourceText:
              'Existe alguma inconsistência? proposta pronta contrato inexistente',
          capabilityEnabled: true,
        ),
        at: now,
      )!;
      expect(
        snap.conflicts.any((c) => c.id == 'conflict-proposal-contract'),
        isTrue,
      );
    });

    test('9 agenda vs venue conflict', () {
      final snap = engine().buildSnapshot(
        const EventBrainAnalyzeInput(
          sourceText:
              'Existe alguma inconsistência? agenda marca reunião '
              'evento não possui local',
          capabilityEnabled: true,
        ),
        at: now,
      )!;
      expect(
        snap.conflicts.any((c) => c.id == 'conflict-agenda-venue'),
        isTrue,
      );
    });

    test('10 opportunities detected', () {
      final snap = engine().buildSnapshot(
        const EventBrainAnalyzeInput(
          sourceText:
              'Qual é a situação geral? cliente aguardando '
              'equipamentos disponíveis janela livre para negociação',
          capabilityEnabled: true,
        ),
        at: now,
      )!;
      expect(snap.opportunities.length, greaterThanOrEqualTo(2));
    });

    test('11 recommendations never execute', () {
      final snap = engine().buildSnapshot(
        const EventBrainAnalyzeInput(
          sourceText: 'Qual decisão devo tomar agora? energia pendente',
          capabilityEnabled: true,
        ),
        at: now,
      )!;
      expect(snap.recommendations, isNotEmpty);
      expect(
        snap.recommendations.every(
          (r) => r.toDeterministicMap()['executes'] == false,
        ),
        isTrue,
      );
    });

    test('12 snapshot safety flags', () {
      final snap = engine().buildSnapshot(
        const EventBrainAnalyzeInput(
          sourceText: 'Qual é a situação geral?',
          capabilityEnabled: true,
        ),
        at: now,
      )!;
      final map = snap.toDeterministicMap();
      expect(map['altersErp'], isFalse);
      expect(map['createsTask'], isFalse);
      expect(map['movesAgenda'], isFalse);
      expect(map['firesSafeAction'], isFalse);
      expect(map['approvesEvent'], isFalse);
    });

    test('13 facade disabled', () {
      final facade = LocalEventBrainFacade(clock: clock, canEventBrain: false);
      final handoff = facade.analyze(
        sourceText: 'Qual é a situação geral?',
        enrichFromUpstream: false,
      );
      expect(handoff.snapshot, isNull);
    });

    test('14 facade observation counters', () {
      final observer = CollectingExecutiveObserver();
      final facade = LocalEventBrainFacade(
        clock: clock,
        canEventBrain: true,
        observer: observer,
      );
      facade.analyze(
        sourceText: 'O que mais preocupa hoje? energia pendente',
        enrichFromUpstream: false,
      );
      final last = observer.records.last;
      expect(last.executiveOpened, greaterThan(0));
      expect(last.summaryViewed, greaterThan(0));
      expect(last.prioritiesViewed, greaterThan(0));
      expect(last.toDeterministicMap().containsKey('message'), isFalse);
    });

    test('15 localPlayUi enables event brain', () {
      expect(AssistantCapabilities.localPlayUi().canEventBrain, isTrue);
      expect(AssistantCapabilities.localEventBrain().canEventBrain, isFalse);
    });
  });
}
