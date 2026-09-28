import 'visual_direction.dart';
import 'visual_scene_element.dart';

/// Cena estruturada de um evento: o que será representado visualmente.
///
/// Composta pelos dados factuais do evento e pelos elementos de produção
/// reais (extraídos do orçamento e dos equipamentos planejados), além da
/// direção artística escolhida.
class VisualScene {
  const VisualScene({
    this.eventName,
    this.eventType,
    this.venueName,
    this.guestCount,
    this.elements = const [],
    this.direction = const VisualDirection(),
  });

  final String? eventName;
  final String? eventType;
  final String? venueName;
  final int? guestCount;
  final List<VisualSceneElement> elements;
  final VisualDirection direction;

  VisualScene copyWith({
    String? eventName,
    String? eventType,
    String? venueName,
    int? guestCount,
    List<VisualSceneElement>? elements,
    VisualDirection? direction,
  }) {
    return VisualScene(
      eventName: eventName ?? this.eventName,
      eventType: eventType ?? this.eventType,
      venueName: venueName ?? this.venueName,
      guestCount: guestCount ?? this.guestCount,
      elements: elements ?? this.elements,
      direction: direction ?? this.direction,
    );
  }
}
