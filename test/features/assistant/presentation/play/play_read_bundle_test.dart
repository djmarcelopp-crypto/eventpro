import 'package:eventpro/features/assistant/domain/commercial/commercial.dart';
import 'package:eventpro/features/assistant/domain/cross_module_insights/cross_module_insights.dart';
import 'package:eventpro/features/assistant/domain/daily_operations/daily_operations.dart';
import 'package:eventpro/features/assistant/domain/event_brain/event_brain.dart';
import 'package:eventpro/features/assistant/domain/event_preparation/event_preparation.dart';
import 'package:eventpro/features/assistant/domain/executive_timeline/executive_timeline.dart';
import 'package:eventpro/features/assistant/domain/intelligence/intelligence.dart';
import 'package:eventpro/features/assistant/domain/lifecycle/lifecycle.dart';
import 'package:eventpro/features/assistant/domain/proposal/proposal.dart';
import 'package:eventpro/features/assistant/presentation/play/play_local_pipeline.dart';
import 'package:eventpro/features/assistant/presentation/play/play_read_bundle.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:flutter_test/flutter_test.dart';

class _CountingLifecycleObserver implements LifecycleObserver {
  final List<LifecycleObservation> records = [];

  @override
  void record(LifecycleObservation observation) => records.add(observation);
}

class _CountingTimelineObserver implements ExecutiveTimelineObserver {
  final List<TimelineObservation> records = [];

  @override
  void record(TimelineObservation observation) => records.add(observation);
}

class _CountingInsightsObserver implements CrossModuleInsightsObserver {
  final List<InsightObservation> records = [];

  @override
  void record(InsightObservation observation) => records.add(observation);
}

/// Os handoffs de timeline e cross-insights carregam um `id` gerado por
/// contador a cada chamada (`tl-1-…`, `cmi-2-…`). Para comparar o *conteúdo*
/// de duas chamadas equivalentes, o id é removido recursivamente.
Object? _withoutIds(Object? value) {
  if (value is Map) {
    return <Object?, Object?>{
      for (final entry in value.entries)
        if (entry.key != 'id') entry.key: _withoutIds(entry.value),
    };
  }
  if (value is List) return value.map(_withoutIds).toList();
  return value;
}

/// CP-P5 — `PlayReadBundle` reúne as leituras de módulo do turno.
///
/// O checkpoint é **movimento puro**: o bundle liga o contexto do turno
/// (`proposedFields`/`sessionId`/`tool`) uma única vez e repassa cada leitura à
/// mesma facade, com os mesmos argumentos, na mesma ordem. Nenhuma leitura é
/// memorizada.
///
/// A suíte prova três coisas:
///
/// * **fidelidade** — a leitura pelo bundle devolve exatamente o que a facade
///   devolve para os mesmos argumentos;
/// * **ausência de dedupe** — as leituras repetidas continuam acontecendo o
///   mesmo número de vezes (o contador de observações é o detector);
/// * **equivalência pela ponta** — o pipeline continua respondendo em cada
///   família de leitura.
void main() {
  final now = DateTime.utc(2026, 8, 23, 12);
  DateTime clock() => now;

  const fields = <String, Object?>{'client': 'Acme'};
  const sessionId = 'sess-cp-p5';
  const tool = 'agenda';

  PlayReadBundle bundleWith({
    LocalLifecycleFacade? lifecycle,
    LocalPreparationFacade? preparation,
    LocalDailyOperationsFacade? daily,
    LocalEventBrainFacade? brain,
    LocalProposalFacade? proposal,
    LocalCommercialFacade? commercial,
    LocalIntelligenceFacade? intelligence,
    LocalExecutiveTimelineFacade? executiveTimeline,
    LocalCrossModuleInsightsFacade? crossModuleInsights,
  }) {
    return PlayReadBundle(
      lifecycle:
          lifecycle ??
          LocalLifecycleFacade(clock: clock, canEventLifecycle: true),
      preparation:
          preparation ??
          LocalPreparationFacade(clock: clock, canEventPreparation: true),
      daily:
          daily ??
          LocalDailyOperationsFacade(clock: clock, canDailyOperations: true),
      brain: brain ?? LocalEventBrainFacade(clock: clock, canEventBrain: true),
      proposal:
          proposal ??
          LocalProposalFacade(clock: clock, canProposalCopilot: true),
      commercial:
          commercial ??
          LocalCommercialFacade(clock: clock, canCommercialCopilot: true),
      intelligence:
          intelligence ??
          LocalIntelligenceFacade(
            clock: clock,
            canOperationalIntelligence: true,
          ),
      executiveTimeline:
          executiveTimeline ??
          LocalExecutiveTimelineFacade(
            clock: clock,
            canExecutiveTimeline: true,
          ),
      crossModuleInsights:
          crossModuleInsights ??
          LocalCrossModuleInsightsFacade(
            clock: clock,
            canCrossModuleInsights: true,
          ),
      proposedFields: fields,
      sessionId: sessionId,
      tool: tool,
    );
  }

  group('CP-P5 — fidelidade do repasse', () {
    test('1 lifecycle: bundle devolve o mesmo que a facade', () {
      final facade = LocalLifecycleFacade(
        clock: clock,
        canEventLifecycle: true,
      );
      final bundle = bundleWith(lifecycle: facade);

      final viaBundle = bundle.analyzeLifecycle(
        'texto A',
        enrichFromUpstream: true,
      );
      final direct = facade.analyze(
        sourceText: 'texto A',
        proposedFields: fields,
        sessionId: sessionId,
        tool: tool,
        enrichFromUpstream: true,
      );

      expect(viaBundle.toDeterministicMap(), direct.toDeterministicMap());
    });

    test('2 preparation: bundle devolve o mesmo que a facade', () {
      final facade = LocalPreparationFacade(
        clock: clock,
        canEventPreparation: true,
      );
      final bundle = bundleWith(preparation: facade);

      final viaBundle = bundle.analyzePreparation(
        'texto B',
        enrichFromUpstream: false,
      );
      final direct = facade.analyze(
        sourceText: 'texto B',
        proposedFields: fields,
        sessionId: sessionId,
        tool: tool,
        enrichFromUpstream: false,
      );

      expect(viaBundle.toDeterministicMap(), direct.toDeterministicMap());
    });

    test('3 daily: bundle devolve o mesmo que a facade', () {
      final facade = LocalDailyOperationsFacade(
        clock: clock,
        canDailyOperations: true,
      );
      final bundle = bundleWith(daily: facade);

      final viaBundle = bundle.analyzeDaily(
        'texto C',
        enrichFromUpstream: true,
      );
      final direct = facade.analyze(
        sourceText: 'texto C',
        proposedFields: fields,
        sessionId: sessionId,
        tool: tool,
        enrichFromUpstream: true,
      );

      expect(viaBundle.toDeterministicMap(), direct.toDeterministicMap());
    });

    test('4 brain: bundle devolve o mesmo que a facade', () {
      final facade = LocalEventBrainFacade(clock: clock, canEventBrain: true);
      final bundle = bundleWith(brain: facade);

      final viaBundle = bundle.analyzeBrain(
        'texto D',
        enrichFromUpstream: false,
      );
      final direct = facade.analyze(
        sourceText: 'texto D',
        proposedFields: fields,
        sessionId: sessionId,
        tool: tool,
        enrichFromUpstream: false,
      );

      expect(viaBundle.toDeterministicMap(), direct.toDeterministicMap());
    });

    test('5 proposal: bundle devolve o mesmo que a facade', () {
      final facade = LocalProposalFacade(
        clock: clock,
        canProposalCopilot: true,
      );
      final bundle = bundleWith(proposal: facade);

      final viaBundle = bundle.analyzeProposal(
        'texto E',
        enrichFromUpstream: false,
      );
      final direct = facade.analyze(
        sourceText: 'texto E',
        proposedFields: fields,
        sessionId: sessionId,
        tool: tool,
        enrichFromUpstream: false,
      );

      expect(viaBundle.toDeterministicMap(), direct.toDeterministicMap());
    });

    test('6 o contexto do turno é o que foi ligado no bundle', () {
      final facade = LocalLifecycleFacade(
        clock: clock,
        canEventLifecycle: true,
      );

      // Mesmo sourceText, contextos diferentes ⇒ o bundle tem de usar o seu.
      final bundleA = bundleWith(lifecycle: facade);
      final bundleB = PlayReadBundle(
        lifecycle: facade,
        preparation: LocalPreparationFacade(clock: clock),
        daily: LocalDailyOperationsFacade(clock: clock),
        brain: LocalEventBrainFacade(clock: clock),
        proposal: LocalProposalFacade(clock: clock),
        commercial: LocalCommercialFacade(clock: clock),
        intelligence: LocalIntelligenceFacade(clock: clock),
        executiveTimeline: LocalExecutiveTimelineFacade(clock: clock),
        crossModuleInsights: LocalCrossModuleInsightsFacade(clock: clock),
        proposedFields: const <String, Object?>{},
        sessionId: null,
        tool: null,
      );

      final directA = facade.analyze(
        sourceText: 'texto F',
        proposedFields: fields,
        sessionId: sessionId,
        tool: tool,
        enrichFromUpstream: true,
      );
      final directB = facade.analyze(
        sourceText: 'texto F',
        proposedFields: const <String, Object?>{},
        sessionId: null,
        tool: null,
        enrichFromUpstream: true,
      );

      expect(
        bundleA
            .analyzeLifecycle('texto F', enrichFromUpstream: true)
            .toDeterministicMap(),
        directA.toDeterministicMap(),
      );
      expect(
        bundleB
            .analyzeLifecycle('texto F', enrichFromUpstream: true)
            .toDeterministicMap(),
        directB.toDeterministicMap(),
      );
    });

    test('7 timeline: bundle devolve o mesmo que a facade', () {
      final facade = LocalExecutiveTimelineFacade(
        clock: clock,
        canExecutiveTimeline: true,
      );
      final lifecycle = LocalLifecycleFacade(
        clock: clock,
        canEventLifecycle: true,
      );
      final bundle = bundleWith(executiveTimeline: facade);

      final life = bundle.analyzeLifecycle('texto G', enrichFromUpstream: true);
      final viaBundle = bundle.buildTimeline(
        lifecycle: life.snapshot,
        preparation: null,
        daily: null,
        brain: null,
      );
      final direct = facade.build(
        lifecycle: life.snapshot,
        proposedFields: fields,
        tool: tool,
      );

      expect(
        _withoutIds(viaBundle?.toDeterministicMap()),
        _withoutIds(direct?.toDeterministicMap()),
      );
      expect(lifecycle.canEventLifecycle, isTrue);
    });

    test('8 cross-insights: bundle devolve o mesmo que a facade', () {
      final facade = LocalCrossModuleInsightsFacade(
        clock: clock,
        canCrossModuleInsights: true,
      );
      final lifecycle = LocalLifecycleFacade(
        clock: clock,
        canEventLifecycle: true,
      );
      final bundle = bundleWith(crossModuleInsights: facade);

      final life = lifecycle.analyze(
        sourceText: 'texto H',
        proposedFields: fields,
        sessionId: sessionId,
        tool: tool,
      );
      final viaBundle = bundle.buildCrossModuleInsights(
        lifecycle: life.snapshot,
        preparation: null,
        daily: null,
        brain: null,
        commercial: null,
        proposal: null,
        executiveTimeline: null,
      );
      final direct = facade.build(
        lifecycle: life.snapshot,
        proposedFields: fields,
        tool: tool,
      );

      expect(
        _withoutIds(viaBundle?.toDeterministicMap()),
        _withoutIds(direct?.toDeterministicMap()),
      );
    });
  });

  group('CP-P5 — a fonte guardada nas leituras comerciais', () {
    test('9 frase operacional crua passa direto', () {
      final facade = LocalCommercialFacade(
        clock: clock,
        canCommercialCopilot: true,
      );
      final bundle = bundleWith(commercial: facade);

      expect(
        bundle.runCommercial('criar evento dia 10').toDeterministicMap(),
        facade
            .runPipeline(
              sourceText: 'criar evento dia 10',
              proposedFields: fields,
              sessionId: sessionId,
              tool: tool,
            )
            .toDeterministicMap(),
      );
    });

    test(
      '10 termo "cliente" é normalizado para a frase que o planner entende',
      () {
        final facade = LocalCommercialFacade(
          clock: clock,
          canCommercialCopilot: true,
        );
        final bundle = bundleWith(commercial: facade);

        expect(
          bundle.runCommercial('quero ver o cliente Acme').toDeterministicMap(),
          facade
              .runPipeline(
                sourceText: 'Cadastrar cliente Acme',
                proposedFields: fields,
                sessionId: sessionId,
                tool: tool,
              )
              .toDeterministicMap(),
        );
      },
    );

    test('11 termo "contrato" é normalizado', () {
      final facade = LocalCommercialFacade(
        clock: clock,
        canCommercialCopilot: true,
      );
      final bundle = bundleWith(commercial: facade);

      expect(
        bundle
            .runCommercial('preciso de um contrato novo')
            .toDeterministicMap(),
        facade
            .runPipeline(
              sourceText: 'Criar contrato',
              proposedFields: fields,
              sessionId: sessionId,
              tool: tool,
            )
            .toDeterministicMap(),
      );
    });

    test('12 leitura de operações usa a mesma fonte guardada', () {
      final facade = LocalIntelligenceFacade(
        clock: clock,
        canOperationalIntelligence: true,
      );
      final bundle = bundleWith(intelligence: facade);

      expect(
        bundle.runIntelligence('como está o operacional?').toDeterministicMap(),
        facade
            .runPipeline(
              sourceText: 'Criar evento',
              proposedFields: fields,
              sessionId: sessionId,
              tool: tool,
            )
            .toDeterministicMap(),
      );
    });
  });

  group('CP-P5 — sem dedupe (guarda de regressão)', () {
    PlayLocalPipeline pipelineWith({
      required _CountingLifecycleObserver lifecycleObserver,
      required _CountingTimelineObserver timelineObserver,
      required _CountingInsightsObserver insightsObserver,
    }) {
      return PlayLocalPipeline(
        capabilities: const AssistantCapabilities(
          canEventLifecycle: true,
          canEventPreparation: true,
          canDailyOperations: true,
          canEventBrain: true,
          canProposalCopilot: true,
          canCommercialCopilot: true,
          canOperationalIntelligence: true,
          canExecutiveTimeline: true,
          canCrossModuleInsights: true,
        ),
        clock: clock,
        lifecycleFacade: LocalLifecycleFacade(
          clock: clock,
          canEventLifecycle: true,
          observer: lifecycleObserver,
        ),
        executiveTimelineFacade: LocalExecutiveTimelineFacade(
          clock: clock,
          canExecutiveTimeline: true,
          observer: timelineObserver,
        ),
        crossModuleInsightsFacade: LocalCrossModuleInsightsFacade(
          clock: clock,
          canCrossModuleInsights: true,
          observer: insightsObserver,
        ),
      );
    }

    test('13 os blocos timeline e cross-insights continuam lendo cada um a sua '
        'vez', () async {
      final lifecycleObserver = _CountingLifecycleObserver();
      final timelineObserver = _CountingTimelineObserver();
      final insightsObserver = _CountingInsightsObserver();

      final pipeline = pipelineWith(
        lifecycleObserver: lifecycleObserver,
        timelineObserver: timelineObserver,
        insightsObserver: insightsObserver,
      );

      // Dispara os DOIS blocos: "linha do tempo" ⇒ timeline;
      // "relações do evento" ⇒ cross-insights.
      final result = await pipeline.process(
        'me mostra a linha do tempo e as relações do evento',
      );

      expect(result.replyText, isNotEmpty);
      // Sem dedupe: lifecycle lê duas vezes (um bloco cada), timeline também.
      // Se alguém introduzir memorização, estes números caem para 1 e a
      // mudança de telemetria fica explícita aqui.
      expect(lifecycleObserver.records.length, 2);
      expect(timelineObserver.records.length, 2);
      expect(insightsObserver.records.length, 1);
    });

    test('14 um único bloco continua lendo uma única vez', () async {
      final lifecycleObserver = _CountingLifecycleObserver();
      final timelineObserver = _CountingTimelineObserver();
      final insightsObserver = _CountingInsightsObserver();

      final pipeline = pipelineWith(
        lifecycleObserver: lifecycleObserver,
        timelineObserver: timelineObserver,
        insightsObserver: insightsObserver,
      );

      final result = await pipeline.process('me mostra a linha do tempo');

      expect(result.replyText, isNotEmpty);
      expect(lifecycleObserver.records.length, 1);
      expect(timelineObserver.records.length, 1);
      expect(insightsObserver.records, isEmpty);
    });
  });

  group('CP-P5 — equivalência pela ponta', () {
    PlayLocalPipeline pipeline() => PlayLocalPipeline(
      capabilities: const AssistantCapabilities(
        canEventLifecycle: true,
        canEventPreparation: true,
        canDailyOperations: true,
        canEventBrain: true,
        canProposalCopilot: true,
        canCommercialCopilot: true,
        canOperationalIntelligence: true,
        canExecutiveTimeline: true,
        canCrossModuleInsights: true,
      ),
      clock: clock,
    );

    test('15 bloco timeline responde', () async {
      final result = await pipeline().process('me mostra a linha do tempo');
      expect(result.replyText, isNotEmpty);
    });

    test('16 bloco cross-insights responde', () async {
      final result = await pipeline().process('quais as relações do evento?');
      expect(result.replyText, isNotEmpty);
    });

    test('17 bloco individual de lifecycle responde', () async {
      final result = await pipeline().process('existe algum bloqueio?');
      expect(result.replyText, isNotEmpty);
    });

    test('18 bloco individual de daily responde', () async {
      final result = await pipeline().process('resumo do dia');
      expect(result.replyText, isNotEmpty);
    });

    test('19 bloco individual de brain responde', () async {
      final result = await pipeline().process('qual é a situação geral?');
      expect(result.replyText, isNotEmpty);
    });

    test('20 bloco comercial responde', () async {
      final result = await pipeline().process('como está o comercial?');
      expect(result.replyText, isNotEmpty);
    });

    test('21 bloco operacional responde', () async {
      final result = await pipeline().process('como está o operacional?');
      expect(result.replyText, isNotEmpty);
    });

    test('22 turno sem nenhum gatilho continua respondendo', () async {
      final result = await pipeline().process('oi');
      expect(result.replyText, isNotEmpty);
    });
  });
}
