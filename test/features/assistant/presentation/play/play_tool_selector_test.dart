import 'package:eventpro/features/assistant/models/assistant_confidence.dart';
import 'package:eventpro/features/assistant/models/assistant_intent.dart';
import 'package:eventpro/features/assistant/models/assistant_intent_type.dart';
import 'package:eventpro/features/assistant/presentation/play/play_local_pipeline.dart';
import 'package:eventpro/features/assistant/presentation/play/play_tool_selector.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:flutter_test/flutter_test.dart';

/// CP-P3 — `PlayToolSelector` é a **movimentação literal** do antigo
/// `PlayLocalPipeline._toolFor`.
///
/// A suíte trava a escada de palavras-chave completa — inclusive a precedência
/// entre os blocos, que é o que se perde silenciosamente numa movimentação — e,
/// no fim, prova pelo resultado do pipeline que o `toolId` continua saindo do
/// mesmo seletor.
void main() {
  const selector = PlayToolSelector();

  AssistantIntent intent(AssistantIntentType type) =>
      AssistantIntent(type: type, confidence: AssistantConfidence.none);

  String select(AssistantIntentType type, String raw) =>
      selector.select(type: type, raw: raw);

  void expectsTool(
    String raw,
    String expected, {
    AssistantIntentType type = AssistantIntentType.unknown,
  }) {
    expect(select(type, raw), expected, reason: 'raw="$raw" type=${type.name}');
  }

  group('CP-P3 — seletor: precedência', () {
    test('1 readQuote não tem ferramenta e vence qualquer palavra-chave', () {
      expectsTool('', '', type: AssistantIntentType.readQuote);
      // Mesmo com um termo que, para outro tipo, escolheria uma ferramenta.
      expectsTool('linha do tempo', '', type: AssistantIntentType.readQuote);
    });
  });

  group('CP-P3 — seletor: operational intelligence', () {
    test('2 inteligência operacional composta', () {
      for (final raw in const [
        'posso começar a montagem',
        'posso comecar a montagem',
        'consulta paralela',
        'consulta múltipla',
        'linha do tempo',
        'timeline',
        'cronologia',
        'sequência do evento',
        'insights entre módulos',
        'correlação',
        'cross module',
      ]) {
        expectsTool(raw, 'assistant.operationalIntelligence');
      }
    });

    test('3 situação geral / event brain', () {
      for (final raw in const [
        'qual é a situação geral',
        'o que mais preocupa hoje',
        'existe alguma inconsistência',
        'qual decisão devo tomar agora',
        'event brain',
        'decision center',
      ]) {
        expectsTool(raw, 'assistant.operationalIntelligence');
      }
    });

    test('4 prontidão do evento', () {
      for (final raw in const [
        'meu evento está pronto',
        'falta alguma coisa',
        'posso iniciar a montagem',
        'ready check',
        'prontidão do evento',
      ]) {
        expectsTool(raw, 'assistant.operationalIntelligence');
      }
    });

    test('5 dia do DJ', () {
      for (final raw in const [
        'como está meu dia',
        'o que precisa da minha atenção',
        'resumo do dia',
      ]) {
        expectsTool(raw, 'assistant.operationalIntelligence');
      }
    });

    test('6 ciclo de vida do evento', () {
      for (final raw in const [
        'como está meu evento',
        'estamos atrasados',
        'próximo passo',
        'existe algum bloqueio',
        'lifecycle',
      ]) {
        expectsTool(raw, 'assistant.operationalIntelligence');
      }
    });
  });

  group('CP-P3 — seletor: comercial', () {
    test('7 proposta cai no resumo comercial', () {
      for (final raw in const [
        'proposta',
        'posso enviar',
        'falta alguma informação',
        'pronto para proposta',
        'checklist da proposta',
      ]) {
        expectsTool(raw, 'assistant.commercialSummary');
      }
    });

    test('8 proposta com risco muda para riscos', () {
      expectsTool('proposta com risco', 'assistant.commercialRisks');
    });

    test('9 tipo comercial escolhe a ferramenta por palavra interna', () {
      const type = AssistantIntentType.consultativeCommercialContext;
      expectsTool('comercial risco', 'assistant.commercialRisks', type: type);
      expectsTool(
        'comercial oportunidade',
        'assistant.commercialOpportunities',
        type: type,
      );
      expectsTool('comercial sinal', 'assistant.commercialSignals', type: type);
      expectsTool(
        'comercial resumo',
        'assistant.commercialSummary',
        type: type,
      );
    });

    test('10 tipo comercial sem pista interna cai no contexto', () {
      expectsTool(
        'nada aqui',
        'assistant.commercialContext',
        type: AssistantIntentType.consultativeCommercialContext,
      );
    });
  });

  group('CP-P3 — seletor: multimodal', () {
    test('11 multimodal por tipo ou por texto', () {
      expectsTool('foto', 'assistant.multimodalAnalysis');
      expectsTool('áudio', 'assistant.multimodalAnalysis');
      expectsTool('transcrição do áudio', 'assistant.multimodalAnalysis');
      expectsTool(
        'nada aqui',
        'assistant.multimodalAnalysis',
        type: AssistantIntentType.consultativeMultimodalAnalysis,
      );
    });

    test('12 multimodal por palavra interna', () {
      expectsTool('foto com risco', 'assistant.multimodalRisks');
      expectsTool('foto requisito', 'assistant.multimodalRequirements');
      expectsTool('foto observação', 'assistant.multimodalObservations');
      expectsTool('foto resumo', 'assistant.multimodalSummary');
    });
  });

  group('CP-P3 — seletor: operacional e fallback', () {
    test('13 operacional por texto', () {
      expectsTool('operacional status', 'assistant.operationalStatus');
      expectsTool('operacional resumo', 'assistant.intelligenceSummary');
      expectsTool('operacional', 'assistant.operationalIntelligence');
      expectsTool('pendência', 'assistant.operationalIntelligence');
    });

    test('14 fallback consultivo', () {
      expectsTool('oi', 'assistant.commercialSummary');
      expectsTool('texto sem pista nenhuma', 'assistant.commercialSummary');
    });
  });

  group('CP-P3 — equivalência pela ponta (PlayLocalPipeline)', () {
    final now = DateTime.utc(2026, 8, 23, 12);

    PlayLocalPipeline pipeline() => PlayLocalPipeline(
      capabilities: AssistantCapabilities.localPlayUi(),
      clock: () => now,
    );

    test('15 o toolId do pipeline é o do seletor para o mesmo turno', () async {
      for (final text in const [
        'oi',
        'linha do tempo',
        'Como está minha agenda?',
        'resumo do orçamento ORC-2026-0001',
        'foto',
      ]) {
        final result = await pipeline().process(text);
        expect(
          result.toolId,
          selector.select(type: result.intentType, raw: text),
          reason: 'turno "$text"',
        );
      }
    });

    test('16 pista textual vence o tipo: "linha do tempo"', () async {
      final result = await pipeline().process('linha do tempo');

      expect(result.toolId, 'assistant.operationalIntelligence');
    });

    test('17 turno sem pista usa o fallback consultivo', () async {
      final result = await pipeline().process('oi');

      expect(result.toolId, 'assistant.commercialSummary');
    });

    test('18 leitura de orçamento continua sem ferramenta', () async {
      final result = await pipeline().process(
        'resumo do orçamento ORC-2026-0001',
      );

      expect(result.intentType, AssistantIntentType.readQuote);
      expect(result.toolId, '');
    });

    test('19 intent() do teste segue o contrato usado pelo seletor', () {
      // Guarda contra uma futura mudança no helper: o seletor só olha o tipo e
      // o texto, então um intent sem evidências deve bastar.
      expect(intent(AssistantIntentType.unknown).evidences, isEmpty);
    });
  });
}
