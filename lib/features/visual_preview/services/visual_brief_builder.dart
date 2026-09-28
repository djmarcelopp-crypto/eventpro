import '../models/visual_brief.dart';
import '../models/visual_scene.dart';
import '../models/visual_scene_element.dart';
import 'visual_element_classifier.dart';

/// Monta o [VisualBrief] estruturado a partir de uma [VisualScene].
///
/// O contexto é dividido em blocos bem definidos (factual, elementos, direção
/// artística e prompt final) — nunca uma única string gigante. Toda a saída é
/// em PT-BR e pronta para consumo por um motor de renderização.
class VisualBriefBuilder {
  const VisualBriefBuilder({this.classifier = const VisualElementClassifier()});

  final VisualElementClassifier classifier;

  VisualBrief build(VisualScene scene) {
    final factual = _factual(scene);
    final directionSummary = _directionSummary(scene);
    final elementsSummary = _elementsSummary(scene.elements);
    final prompt = _prompt(
      factual: factual,
      directionSummary: directionSummary,
      elementsSummary: elementsSummary,
      elements: scene.elements,
    );

    return VisualBrief(
      factual: factual,
      elements: scene.elements,
      direction: scene.direction,
      prompt: prompt,
    );
  }

  VisualBriefFactual _factual(VisualScene scene) {
    return VisualBriefFactual(
      eventName: _trimmed(scene.eventName),
      eventType: _trimmed(scene.eventType),
      venueName: _trimmed(scene.venueName),
      guestCount: scene.guestCount,
    );
  }

  String _prompt({
    required VisualBriefFactual factual,
    required String directionSummary,
    required String elementsSummary,
    required List<VisualSceneElement> elements,
  }) {
    final factualLine = _factualSentence(factual);
    final buffer = StringBuffer()
      ..writeln(
        'premium cinematic visualization inspired by the actual event '
        'equipment configuration. $factualLine.',
      )
      ..writeln('Direção visual: $directionSummary.');

    if (elements.isNotEmpty) {
      buffer.writeln(
        'Elementos de produção presentes na cena: $elementsSummary.',
      );
    } else {
      buffer.writeln(
        'Cena sem elementos de produção específicos: representar o ambiente '
        'de forma elegante e limpa.',
      );
    }

    buffer
      ..writeln(
        'Estilo: fotografia arquitetural de produção de eventos, composição '
        'equilibrada, profundidade, iluminação profissional com volumetric '
        'lighting, materiais realistas e ambiente elegante.',
      )
      ..writeln(
        'Fidelidade: representar apenas os elementos listados, respeitando a '
        'quantidade visual quando relevante; não inventar equipamentos; não '
        'afirmar um espelho físico exato da configuração.',
      )
      ..writeln(
        'Evitar: aparência cartoon ou de videogame, visual genérico de IA, '
        'equipamentos aleatórios, excesso de objetos, palco impossível e '
        'estruturas incoerentes.',
      )
      ..write('Sem texto, sem logotipos, sem marca d\'água. Formato paisagem.');

    return buffer.toString().trim();
  }

  String _factualSentence(VisualBriefFactual factual) {
    final parts = <String>[];

    final eventName = _trimmed(factual.eventName);
    if (eventName != null) parts.add(eventName);

    final type = _trimmed(factual.eventType);
    if (type != null) parts.add(type);

    final guestCount = factual.guestCount;
    if (guestCount != null && guestCount > 0) {
      parts.add(
        'para $guestCount ${guestCount == 1 ? 'convidado' : 'convidados'}',
      );
    }

    final venue = _trimmed(factual.venueName);
    if (venue != null) parts.add('em $venue');

    if (parts.isEmpty) return 'evento corporativo';
    final base = parts.join(', ');
    return _capitalize(base);
  }

  String _directionSummary(VisualScene scene) {
    final direction = scene.direction;
    return [
      direction.style.label.toLowerCase(),
      direction.atmosphere.label.toLowerCase(),
      'ambiente ${direction.environment.label.toLowerCase()}',
      'período ${direction.moment.label.toLowerCase()}',
    ].join(', ');
  }

  String _elementsSummary(List<VisualSceneElement> elements) {
    final kinds = <VisualElementKind>{};
    for (final element in elements) {
      kinds.add(element.kind);
    }
    final labels = [for (final kind in kinds) kind.label.toLowerCase()];
    if (labels.isEmpty) return 'sem itens destacados';
    if (labels.length == 1) return labels.single;
    return '${labels.take(labels.length - 1).join(', ')} e ${labels.last}';
  }

  String? _trimmed(String? value) {
    final trimmed = value?.trim();
    return (trimmed == null || trimmed.isEmpty) ? null : trimmed;
  }

  String _capitalize(String value) {
    if (value.isEmpty) return value;
    return value[0].toUpperCase() + value.substring(1);
  }
}
