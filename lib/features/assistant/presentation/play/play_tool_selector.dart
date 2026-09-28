import '../../models/assistant_intent_type.dart';

/// CP-P3 — which read tool answers a turn.
///
/// Verbatim move of `PlayLocalPipeline._toolFor`: the same keyword ladder, the
/// same precedence and the same fallback. The pipeline calls it from the exact
/// place it used to call the private method.
///
/// Deliberately unchanged: this only *names* the tool. Execution stays in the
/// pipeline, a quote turn still carries no tool, and the multimodal helpers
/// (`_multimodalType`, `_tagsFrom`) stay where they were — they belong to the
/// multimodal block, not to tool selection.
class PlayToolSelector {
  const PlayToolSelector();

  String select({required AssistantIntentType type, required String raw}) {
    if (type == AssistantIntentType.readQuote) {
      return '';
    }
    final folded = raw.toLowerCase();
    if (folded.contains('posso começar a montagem') ||
        folded.contains('posso comecar a montagem') ||
        folded.contains('consulta paralela') ||
        folded.contains('consulta múltipla') ||
        folded.contains('consulta multipla') ||
        folded.contains('linha do tempo') ||
        folded.contains('timeline') ||
        folded.contains('cronologia') ||
        folded.contains('sequência do evento') ||
        folded.contains('sequencia do evento') ||
        folded.contains('insights entre módulos') ||
        folded.contains('insights entre modulos') ||
        folded.contains('correlação') ||
        folded.contains('correlacao') ||
        folded.contains('cross module')) {
      return 'assistant.operationalIntelligence';
    }
    if (folded.contains('qual é a situação geral') ||
        folded.contains('qual e a situacao geral') ||
        folded.contains('situação geral') ||
        folded.contains('situacao geral') ||
        folded.contains('o que mais preocupa hoje') ||
        folded.contains('existe alguma inconsistência') ||
        folded.contains('existe alguma inconsistencia') ||
        folded.contains('qual decisão devo tomar agora') ||
        folded.contains('qual decisao devo tomar agora') ||
        folded.contains('event brain') ||
        folded.contains('decision center')) {
      return 'assistant.operationalIntelligence';
    }
    if (folded.contains('meu evento está pronto') ||
        folded.contains('meu evento esta pronto') ||
        folded.contains('falta alguma coisa') ||
        folded.contains('posso iniciar a montagem') ||
        folded.contains('iniciar a montagem') ||
        folded.contains('ready check') ||
        folded.contains('prontidão do evento') ||
        folded.contains('prontidao do evento') ||
        folded.contains('está preparado') ||
        folded.contains('esta preparado')) {
      return 'assistant.operationalIntelligence';
    }
    if (folded.contains('como está meu dia') ||
        folded.contains('como esta meu dia') ||
        folded.contains('o que precisa da minha atenção') ||
        folded.contains('qual evento é prioridade') ||
        folded.contains('qual evento e prioridade') ||
        folded.contains('resumo do dia') ||
        folded.contains('meu dia')) {
      return 'assistant.operationalIntelligence';
    }
    if (folded.contains('como está meu evento') ||
        folded.contains('como esta meu evento') ||
        folded.contains('estamos atrasados') ||
        folded.contains('próximo passo') ||
        folded.contains('proximo passo') ||
        folded.contains('existe algum bloqueio') ||
        folded.contains('ciclo de vida') ||
        folded.contains('lifecycle') ||
        folded.contains('fase do evento')) {
      return 'assistant.operationalIntelligence';
    }
    if (folded.contains('proposta') ||
        folded.contains('posso enviar') ||
        folded.contains('falta alguma informação') ||
        folded.contains('falta alguma informacao') ||
        folded.contains('pronto para proposta') ||
        folded.contains('checklist da proposta')) {
      // Reuse commercial summary tool — catalog stays at 225.
      if (folded.contains('risco')) return 'assistant.commercialRisks';
      return 'assistant.commercialSummary';
    }
    if (type.name.contains('Commercial') ||
        folded.contains('comercial') ||
        folded.contains('oportunidade')) {
      if (folded.contains('risco')) return 'assistant.commercialRisks';
      if (folded.contains('oportunidade')) {
        return 'assistant.commercialOpportunities';
      }
      if (folded.contains('sinal')) return 'assistant.commercialSignals';
      if (folded.contains('resumo')) return 'assistant.commercialSummary';
      return 'assistant.commercialContext';
    }
    if (type.name.contains('Multimodal') ||
        folded.contains('foto') ||
        folded.contains('áudio') ||
        folded.contains('audio') ||
        folded.contains('transcri')) {
      if (folded.contains('risco')) return 'assistant.multimodalRisks';
      if (folded.contains('requisito')) {
        return 'assistant.multimodalRequirements';
      }
      if (folded.contains('observ')) return 'assistant.multimodalObservations';
      if (folded.contains('resumo')) return 'assistant.multimodalSummary';
      return 'assistant.multimodalAnalysis';
    }
    if (type.name.contains('Intelligence') ||
        type.name.contains('Operational') ||
        folded.contains('operacional') ||
        folded.contains('pendência') ||
        folded.contains('pendencia')) {
      if (folded.contains('status')) return 'assistant.operationalStatus';
      if (folded.contains('resumo')) return 'assistant.intelligenceSummary';
      return 'assistant.operationalIntelligence';
    }
    if (type.name.contains('Insight')) return 'assistant.operationalInsights';
    if (type.name.contains('Recommendation')) {
      return 'assistant.operationalRecommendations';
    }
    // Default consultative tool — still goes through tool framework.
    return 'assistant.commercialSummary';
  }
}
