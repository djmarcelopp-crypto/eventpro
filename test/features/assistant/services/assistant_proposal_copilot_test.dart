import 'package:eventpro/features/assistant/domain/proposal/proposal.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('FEATURE-004 Proposal Copilot', () {
    final now = DateTime.utc(2026, 7, 23, 12);
    DateTime clock() => now;

    LocalProposalCopilotEngine engine() =>
        LocalProposalCopilotEngine(clock: clock);

    Map<String, Object?> completeFields() => {
      'client': 'Acme',
      'event': 'Gala VIP',
      'venue': 'Centro de Eventos',
      'date': '2026-08-10',
      'time': '20:00',
      'structure': 'palco 8x6',
      'power': '63A trifásico',
      'setup': '08:00–18:00',
      'equipment': 'PA + LED',
      'team': '4 técnicos',
      'audience': '300',
      'owner': 'Maria',
      'notes': 'led vip',
    };

    test('1 capability default false', () {
      expect(const AssistantCapabilities().canProposalCopilot, isFalse);
    });

    test('2 stages enum covers required labels', () {
      expect(ProposalStage.newLead.labelPt, 'NEW_LEAD');
      expect(ProposalStage.readyForProposal.labelPt, 'READY_FOR_PROPOSAL');
      expect(ProposalStage.values.length, 9);
    });

    test('3 incomplete context yields pending items', () {
      final e = engine();
      final ctx = e.buildContext(
        const ProposalAnalyzeInput(sourceText: 'Quero uma proposta'),
      );
      final pending = e.detectPending(ctx);
      expect(pending, isNotEmpty);
      expect(
        pending.any(
          (p) => p.message.contains('horário') || p.fieldKey == 'time',
        ),
        isTrue,
      );
    });

    test('4 never invents power when absent', () {
      final e = engine();
      final ctx = e.buildContext(
        ProposalAnalyzeInput(
          sourceText: 'Evento incompleto',
          proposedFields: {'client': 'Acme', 'event': 'Festa'},
        ),
      );
      expect(ctx.power, isNull);
      expect(e.detectPending(ctx).any((p) => p.fieldKey == 'power'), isTrue);
    });

    test('5 checklist marks UNKNOWN when missing', () {
      final e = engine();
      final ctx = e.buildContext(
        const ProposalAnalyzeInput(sourceText: 'sem dados'),
      );
      final checklist = e.buildChecklist(ctx, at: now);
      expect(
        checklist.items.every(
          (i) => i.status != ProposalChecklistStatus.confirmed,
        ),
        isTrue,
      );
    });

    test('6 checklist CONFIRMED when fields present', () {
      final e = engine();
      final ctx = e.buildContext(
        ProposalAnalyzeInput(
          sourceText: 'proposta completa',
          proposedFields: completeFields(),
        ),
      );
      final checklist = e.buildChecklist(ctx, at: now);
      expect(checklist.confirmedCount, greaterThanOrEqualTo(7));
    });

    test('7 readiness low for incomplete event', () {
      final e = engine();
      final snap = e.buildSnapshot(
        const ProposalAnalyzeInput(
          sourceText: 'Falta alguma informação para a proposta?',
          capabilityEnabled: true,
        ),
        at: now,
      );
      expect(snap, isNotNull);
      expect(snap!.readiness.score, lessThan(40));
      expect(snap.pendingItems, isNotEmpty);
      expect(snap.suggestions, isNotEmpty);
    });

    test('8 readiness high for complete event', () {
      final e = engine();
      final snap = e.buildSnapshot(
        ProposalAnalyzeInput(
          sourceText: 'Posso enviar a proposta?',
          proposedFields: completeFields(),
          capabilityEnabled: true,
        ),
        at: now,
      );
      expect(snap!.readiness.score, greaterThanOrEqualTo(75));
      expect(snap.pendingItems, isEmpty);
      expect(snap.summary.readyForProposal, isTrue);
      expect(snap.context.stage, ProposalStage.readyForProposal);
    });

    test('9 opportunities include justification', () {
      final e = engine();
      final ctx = e.buildContext(
        ProposalAnalyzeInput(
          sourceText: 'evento vip com led',
          proposedFields: {
            'client': 'Acme',
            'event': 'VIP',
            'notes': 'led vip',
          },
        ),
      );
      final ops = e.detectOpportunities(ctx);
      expect(ops, isNotEmpty);
      expect(ops.first.justification, isNotEmpty);
    });

    test('10 risks include reason', () {
      final e = engine();
      final risks = e.detectRisks(
        e.buildContext(const ProposalAnalyzeInput(sourceText: 'proposta')),
      );
      expect(risks, isNotEmpty);
      expect(risks.first.reason, isNotEmpty);
    });

    test('11 suggestions ask clarifying questions', () {
      final e = engine();
      final qs = e.buildSuggestions(
        e.buildContext(const ProposalAnalyzeInput(sourceText: 'proposta')),
      );
      expect(qs.any((q) => q.question.contains('potência')), isTrue);
    });

    test('12 facade disabled returns null snapshot', () {
      final facade = LocalProposalFacade(
        clock: clock,
        canProposalCopilot: false,
      );
      final handoff = facade.analyze(
        sourceText: 'Posso enviar a proposta?',
        enrichFromUpstream: false,
      );
      expect(handoff.snapshot, isNull);
      expect(handoff.toDeterministicMap()['createsQuote'], isFalse);
      expect(handoff.toDeterministicMap()['sendsProposal'], isFalse);
      expect(handoff.toDeterministicMap()['altersErp'], isFalse);
    });

    test('13 facade enabled generates snapshot + observation counters', () {
      final observer = CollectingProposalObserver();
      final facade = LocalProposalFacade(
        clock: clock,
        canProposalCopilot: true,
        observer: observer,
      );
      facade.markOpened();
      final handoff = facade.analyze(
        sourceText: 'Quais riscos existem na proposta?',
        proposedFields: {'client': 'Acme'},
        enrichFromUpstream: false,
      );
      facade.markChecklistViewed();
      facade.markSuggestionsViewed();
      expect(handoff.snapshot, isNotNull);
      expect(observer.records, isNotEmpty);
      final last = observer.records.last;
      expect(last.proposalOpened, greaterThan(0));
      expect(last.proposalGenerated, greaterThan(0));
      expect(last.readinessCalculated, greaterThan(0));
      expect(last.checklistsViewed, greaterThan(0));
      expect(last.suggestionsViewed, greaterThan(0));
      expect(last.toDeterministicMap().containsKey('message'), isFalse);
    });

    test('14 snapshot never creates quote/contract/safe action', () {
      final snap = engine().buildSnapshot(
        ProposalAnalyzeInput(
          sourceText: 'proposta',
          proposedFields: completeFields(),
          capabilityEnabled: true,
        ),
        at: now,
      )!;
      final map = snap.toDeterministicMap();
      expect(map['createsQuote'], isFalse);
      expect(map['createsContract'], isFalse);
      expect(map['sendsProposal'], isFalse);
      expect(map['firesSafeAction'], isFalse);
      expect(map['altersErp'], isFalse);
      expect(map['executes'], isFalse);
    });

    test('15 localPlayUi enables proposal cap', () {
      expect(AssistantCapabilities.localPlayUi().canProposalCopilot, isTrue);
      expect(
        AssistantCapabilities.localProposalCopilot().canProposalCopilot,
        isFalse,
      );
    });
  });
}
