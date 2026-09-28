import 'package:eventpro/features/assistant/domain/play_agenda_actions/play_agenda_actions.dart';
import 'package:eventpro/features/assistant/domain/play_ai_disclosure_consent/play_ai_disclosure_consent.dart';
import 'package:eventpro/features/assistant/domain/play_decision_brief/play_decision_brief.dart';
import 'package:eventpro/features/assistant/domain/play_evidence_explorer/play_evidence_explorer.dart';
import 'package:eventpro/features/assistant/domain/play_evidence_link_coverage/play_evidence_link_coverage.dart';
import 'package:eventpro/features/assistant/domain/play_follow_up_continuity/play_follow_up_continuity.dart';
import 'package:eventpro/features/assistant/domain/play_grounded_context_pack/play_grounded_context_pack.dart';
import 'package:eventpro/features/assistant/domain/play_guided_follow_ups/play_guided_follow_ups.dart';
import 'package:eventpro/features/assistant/domain/play_response_builder/play_response_builder.dart';
import 'package:eventpro/features/assistant/domain/play_turn_integrity/play_turn_integrity.dart';
import 'package:eventpro/features/assistant/models/assistant_intent_type.dart';
import 'package:eventpro/features/assistant/presentation/play/play_local_pipeline.dart';
import 'package:eventpro/features/assistant/presentation/play/play_pipeline_result_assembler.dart';
import 'package:eventpro/features/assistant/presentation/play/play_turn_post_processor.dart';
import 'package:eventpro/features/assistant/presentation/play/play_view_models.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:flutter_test/flutter_test.dart';

/// CP-P8 — `PlayPipelineResultAssembler` é o único lugar onde um
/// [PlayPipelineResult] é montado.
///
/// A suíte cobre:
///
/// * **mapeamento campo a campo** — o que entra sai no campo certo, sem sobras;
/// * **as três receitas** — turno de leitura, mutação de agenda e resposta curta
///   local. Cada uma tem uma política própria (confiança, intent, tool) e todas
///   concordam num ponto: `altersErp`/`executes` só são verdadeiros quando
///   alguém verificou a escrita de verdade;
/// * **o re-export** — [PlayPipelineResult] deixou de ser declarado no pipeline,
///   então este arquivo **não** importa `play_pipeline_result.dart`. Se a
///   re-exportação sumisse, o teste não compilaria.
void main() {
  const assembler = PlayPipelineResultAssembler();

  /// Bundle real da cadeia FEATURE-015..022, com as facades desligadas (o que
  /// importa aqui é a identidade dos objetos, não o conteúdo).
  PlayTurnPostProcessingResult postProcessing() {
    final now = DateTime.utc(2026, 8, 23, 12);
    return PlayTurnPostProcessor(
      evidenceExplorerFacade: LocalPlayEvidenceExplorerFacade(
        canPlayEvidenceExplorer: false,
        clock: () => now,
      ),
      evidenceLinkCoverageFacade: LocalPlayEvidenceLinkCoverageFacade(
        canPlayEvidenceLinkCoverage: false,
        clock: () => now,
      ),
      decisionBriefFacade: LocalPlayDecisionBriefFacade(
        canPlayDecisionBrief: false,
        clock: () => now,
      ),
      guidedFollowUpsFacade: LocalPlayGuidedFollowUpsFacade(
        canPlayGuidedFollowUps: false,
        clock: () => now,
      ),
      followUpContinuityFacade: LocalPlayFollowUpContinuityFacade(
        canPlayFollowUpContinuity: false,
        clock: () => now,
      ),
      turnIntegrityFacade: LocalPlayTurnIntegrityFacade(
        canPlayTurnIntegrity: false,
        clock: () => now,
      ),
      groundedContextPackFacade: LocalPlayGroundedContextPackFacade(
        canPlayGroundedContextPack: false,
        clock: () => now,
      ),
      aiConsentFacade: LocalPlayAiConsentFacade(
        canPlayAiConsent: false,
        clock: () => now,
      ),
    ).process(
      const PlayTurnPostProcessingInput(
        evidenceMessageId: 'p-auto-1',
        blueprint: null,
        correlationId: 'play-1-1000',
        isReadQuote: false,
        toolReferences: [],
        followUpAnchor: null,
        originState: null,
        userMessageId: 'user-1',
        compositionResult: PlayResponseCompositionResult(
          status: PlayResponseCompositionStatus.composed,
        ),
        destination: null,
      ),
    );
  }

  group('CP-P8 — forTurn (turno de leitura)', () {
    test('1 reporta a confiança a partir do score', () {
      final pp = postProcessing();

      String label(double score) => assembler
          .forTurn(
            replyText: 'oi',
            intentType: AssistantIntentType.checkSchedule,
            toolId: 't',
            correlationId: 'c',
            confidenceScore: score,
            postProcessing: pp,
          )
          .confidenceLabel!;

      // Mesmos limiares de translateConfidence.
      expect(label(0.9), 'Alta confiança');
      expect(label(0.75), 'Alta confiança');
      expect(label(0.5), 'Média confiança');
      expect(label(0.45), 'Média confiança');
      expect(label(0.1), 'Baixa confiança');
      expect(label(0.0), 'Baixa confiança');
    });

    test('2 um turno de leitura nunca altera o ERP', () {
      final r = assembler.forTurn(
        replyText: 'oi',
        intentType: AssistantIntentType.unknown,
        toolId: 't',
        correlationId: 'c',
        confidenceScore: 0.9,
        postProcessing: postProcessing(),
      );

      expect(r.altersErp, isFalse);
      expect(r.executes, isFalse);
    });

    test('3 a cadeia de pós-processamento chega inteira', () {
      final pp = postProcessing();
      final r = assembler.forTurn(
        replyText: 'oi',
        intentType: AssistantIntentType.unknown,
        toolId: 't',
        correlationId: 'c',
        confidenceScore: 0.9,
        postProcessing: pp,
      );

      expect(identical(r.evidenceExplorer, pp.evidenceExplorer), isTrue);
      expect(
        identical(r.evidenceLinkCoverage, pp.evidenceLinkCoverage),
        isTrue,
      );
      expect(identical(r.decisionBrief, pp.decisionBrief), isTrue);
      expect(identical(r.guidedFollowUps, pp.guidedFollowUps), isTrue);
      expect(
        identical(r.followUpContinuation, pp.followUpContinuation),
        isTrue,
      );
      expect(identical(r.turnIntegrity, pp.turnIntegrity), isTrue);
      expect(identical(r.groundedContextPack, pp.groundedContextPack), isTrue);
      expect(identical(r.aiConsent, pp.aiConsent), isTrue);
    });

    test('4 campos opcionais mantêm os defaults do resultado', () {
      final r = assembler.forTurn(
        replyText: 'oi',
        intentType: AssistantIntentType.unknown,
        toolId: 't',
        correlationId: 'c',
        confidenceScore: 0.9,
        postProcessing: postProcessing(),
      );

      expect(r.limitation, isNull);
      expect(r.operational, isNull);
      expect(r.commercial, isNull);
      expect(r.modelSelection, isNull);
      expect(r.modelReplyUsed, isFalse);
      expect(r.recommendations, isEmpty);
      expect(r.insights, isEmpty);
    });

    test('5 cada campo recebe exatamente o valor que entrou', () {
      final pp = postProcessing();
      const contextMemory = PlayContextMemoryDebugViewModel(enabled: true);
      const operationalMemory = PlayOperationalMemoryDebugViewModel(
        enabled: true,
      );
      const dateResolution = PlayDateResolutionDebugViewModel(enabled: true);
      const queryPlanner = PlayQueryPlannerDebugViewModel(enabled: true);
      const synthesis = PlaySynthesisDebugViewModel(enabled: true);
      const orchestrator = PlayOrchestratorDebugViewModel(enabled: true);
      const recommendation = PlayRecommendationViewModel(
        title: 'Ligar para o cliente',
        typeLabel: 'Ação',
        priorityLabel: 'Alta',
        reason: 'Contrato pendente',
        confidenceLabel: 'Alta confiança',
        statusLabel: 'Sugerida',
      );
      const insight = PlayInsightViewModel(
        title: 'Margem baixa',
        typeLabel: 'Financeiro',
        severityLabel: 'Atenção',
        description: 'Margem abaixo do alvo',
        sourcesLabel: 'Orçamentos',
        confidenceLabel: 'Alta confiança',
      );

      final r = assembler.forTurn(
        replyText: 'resposta',
        intentType: AssistantIntentType.createEvent,
        toolId: 'createEvent',
        correlationId: 'play-7-123',
        confidenceScore: 0.8,
        postProcessing: pp,
        limitation: 'sem dados suficientes',
        orchestrator: orchestrator,
        contextMemory: contextMemory,
        operationalMemory: operationalMemory,
        dateResolution: dateResolution,
        queryPlanner: queryPlanner,
        synthesis: synthesis,
        modelReplyUsed: true,
        recommendations: const [recommendation],
        insights: const [insight],
      );

      expect(r.replyText, 'resposta');
      expect(r.intentType, AssistantIntentType.createEvent);
      expect(r.toolId, 'createEvent');
      expect(r.correlationId, 'play-7-123');
      expect(r.confidenceLabel, 'Alta confiança');
      expect(r.limitation, 'sem dados suficientes');
      expect(identical(r.orchestrator, orchestrator), isTrue);
      expect(identical(r.contextMemory, contextMemory), isTrue);
      expect(identical(r.operationalMemory, operationalMemory), isTrue);
      expect(identical(r.dateResolution, dateResolution), isTrue);
      expect(identical(r.queryPlanner, queryPlanner), isTrue);
      expect(identical(r.synthesis, synthesis), isTrue);
      expect(r.modelReplyUsed, isTrue);
      expect(r.recommendations.single.title, 'Ligar para o cliente');
      expect(r.insights.single.title, 'Margem baixa');
    });
  });

  group('CP-P8 — forAgendaAction (mutação de agenda)', () {
    test('6 responde sempre como createEvent', () {
      final r = assembler.forAgendaAction(
        replyText: 'Posso criar?',
        correlationId: 'c',
      );

      expect(r.intentType, AssistantIntentType.createEvent);
      expect(r.toolId, PlayAgendaActionId.createEvent.wireName);
      expect(r.confidenceLabel, 'Alta confiança');
    });

    test('7 por si só nunca afirma que escreveu', () {
      final r = assembler.forAgendaAction(
        replyText: 'Posso criar?',
        correlationId: 'c',
      );

      expect(r.altersErp, isFalse);
      expect(r.executes, isFalse);
    });

    test('8 os flags de escrita atravessam quando verificados', () {
      final r = assembler.forAgendaAction(
        replyText: 'Evento criado com sucesso.',
        correlationId: 'c',
        altersErp: true,
        executes: true,
      );

      expect(r.altersErp, isTrue);
      expect(r.executes, isTrue);
    });

    test('9 a memória operacional é repassada', () {
      const vm = PlayOperationalMemoryDebugViewModel(enabled: true);
      final r = assembler.forAgendaAction(
        replyText: 'Posso criar?',
        correlationId: 'c',
        operationalMemory: vm,
      );

      expect(identical(r.operationalMemory, vm), isTrue);
    });
  });

  group('CP-P8 — forEarlyReply (resposta curta local)', () {
    test('10 reporta confiança baixa e nunca altera o ERP', () {
      final r = assembler.forEarlyReply(
        replyText: 'Sem problema.',
        intentType: AssistantIntentType.unknown,
        toolId: 'conversational',
        correlationId: 'c',
      );

      expect(r.confidenceLabel, 'Baixa confiança');
      expect(r.altersErp, isFalse);
      expect(r.executes, isFalse);
    });

    test('11 preserva intent e tool recebidos', () {
      final r = assembler.forEarlyReply(
        replyText: 'Sem problema.',
        intentType: AssistantIntentType.updateEvent,
        toolId: 'cancelEvent',
        correlationId: 'play-3-999',
      );

      expect(r.intentType, AssistantIntentType.updateEvent);
      expect(r.toolId, 'cancelEvent');
      expect(r.correlationId, 'play-3-999');
    });
  });

  group('CP-P8 — política comparada entre as três receitas', () {
    final pp = postProcessing();

    PlayPipelineResult turn() => assembler.forTurn(
      replyText: 'r',
      intentType: AssistantIntentType.unknown,
      toolId: 't',
      correlationId: 'c',
      confidenceScore: 0.9,
      postProcessing: pp,
    );

    PlayPipelineResult agenda() =>
        assembler.forAgendaAction(replyText: 'r', correlationId: 'c');

    PlayPipelineResult early() => assembler.forEarlyReply(
      replyText: 'r',
      intentType: AssistantIntentType.unknown,
      toolId: 't',
      correlationId: 'c',
    );

    test('12 nenhuma receita altera o ERP por padrão', () {
      for (final r in [turn(), agenda(), early()]) {
        expect(r.altersErp, isFalse);
        expect(r.executes, isFalse);
      }
    });

    test('13 só a mutação de agenda se anuncia como createEvent', () {
      expect(turn().intentType, AssistantIntentType.unknown);
      expect(agenda().intentType, AssistantIntentType.createEvent);
      expect(early().intentType, AssistantIntentType.unknown);
    });

    test('14 a resposta curta é a única com confiança baixa', () {
      expect(turn().confidenceLabel, 'Alta confiança');
      expect(agenda().confidenceLabel, 'Alta confiança');
      expect(early().confidenceLabel, 'Baixa confiança');
    });
  });

  group('CP-P8 — o pipeline monta pelo assembler', () {
    test('15 turno de leitura chega como resultado de leitura', () async {
      final r = await PlayLocalPipeline(
        capabilities: const AssistantCapabilities(),
        clock: () => DateTime.utc(2026, 8, 23, 12),
      ).process('oi');

      expect(r.replyText, isNotEmpty);
      // Um turno de leitura jamais pode ser confundido com uma mutação.
      expect(r.altersErp, isFalse);
      expect(r.executes, isFalse);
    });

    test('16 a mutação de agenda é montada com os flags do handler', () async {
      final port = _FakePort()
        ..state = PlayAgendaActionState.awaitingConfirmation
        ..summary = 'Posso criar "Aniversário".';
      final p = PlayLocalPipeline(
        capabilities: const AssistantCapabilities(canExecuteCreateEvent: true),
        agendaActions: port,
        clock: () => DateTime.utc(2026, 10, 1, 9),
      );

      final preview = await p.process(
        'Quero agendar um aniversário para 10/10/2026 das 18h às 23h',
      );

      expect(preview.intentType, AssistantIntentType.createEvent);
      expect(preview.toolId, PlayAgendaActionId.createEvent.wireName);
      expect(preview.confidenceLabel, 'Alta confiança');
      expect(preview.altersErp, isFalse);
      expect(preview.executes, isFalse);

      port.verified = PlayAgendaEventSnapshot(
        title: 'Aniversário',
        start: DateTime(2026, 10, 10, 18),
        end: DateTime(2026, 10, 10, 23),
      );
      final executed = await p.process('Sim, pode criar');

      expect(executed.altersErp, isTrue);
      expect(executed.executes, isTrue);
      expect(executed.replyText, contains('Evento criado com sucesso'));
    });
  });
}

class _FakePort implements PlayAgendaActionPort {
  PlayAgendaActionState state = PlayAgendaActionState.awaitingConfirmation;
  String summary = 'Posso criar o evento.';
  PlayAgendaEventSnapshot? verified;

  @override
  Future<PlayAgendaActionPlan> prepare({
    required PlayAgendaActionRequest request,
    required bool enabled,
  }) async {
    return PlayAgendaActionPlan(
      actionId: PlayAgendaActionId.createEvent,
      state: state,
      request: request,
      summary: summary,
    );
  }

  @override
  Future<PlayAgendaActionExecutionResult> execute({
    required PlayAgendaActionPlan plan,
    required bool userConfirmed,
  }) async {
    return PlayAgendaActionExecutionResult(
      actionId: PlayAgendaActionId.createEvent,
      succeeded: true,
      verified: verified,
    );
  }
}
