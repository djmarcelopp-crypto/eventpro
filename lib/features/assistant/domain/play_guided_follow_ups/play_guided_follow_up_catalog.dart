import 'play_guided_follow_up_kind.dart';

/// FEATURE-017 — closed PT catalog (no interpolation).
abstract final class PlayGuidedFollowUpCatalog {
  static const Map<PlayGuidedFollowUpKind, String> texts = {
    PlayGuidedFollowUpKind.provideEventContext:
        'Quais são o evento, a data e o cliente que devo considerar nesta consulta?',
    PlayGuidedFollowUpKind.specifyTimelineScope:
        'Qual período, agenda ou marcos você quer que eu analise?',
    PlayGuidedFollowUpKind.chooseModulesToCompare:
        'Quais áreas ou módulos você quer comparar nesta consulta?',
    PlayGuidedFollowUpKind.clarifyEvidenceSource:
        'Qual informação ou fonte está faltando para eu continuar com evidências?',
    PlayGuidedFollowUpKind.requestSupportingInformation:
        'Quais informações adicionais posso usar para sustentar melhor esta análise?',
    PlayGuidedFollowUpKind.narrowDecisionScope:
        'Qual decisão ou parte do resumo você quer priorizar agora?',
  };

  static String textOf(PlayGuidedFollowUpKind kind) => texts[kind]!;
}
