import 'package:eventpro/features/equipment/models/equipment.dart';
import 'package:eventpro/features/equipment/models/equipment_category.dart';
import 'package:eventpro/features/equipment/models/quote_equipment.dart';
import 'package:eventpro/features/quotes/models/quote.dart';

import '../models/visual_direction.dart';
import '../models/visual_scene.dart';
import '../models/visual_scene_element.dart';
import 'visual_element_classifier.dart';

/// Transforma dados reais do OPPER PRO em uma [VisualScene] estruturada.
///
/// A cena é construída a partir de um [Quote] (evento, cliente, itens) e, quando
/// disponíveis, dos equipamentos planejados no orçamento. Nenhum dado é
/// digitado manualmente — tudo vem das entidades homologadas existentes.
class VisualSceneBuilder {
  const VisualSceneBuilder({this.classifier = const VisualElementClassifier()});

  final VisualElementClassifier classifier;

  VisualScene build({
    required Quote quote,
    VisualDirection direction = const VisualDirection(),
    List<QuoteEquipment> equipment = const [],
    Map<String, Equipment> equipmentById = const {},
    Map<String, EquipmentCategory> categoriesById = const {},
  }) {
    final event = quote.eventSnapshot;

    final elements = <VisualSceneElement>[];
    final accumulator = <String, _ElementAccumulator>{};

    void add({
      required VisualElementKind kind,
      required String label,
      required double quantity,
    }) {
      final key = '${kind.name}|$label';
      final existing = accumulator[key];
      if (existing != null) {
        accumulator[key] = existing.copyWith(
          quantity: existing.quantity + quantity,
        );
      } else {
        accumulator[key] = _ElementAccumulator(kind, label, quantity);
      }
    }

    for (final item in quote.items) {
      add(
        kind: classifier.classifyByText(item.name),
        label: item.name,
        quantity: item.quantity,
      );
    }

    for (final link in equipment) {
      final item = equipmentById[link.equipmentId];
      final category = item == null ? null : categoriesById[item.categoryId];
      final kind = category != null
          ? classifier.classifyByCategory(category.name)
          : classifier.classifyByText(item?.name);
      add(
        kind: kind,
        label: item?.name ?? 'Equipamento',
        quantity: link.quantity.toDouble(),
      );
    }

    for (final entry in accumulator.values) {
      elements.add(
        VisualSceneElement(
          kind: entry.kind,
          label: entry.label,
          quantity: entry.quantity.round(),
        ),
      );
    }

    return VisualScene(
      eventName: event.name,
      eventType: event.type,
      venueName: event.venueName,
      guestCount: event.guestCount,
      elements: List.unmodifiable(elements),
      direction: direction,
    );
  }
}

class _ElementAccumulator {
  const _ElementAccumulator(this.kind, this.label, this.quantity);

  final VisualElementKind kind;
  final String label;
  final double quantity;

  _ElementAccumulator copyWith({required double quantity}) {
    return _ElementAccumulator(kind, label, quantity);
  }
}
