import 'visual_direction.dart';
import 'visual_scene_element.dart';

/// Contexto factual do evento: dados reais e objetivos usados pelo builder
/// de prompt. Sempre em PT-BR e pronto para consumo textual.
class VisualBriefFactual {
  const VisualBriefFactual({
    this.eventName,
    this.eventType,
    this.venueName,
    this.addressSummary,
    this.guestCount,
    this.clientName,
    this.dateLabel,
    this.timeLabel,
  });

  final String? eventName;
  final String? eventType;
  final String? venueName;
  final String? addressSummary;
  final int? guestCount;
  final String? clientName;
  final String? dateLabel;
  final String? timeLabel;
}

/// Documento visual preparado para geração de imagem.
///
/// Estrutura o contexto em quatro blocos (conforme a arquitetura do módulo):
/// 1. [factual] — contexto factual do evento;
/// 2. [elements] — elementos do evento (produção real);
/// 3. [direction] — direção artística escolhida;
/// 4. [prompt] — prompt final pronto para um motor de renderização.
class VisualBrief {
  const VisualBrief({
    required this.factual,
    required this.elements,
    required this.direction,
    required this.prompt,
  });

  final VisualBriefFactual factual;
  final List<VisualSceneElement> elements;
  final VisualDirection direction;
  final String prompt;
}
