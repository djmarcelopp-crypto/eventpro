import 'package:eventpro/features/assistant/domain/play_ai_disclosure_consent/play_ai_disclosure_consent.dart';
import 'package:eventpro/features/assistant/domain/play_decision_brief/play_decision_brief.dart';
import 'package:eventpro/features/assistant/domain/play_evidence_explorer/play_evidence_explorer.dart';
import 'package:eventpro/features/assistant/domain/play_evidence_link_coverage/play_evidence_link_coverage.dart';
import 'package:eventpro/features/assistant/domain/play_follow_up_continuity/play_follow_up_continuity.dart';
import 'package:eventpro/features/assistant/domain/play_grounded_context_pack/play_grounded_context_pack.dart';
import 'package:eventpro/features/assistant/domain/play_guided_follow_ups/play_guided_follow_ups.dart';
import 'package:eventpro/features/assistant/domain/play_response_builder/play_response_builder.dart';
import 'package:eventpro/features/assistant/domain/play_turn_integrity/play_turn_integrity.dart';
import 'package:eventpro/features/assistant/domain/tools/assistant_tool.dart';
import 'package:eventpro/features/assistant/presentation/play/play_local_pipeline.dart';
import 'package:eventpro/features/assistant/presentation/play/play_turn_post_processor.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:flutter_test/flutter_test.dart';

/// CP-P6 — `PlayTurnPostProcessor` é a **movimentação literal** da cadeia
/// FEATURE-015..022 que vivia embutida em `PlayLocalPipeline.process`.
///
/// A suíte prova três coisas:
///
/// * **ordem** — 015 → 019 → 016 → 017 → 018 → 020 → 021 → 022, exatamente como
///   estava. Cada facade recebe um `clock` marcador; como todas consultam o
///   relógio ao iniciar, a sequência de marcadores é a própria ordem de execução;
/// * **exatamente uma vez** — cada etapa roda uma única vez por turno;
/// * **fidelidade** — o bundle de saída carrega o que cada facade devolveu, e o
///   pipeline continua montando o `PlayPipelineResult` a partir dele.
/// Contadores de invocação: as facades são classes comuns, então subclassar e
/// contar é a forma direta de provar "exatamente uma vez por turno" (as
/// observações que elas emitem são por chamada e não servem como contador).
class _CountingEvidenceExplorer extends LocalPlayEvidenceExplorerFacade {
  _CountingEvidenceExplorer({required super.canPlayEvidenceExplorer});

  int calls = 0;

  @override
  PlayEvidenceExplorerResult explore(PlayEvidenceExplorerInput input) {
    calls++;
    return super.explore(input);
  }
}

class _CountingLinkCoverage extends LocalPlayEvidenceLinkCoverageFacade {
  _CountingLinkCoverage({required super.canPlayEvidenceLinkCoverage});

  int calls = 0;

  @override
  PlayEvidenceLinkCoverageResult compose(PlayEvidenceLinkCoverageInput input) {
    calls++;
    return super.compose(input);
  }
}

class _CountingDecisionBrief extends LocalPlayDecisionBriefFacade {
  _CountingDecisionBrief({required super.canPlayDecisionBrief});

  int calls = 0;

  @override
  PlayDecisionBriefResult compose(PlayDecisionBriefInput input) {
    calls++;
    return super.compose(input);
  }
}

class _CountingGuidedFollowUps extends LocalPlayGuidedFollowUpsFacade {
  _CountingGuidedFollowUps({required super.canPlayGuidedFollowUps});

  int calls = 0;

  @override
  PlayGuidedFollowUpsResult compose(PlayGuidedFollowUpsInput input) {
    calls++;
    return super.compose(input);
  }
}

class _CountingFollowUpContinuity extends LocalPlayFollowUpContinuityFacade {
  _CountingFollowUpContinuity({required super.canPlayFollowUpContinuity});

  int calls = 0;

  @override
  PlayFollowUpContinuationResult compose(PlayFollowUpContinuationInput input) {
    calls++;
    return super.compose(input);
  }
}

class _CountingTurnIntegrity extends LocalPlayTurnIntegrityFacade {
  _CountingTurnIntegrity({required super.canPlayTurnIntegrity});

  int calls = 0;

  @override
  PlayTurnIntegrityResult compose(PlayTurnIntegrityInput input) {
    calls++;
    return super.compose(input);
  }
}

class _CountingGroundedContextPack extends LocalPlayGroundedContextPackFacade {
  _CountingGroundedContextPack({required super.canPlayGroundedContextPack});

  int calls = 0;

  @override
  PlayGroundedContextPackResult compose(PlayGroundedContextPackInput input) {
    calls++;
    return super.compose(input);
  }
}

class _CountingAiConsent extends LocalPlayAiConsentFacade {
  _CountingAiConsent({required super.canPlayAiConsent});

  int calls = 0;

  @override
  PlayAiConsentResult prepareDisclosure(PlayAiConsentPrepareInput input) {
    calls++;
    return super.prepareDisclosure(input);
  }
}

void main() {
  final now = DateTime.utc(2026, 8, 23, 12);

  /// Constrói os 8 facades da cadeia, cada um registrando seu rótulo no
  /// [order] no instante em que consulta o relógio.
  ({PlayTurnPostProcessor processor, List<String> order}) buildProcessor() {
    final order = <String>[];

    DateTime Function() marker(String label) {
      return () {
        order.add(label);
        return now;
      };
    }

    return (
      processor: PlayTurnPostProcessor(
        evidenceExplorerFacade: LocalPlayEvidenceExplorerFacade(
          canPlayEvidenceExplorer: true,
          clock: marker('015'),
        ),
        evidenceLinkCoverageFacade: LocalPlayEvidenceLinkCoverageFacade(
          canPlayEvidenceLinkCoverage: true,
          clock: marker('019'),
        ),
        decisionBriefFacade: LocalPlayDecisionBriefFacade(
          canPlayDecisionBrief: true,
          clock: marker('016'),
        ),
        guidedFollowUpsFacade: LocalPlayGuidedFollowUpsFacade(
          canPlayGuidedFollowUps: true,
          clock: marker('017'),
        ),
        followUpContinuityFacade: LocalPlayFollowUpContinuityFacade(
          canPlayFollowUpContinuity: true,
          clock: marker('018'),
        ),
        turnIntegrityFacade: LocalPlayTurnIntegrityFacade(
          canPlayTurnIntegrity: true,
          clock: marker('020'),
        ),
        groundedContextPackFacade: LocalPlayGroundedContextPackFacade(
          canPlayGroundedContextPack: true,
          clock: marker('021'),
        ),
        aiConsentFacade: LocalPlayAiConsentFacade(
          canPlayAiConsent: true,
          clock: marker('022'),
        ),
      ),
      order: order,
    );
  }

  PlayTurnPostProcessingInput input({
    String evidenceMessageId = 'p-auto-1',
    bool isReadQuote = false,
    List<AssistantToolReference> toolReferences = const [],
  }) {
    return PlayTurnPostProcessingInput(
      evidenceMessageId: evidenceMessageId,
      blueprint: null,
      correlationId: 'play-1-1000',
      isReadQuote: isReadQuote,
      toolReferences: toolReferences,
      followUpAnchor: null,
      originState: null,
      userMessageId: 'user-1',
      compositionResult: const PlayResponseCompositionResult(
        status: PlayResponseCompositionStatus.composed,
      ),
      destination: null,
    );
  }

  group('CP-P6 — ordem da cadeia', () {
    test('1 as etapas rodam na ordem 015→019→016→017→018→020→021→022', () {
      final built = buildProcessor();

      built.processor.process(input());

      // Primeira aparição de cada marcador = ordem de execução.
      final order = <String>[];
      for (final label in built.order) {
        if (!order.contains(label)) order.add(label);
      }

      expect(order, ['015', '019', '016', '017', '018', '020', '021', '022']);
    });

    test('2 019 roda depois de 015 e antes de 016', () {
      final built = buildProcessor();

      built.processor.process(input());

      final first = <String, int>{};
      for (var i = 0; i < built.order.length; i++) {
        first.putIfAbsent(built.order[i], () => i);
      }

      expect(first['015']!, lessThan(first['019']!));
      expect(first['019']!, lessThan(first['016']!));
    });

    test('3 a ordem é estável entre turnos', () {
      final built = buildProcessor();

      built.processor.process(input(evidenceMessageId: 'p-auto-1'));
      final firstRun = List<String>.from(built.order);
      built.order.clear();
      built.processor.process(input(evidenceMessageId: 'p-auto-2'));

      expect(built.order, firstRun);
    });
  });

  group('CP-P6 — exatamente uma vez por turno', () {
    test('4 cada etapa roda uma única vez', () {
      final explorer = _CountingEvidenceExplorer(canPlayEvidenceExplorer: true);
      final coverage = _CountingLinkCoverage(canPlayEvidenceLinkCoverage: true);
      final brief = _CountingDecisionBrief(canPlayDecisionBrief: true);
      final followUps = _CountingGuidedFollowUps(canPlayGuidedFollowUps: true);
      final continuity = _CountingFollowUpContinuity(
        canPlayFollowUpContinuity: true,
      );
      final integrity = _CountingTurnIntegrity(canPlayTurnIntegrity: true);
      final pack = _CountingGroundedContextPack(
        canPlayGroundedContextPack: true,
      );
      final consent = _CountingAiConsent(canPlayAiConsent: true);

      final processor = PlayTurnPostProcessor(
        evidenceExplorerFacade: explorer,
        evidenceLinkCoverageFacade: coverage,
        decisionBriefFacade: brief,
        guidedFollowUpsFacade: followUps,
        followUpContinuityFacade: continuity,
        turnIntegrityFacade: integrity,
        groundedContextPackFacade: pack,
        aiConsentFacade: consent,
      );

      processor.process(input());

      Map<String, int> counts() => {
        '015': explorer.calls,
        '019': coverage.calls,
        '016': brief.calls,
        '017': followUps.calls,
        '018': continuity.calls,
        '020': integrity.calls,
        '021': pack.calls,
        '022': consent.calls,
      };

      for (final entry in counts().entries) {
        expect(entry.value, 1, reason: 'FEATURE-${entry.key} após 1 turno');
      }

      // Um turno por chamada: dois turnos ⇒ duas invocações de cada etapa.
      processor.process(input());
      for (final entry in counts().entries) {
        expect(entry.value, 2, reason: 'FEATURE-${entry.key} após 2 turnos');
      }
    });

    test('5 o resultado traz uma entrada por etapa', () {
      final built = buildProcessor();

      final result = built.processor.process(input());

      expect(result.evidenceExplorer, isNotNull);
      expect(result.evidenceLinkCoverage, isNotNull);
      expect(result.decisionBrief, isNotNull);
      expect(result.guidedFollowUps, isNotNull);
      expect(result.followUpContinuation, isNotNull);
      expect(result.turnIntegrity, isNotNull);
      expect(result.groundedContextPack, isNotNull);
      expect(result.aiConsent, isNotNull);
    });
  });

  group('CP-P6 — fidelidade do repasse', () {
    test('6 a cadeia é determinística para a mesma entrada', () {
      // Processors frescos: os contadores de observação são cumulativos por
      // facade, então comparar duas chamadas no mesmo processor carregaria o
      // histórico. Com facades novas, o conteúdo tem de ser idêntico.
      final first = buildProcessor().processor.process(input());
      final second = buildProcessor().processor.process(input());

      expect(
        second.evidenceExplorer.toDeterministicMap(),
        first.evidenceExplorer.toDeterministicMap(),
      );
      expect(
        second.evidenceLinkCoverage.toDeterministicMap(),
        first.evidenceLinkCoverage.toDeterministicMap(),
      );
      expect(
        second.decisionBrief.toDeterministicMap(),
        first.decisionBrief.toDeterministicMap(),
      );
      expect(
        second.guidedFollowUps.toDeterministicMap(),
        first.guidedFollowUps.toDeterministicMap(),
      );
      expect(
        second.followUpContinuation.toDeterministicMap(),
        first.followUpContinuation.toDeterministicMap(),
      );
      expect(
        second.turnIntegrity.toDeterministicMap(),
        first.turnIntegrity.toDeterministicMap(),
      );
      expect(
        second.groundedContextPack.toDeterministicMap(),
        first.groundedContextPack.toDeterministicMap(),
      );
      expect(
        second.aiConsent.toDeterministicMap(),
        first.aiConsent.toDeterministicMap(),
      );
    });

    test('7 readQuote esvazia as referências navegáveis (FEATURE-019)', () {
      // 'agendaBlock' é um kind aceito: a referência é projetada em link.
      const navigable = [
        AssistantToolReference(
          key: 'bloco',
          value: 'agenda-1',
          kind: 'agendaBlock',
        ),
      ];

      // Cada caso em um processor fresco, para não somar contadores.
      final withRefs = buildProcessor().processor.process(
        input(toolReferences: navigable),
      );
      final asReadQuote = buildProcessor().processor.process(
        input(isReadQuote: true, toolReferences: navigable),
      );

      final withRefsObs = withRefs.evidenceLinkCoverage.observation
          .toDeterministicMap();
      final readQuoteObs = asReadQuote.evidenceLinkCoverage.observation
          .toDeterministicMap();

      // Com referências, 019 vê 1; em readQuote, o número público do ORC nunca
      // vira entidade navegável, então 019 vê 0.
      expect(withRefsObs['toolReferencesSeen'], 1);
      expect(readQuoteObs['toolReferencesSeen'], 0);
      expect(readQuoteObs['toolReferencesAccepted'], 0);
    });

    test(
      '8 o pack ancorado nunca permite transmissão externa (FEATURE-021)',
      () {
        final built = buildProcessor();

        final result = built.processor.process(input());

        final pack = result.groundedContextPack.toDeterministicMap();
        expect(pack['externalTransmissionAllowed'], isFalse);
        expect(pack['altersReply'], isFalse);
      },
    );

    test('9 a divulgação não autoriza nada (FEATURE-022)', () {
      final built = buildProcessor();

      final result = built.processor.process(input());

      final consent = result.aiConsent.toDeterministicMap();
      // Disclosure does not authorize; generation stays on controller decisions.
      expect(consent['causesTransmission'], isFalse);
      expect(consent['invokesProvider'], isFalse);
      expect(consent['altersReply'], isFalse);
    });

    test('10 capability desligada não quebra a cadeia', () {
      final order = <String>[];
      DateTime Function() marker(String label) => () {
        order.add(label);
        return now;
      };

      final processor = PlayTurnPostProcessor(
        // Todas desligadas: cada facade devolve o resultado "disabled".
        evidenceExplorerFacade: LocalPlayEvidenceExplorerFacade(
          canPlayEvidenceExplorer: false,
          clock: marker('015'),
        ),
        evidenceLinkCoverageFacade: LocalPlayEvidenceLinkCoverageFacade(
          canPlayEvidenceLinkCoverage: false,
          clock: marker('019'),
        ),
        decisionBriefFacade: LocalPlayDecisionBriefFacade(
          canPlayDecisionBrief: false,
          clock: marker('016'),
        ),
        guidedFollowUpsFacade: LocalPlayGuidedFollowUpsFacade(
          canPlayGuidedFollowUps: false,
          clock: marker('017'),
        ),
        followUpContinuityFacade: LocalPlayFollowUpContinuityFacade(
          canPlayFollowUpContinuity: false,
          clock: marker('018'),
        ),
        turnIntegrityFacade: LocalPlayTurnIntegrityFacade(
          canPlayTurnIntegrity: false,
          clock: marker('020'),
        ),
        groundedContextPackFacade: LocalPlayGroundedContextPackFacade(
          canPlayGroundedContextPack: false,
          clock: marker('021'),
        ),
        aiConsentFacade: LocalPlayAiConsentFacade(
          canPlayAiConsent: false,
          clock: marker('022'),
        ),
      );

      final result = processor.process(input());

      // A cadeia continua produzindo um resultado coerente, etapa por etapa.
      expect(result.evidenceExplorer, isNotNull);
      expect(result.groundedContextPack, isNotNull);
      expect(result.aiConsent, isNotNull);
    });
  });

  group('CP-P6 — equivalência pela ponta (PlayLocalPipeline)', () {
    PlayLocalPipeline pipeline() => PlayLocalPipeline(
      capabilities: const AssistantCapabilities(
        canPlayEvidenceExplorer: true,
        canPlayEvidenceLinkCoverage: true,
        canPlayDecisionBrief: true,
        canPlayGuidedFollowUps: true,
        canPlayFollowUpContinuity: true,
        canPlayTurnIntegrity: true,
        canPlayGroundedContextPack: true,
        canPlayAiConsent: true,
        canEventLifecycle: true,
      ),
      clock: () => now,
    );

    test('11 o pipeline entrega o resultado da cadeia', () async {
      final result = await pipeline().process('Como está minha agenda hoje?');

      expect(result.evidenceExplorer, isNotNull);
      expect(result.evidenceLinkCoverage, isNotNull);
      expect(result.decisionBrief, isNotNull);
      expect(result.guidedFollowUps, isNotNull);
      expect(result.followUpContinuation, isNotNull);
      expect(result.turnIntegrity, isNotNull);
      expect(result.groundedContextPack, isNotNull);
      expect(result.aiConsent, isNotNull);
    });

    test('12 turno social também passa pela cadeia', () async {
      final result = await pipeline().process('oi');

      expect(result.replyText, isNotEmpty);
      expect(result.groundedContextPack, isNotNull);
    });

    test('13 turno operacional passa pela cadeia', () async {
      final result = await pipeline().process('existe algum bloqueio?');

      expect(result.replyText, isNotEmpty);
      expect(result.turnIntegrity, isNotNull);
    });

    test(
      '14 turnos seguidos continuam produzindo resultados completos',
      () async {
        final p = pipeline();

        final first = await p.process('Como está minha agenda hoje?');
        final second = await p.process('e amanhã?');

        expect(first.groundedContextPack, isNotNull);
        expect(second.groundedContextPack, isNotNull);
        // O turno é monotônico: cada turno tem sua própria correlação.
        expect(second.correlationId, isNot(first.correlationId));
      },
    );
  });
}
