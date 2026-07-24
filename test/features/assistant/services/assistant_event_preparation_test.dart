import 'package:eventpro/features/assistant/domain/event_preparation/event_preparation.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('FEATURE-008 Event Preparation Copilot', () {
    final now = DateTime.utc(2026, 7, 23, 18);
    DateTime clock() => now;

    LocalPreparationEngine engine() => LocalPreparationEngine(clock: clock);

    test('1 capability default false', () {
      expect(const AssistantCapabilities().canEventPreparation, isFalse);
    });

    test('2 status labels', () {
      expect(PreparationStatus.ready.labelPt, 'READY');
      expect(PreparationStatus.values.length, 4);
    });

    test('3 categories cover EPC-002', () {
      expect(PreparationCategory.values.length, 9);
      expect(
        PreparationCategory.values.map((c) => c.labelPt).toList(),
        containsAll([
          'Local',
          'Energia',
          'Equipe',
          'Equipamentos',
          'Cronograma',
          'Cliente',
          'Documentação',
          'Logística',
          'Comunicação',
        ]),
      );
    });

    test('4 ready event score high', () {
      final snap = engine().buildSnapshot(
        const PreparationAnalyzeInput(
          sourceText:
              'Meu evento está pronto? local confirmado energia confirmada '
              'equipe completa equipamentos ok cronograma ok cliente ok '
              'documentacao ok logistica ok briefing ok',
          proposedFields: {'evento': 'Alpha'},
          capabilityEnabled: true,
        ),
        at: now,
      )!;
      expect(snap.readiness.scorePercent, greaterThanOrEqualTo(85));
      expect(snap.readiness.blockedCount, 0);
      expect(snap.readiness.label, 'READY');
    });

    test('5 partial readiness', () {
      final snap = engine().buildSnapshot(
        const PreparationAnalyzeInput(
          sourceText:
              'Falta alguma coisa? local confirmado energia confirmada '
              'equipamento pendente cronograma apertado',
          proposedFields: {'evento': 'Beta'},
          capabilityEnabled: true,
        ),
        at: now,
      )!;
      expect(snap.readiness.scorePercent, lessThan(85));
      expect(snap.readiness.attentionCount, greaterThan(0));
      expect(snap.issues, isNotEmpty);
    });

    test('6 blocked event', () {
      final snap = engine().buildSnapshot(
        const PreparationAnalyzeInput(
          sourceText:
              'Posso iniciar a montagem? energia pendente equipe incompleta '
              'local pendente documentacao ausente',
          proposedFields: {'evento': 'Gamma'},
          capabilityEnabled: true,
        ),
        at: now,
      )!;
      expect(snap.readiness.blockedCount, greaterThan(0));
      expect(snap.readiness.scorePercent, lessThanOrEqualTo(40));
      expect(snap.readiness.label, 'BLOCKED');
    });

    test('7 issues justified', () {
      final snap = engine().buildSnapshot(
        const PreparationAnalyzeInput(
          sourceText: 'Existe algum bloqueio? energia não confirmada',
          proposedFields: {'energiaPendente': true},
          capabilityEnabled: true,
        ),
        at: now,
      )!;
      expect(snap.issues, isNotEmpty);
      expect(snap.issues.every((i) => i.reason.isNotEmpty), isTrue);
    });

    test('8 recommendations prioritized never execute', () {
      final snap = engine().buildSnapshot(
        const PreparationAnalyzeInput(
          sourceText:
              'Meu evento está pronto? energia pendente equipe incompleta '
              'equipamento pendente',
          capabilityEnabled: true,
        ),
        at: now,
      )!;
      expect(snap.recommendations, isNotEmpty);
      expect(snap.recommendations.first.priority, 1);
      expect(
        snap.recommendations.every(
          (r) => r.toDeterministicMap()['executes'] == false,
        ),
        isTrue,
      );
    });

    test('9 checklist has all categories', () {
      final snap = engine().buildSnapshot(
        const PreparationAnalyzeInput(
          sourceText: 'Meu evento está pronto?',
          capabilityEnabled: true,
        ),
        at: now,
      )!;
      expect(snap.checklist.items.length, 9);
      expect(snap.checklist.items.every((i) => i.reason.isNotEmpty), isTrue);
    });

    test('10 snapshot safety flags', () {
      final snap = engine().buildSnapshot(
        const PreparationAnalyzeInput(
          sourceText: 'Meu evento está pronto?',
          capabilityEnabled: true,
        ),
        at: now,
      )!;
      final map = snap.toDeterministicMap();
      expect(map['altersErp'], isFalse);
      expect(map['createsTask'], isFalse);
      expect(map['approvesEvent'], isFalse);
      expect(map['changesPhase'], isFalse);
      expect(map['firesSafeAction'], isFalse);
      expect(map['altersChecklist'], isFalse);
    });

    test('11 facade disabled', () {
      final facade = LocalPreparationFacade(
        clock: clock,
        canEventPreparation: false,
      );
      final handoff = facade.analyze(
        sourceText: 'Meu evento está pronto?',
        enrichFromUpstream: false,
      );
      expect(handoff.snapshot, isNull);
    });

    test('12 facade observation counters', () {
      final observer = CollectingPreparationObserver();
      final facade = LocalPreparationFacade(
        clock: clock,
        canEventPreparation: true,
        observer: observer,
      );
      facade.analyze(
        sourceText: 'Meu evento está pronto? energia pendente',
        enrichFromUpstream: false,
      );
      final last = observer.records.last;
      expect(last.preparationOpened, greaterThan(0));
      expect(last.readinessViewed, greaterThan(0));
      expect(last.issuesViewed, greaterThan(0));
      expect(last.recommendationsViewed, greaterThan(0));
      expect(last.toDeterministicMap().containsKey('message'), isFalse);
    });

    test('13 issue examples covered', () {
      final snap = engine().buildSnapshot(
        const PreparationAnalyzeInput(
          sourceText:
              'Existe algum bloqueio? equipe incompleta energia não confirmada '
              'local pendente documentação ausente equipamento pendente '
              'cronograma apertado cliente aguardando retorno',
          capabilityEnabled: true,
        ),
        at: now,
      )!;
      final titles = snap.issues.map((i) => i.title.toLowerCase()).join(' | ');
      expect(titles, contains('equipe'));
      expect(titles, contains('energia'));
      expect(titles, contains('local'));
      expect(titles, contains('document'));
      expect(titles, contains('equipamento'));
      expect(titles, contains('cronograma'));
      expect(titles, contains('cliente'));
    });

    test('14 unknown without inventing', () {
      final snap = engine().buildSnapshot(
        const PreparationAnalyzeInput(
          sourceText: 'Meu evento está pronto?',
          capabilityEnabled: true,
        ),
        at: now,
      )!;
      expect(snap.readiness.unknownCount, greaterThan(0));
      expect(snap.readiness.readyCount, 0);
      expect(snap.summary.text.toLowerCase(), contains('prontidão'));
    });

    test('15 localPlayUi enables preparation', () {
      expect(AssistantCapabilities.localPlayUi().canEventPreparation, isTrue);
      expect(
        AssistantCapabilities.localEventPreparation().canEventPreparation,
        isFalse,
      );
    });
  });
}
