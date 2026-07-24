import 'package:eventpro/features/assistant/domain/commercial/commercial.dart';
import 'package:eventpro/features/assistant/domain/tools/assistant_tool.dart';
import 'package:eventpro/features/assistant/domain/tools/assistant_tool_request.dart';
import 'package:eventpro/features/assistant/domain/tools/assistant_tool_types.dart';
import 'package:eventpro/features/assistant/models/assistant_intent_type.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:eventpro/features/assistant/services/local_mock_tool_executor.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('FEATURE-001 commercial copilot', () {
    final now = DateTime.utc(2026, 7, 22, 23);
    DateTime clock() => now;

    test('engine builds context without writing ERP', () {
      final engine = LocalCommercialEngine(clock: clock);
      final ctx = engine.buildCommercialContext(
        const CommercialAnalyzeInput(
          sourceText: 'Cliente Acme evento corporativo',
          proposedFields: {
            'client': 'Acme',
            'eventType': 'corporativo',
            'city': 'Campo Grande',
          },
          capabilityEnabled: true,
        ),
        at: now,
      );
      expect(ctx.client, 'Acme');
      expect(ctx.city, 'Campo Grande');
      expect(ctx.toDeterministicMap()['executes'], isFalse);
      expect(ctx.toDeterministicMap()['createsDraft'], isFalse);
      expect(ctx.toDeterministicMap()['altersErp'], isFalse);
    });

    test('detects signals catalog types', () {
      expect(
        CommercialSignalType.values,
        containsAll([
          CommercialSignalType.clientNew,
          CommercialSignalType.clientRecurrent,
          CommercialSignalType.eventUrgent,
          CommercialSignalType.eventVip,
          CommercialSignalType.followupRequired,
          CommercialSignalType.missingInformation,
          CommercialSignalType.approvalPending,
          CommercialSignalType.manyChanges,
          CommercialSignalType.deadlineShort,
        ]),
      );
      final engine = LocalCommercialEngine(clock: clock);
      final ctx = engine.buildCommercialContext(
        const CommercialAnalyzeInput(
          sourceText: 'Cliente novo VIP',
          proposedFields: {'client': 'Novo Corp', 'eventType': 'vip'},
        ),
        at: now,
      );
      final signals = engine.detectSignals(ctx, at: now);
      expect(signals, isNotEmpty);
      expect(
        signals.any((s) => s.type == CommercialSignalType.eventVip),
        isTrue,
      );
    });

    test('detects risks with severity fields', () {
      final engine = LocalCommercialEngine(clock: clock);
      final ctx = engine.buildCommercialContext(
        const CommercialAnalyzeInput(
          sourceText: 'Evento sem local',
          proposedFields: {'client': 'X'},
        ),
        at: now,
      );
      final risks = engine.detectRisks(
        ctx,
        relatedWorkflow: const ['wf-1'],
        relatedMemory: const ['mem-1'],
      );
      expect(risks, isNotEmpty);
      expect(
        risks.any((r) => r.type == CommercialRiskType.locationUndefined),
        isTrue,
      );
      final map = risks.first.toDeterministicMap();
      expect(map.containsKey('severity'), isTrue);
      expect(map.containsKey('relatedWorkflow'), isTrue);
      expect(map.containsKey('relatedMemory'), isTrue);
      expect(map['executes'], isFalse);
    });

    test('detects opportunities without creating quote', () {
      final engine = LocalCommercialEngine(clock: clock);
      final ctx = engine.buildCommercialContext(
        const CommercialAnalyzeInput(
          sourceText: 'Show com LED e streaming',
          proposedFields: {
            'client': 'Band',
            'eventType': 'show led streaming',
            'notes': 'outdoor',
          },
        ),
        at: now,
      );
      final opps = engine.detectOpportunities(ctx);
      expect(opps, isNotEmpty);
      expect(
        opps.any((o) => o.type == CommercialOpportunityType.ledPanel),
        isTrue,
      );
      final map = opps.first.toDeterministicMap();
      expect(map.containsKey('justification'), isTrue);
      expect(map.containsKey('estimatedImpact'), isTrue);
      expect(map.containsKey('recommendation'), isTrue);
      expect(map['createsQuote'], isFalse);
      expect(map['createsContract'], isFalse);
    });

    test('summary fields', () {
      final facade = LocalCommercialFacade(
        clock: clock,
        canCommercialCopilot: true,
      );
      final summary = facade.commercialSummary(
        sourceText: 'Criar evento',
        proposedFields: const {
          'client': 'Acme',
          'eventType': 'vip',
          'title': 'Gala',
          'date': '2026-08-01',
        },
      );
      expect(summary, isNotNull);
      final map = summary!.toDeterministicMap();
      expect(map.containsKey('overallSituation'), isTrue);
      expect(map.containsKey('client'), isTrue);
      expect(map.containsKey('event'), isTrue);
      expect(map.containsKey('pending'), isTrue);
      expect(map.containsKey('risks'), isTrue);
      expect(map.containsKey('opportunities'), isTrue);
      expect(map.containsKey('nextAction'), isTrue);
      expect(map.containsKey('nextContact'), isTrue);
      expect(map.containsKey('opportunityLevel'), isTrue);
      expect(map['createsQuote'], isFalse);
    });

    test('snapshot consolidates context signals risks opportunities', () {
      final facade = LocalCommercialFacade(
        clock: clock,
        canCommercialCopilot: true,
      );
      final handoff = facade.runPipeline(
        sourceText: 'Cadastrar cliente Acme',
        proposedFields: const {
          'client': 'Acme',
          'name': 'Acme',
          'eventType': 'corporativo',
          'city': 'CG',
        },
      );
      expect(handoff.snapshot, isNotNull);
      final map = handoff.snapshot!.toDeterministicMap();
      expect(map.containsKey('context'), isTrue);
      expect(map.containsKey('signals'), isTrue);
      expect(map.containsKey('risks'), isTrue);
      expect(map.containsKey('opportunities'), isTrue);
      expect(map.containsKey('recommendations'), isTrue);
      expect(map.containsKey('insights'), isTrue);
      expect(map['createsDraft'], isFalse);
      expect(map['createsQuote'], isFalse);
      expect(map['firesSafeAction'], isFalse);
    });

    test('capability canCommercialCopilot default false', () {
      expect(const AssistantCapabilities().canCommercialCopilot, isFalse);
      expect(
        AssistantCapabilities.localCommercialCopilot().canCommercialCopilot,
        isFalse,
      );
    });

    test('observation fields', () {
      final observer = CollectingCommercialObserver();
      final facade = LocalCommercialFacade(
        clock: clock,
        observer: observer,
        canCommercialCopilot: true,
      );
      facade.runPipeline(
        sourceText: 'Criar evento',
        proposedFields: const {
          'client': 'Y',
          'title': 'Gala',
          'date': '2026-08-01',
          'eventType': 'premium',
        },
      );
      expect(observer.records, isNotEmpty);
      final map = observer.records.last.toDeterministicMap();
      expect(map.containsKey('contextsGenerated'), isTrue);
      expect(map.containsKey('signalsDetected'), isTrue);
      expect(map.containsKey('risksDetected'), isTrue);
      expect(map.containsKey('opportunitiesDetected'), isTrue);
      expect(map.containsKey('summariesGenerated'), isTrue);
      expect(map.containsKey('snapshotsGenerated'), isTrue);
      expect(map.containsKey('duration'), isTrue);
      expect(map['executes'], isFalse);
    });

    test('tools catalog 220 and mock flags', () async {
      final ids = {
        'assistant.commercialContext',
        'assistant.commercialSummary',
        'assistant.commercialSignals',
        'assistant.commercialRisks',
        'assistant.commercialOpportunities',
      };
      expect(
        LocalMockToolExecutor.catalog.where((t) => ids.contains(t.id.value)),
        hasLength(5),
      );
      expect(LocalMockToolExecutor.catalog, hasLength(225));

      final executor = LocalMockToolExecutor(clock: clock);
      final res = await executor.execute(
        const AssistantToolRequest(
          toolId: AssistantToolId('assistant.commercialContext'),
        ),
      );
      expect(res.result.status, AssistantToolExecutionStatus.succeeded);
      expect(res.result.data['executes'], 'false');
      expect(res.result.data['createsQuote'], 'false');
      expect(res.result.data['createsContract'], 'false');
      expect(res.result.data['altersErp'], 'false');
      expect(AssistantIntentType.consultativeCommercialContext, isNotNull);
    });

    test('disabled capability generates nothing', () {
      final facade = LocalCommercialFacade(
        clock: clock,
        canCommercialCopilot: false,
      );
      final handoff = facade.runPipeline(
        sourceText: 'Cadastrar cliente Acme',
        proposedFields: const {'client': 'Acme', 'name': 'Acme'},
      );
      expect(handoff.snapshot, isNull);
    });

    test('full pipeline read-only to user', () {
      final facade = LocalCommercialFacade(
        clock: clock,
        canCommercialCopilot: true,
      );
      final handoff = facade.runPipeline(
        sourceText: 'Criar evento corporativo com LED',
        proposedFields: const {
          'client': 'Acme',
          'eventType': 'corporativo led',
          'city': 'Campo Grande',
          'date': '2026-09-01',
        },
      );
      expect(
        handoff
            .intelligenceHandoff
            .insightHandoff
            .recommendationHandoff
            .memoryHandoff
            .sessionHandoff
            .session
            .sessionId,
        isNotEmpty,
      );
      expect(handoff.toDeterministicMap()['executes'], isFalse);
      expect(handoff.toDeterministicMap()['createsDraft'], isFalse);
      expect(handoff.toDeterministicMap()['createsQuote'], isFalse);
      expect(handoff.toDeterministicMap()['createsContract'], isFalse);
      expect(handoff.toDeterministicMap()['firesSafeAction'], isFalse);
      expect(handoff.toDeterministicMap()['altersErp'], isFalse);
      expect(handoff.snapshot, isNotNull);
    });
  });
}
