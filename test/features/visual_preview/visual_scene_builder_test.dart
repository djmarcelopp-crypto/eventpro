import 'package:eventpro/features/equipment/models/equipment.dart';
import 'package:eventpro/features/equipment/models/equipment_category.dart';
import 'package:eventpro/features/equipment/models/equipment_status.dart';
import 'package:eventpro/features/equipment/models/quote_equipment.dart';
import 'package:eventpro/features/quotes/models/quote.dart';
import 'package:eventpro/features/quotes/models/quote_event_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_line_item.dart';
import 'package:eventpro/features/quotes/models/quote_status.dart';
import 'package:eventpro/features/visual_preview/models/visual_direction.dart';
import 'package:eventpro/features/visual_preview/models/visual_scene_element.dart';
import 'package:eventpro/features/visual_preview/models/visual_style.dart';
import 'package:eventpro/features/visual_preview/services/visual_scene_builder.dart';
import 'package:flutter_test/flutter_test.dart';

import '../quotes/quotes_test_helpers.dart';

Quote _quote({
  String eventName = 'Casamento Ana',
  String eventType = 'Social',
  int? guestCount = 150,
  List<QuoteLineItem> items = const [],
}) {
  return Quote(
    id: 'quote-visual',
    number: 'ORC-001',
    status: QuoteStatus.draft,
    clientSnapshot: sampleQuoteDraft().clientSnapshot,
    eventSnapshot: QuoteEventSnapshot(
      name: eventName,
      type: eventType,
      guestCount: guestCount,
      venueName: 'Espaço Villa',
    ),
    items: items,
    subtotalCents: 0,
    discountCents: 0,
    freightCents: 0,
    totalCents: 0,
    statusHistory: const [],
    createdAt: DateTime(2026, 1, 1),
    updatedAt: DateTime(2026, 1, 1),
  );
}

void main() {
  const builder = VisualSceneBuilder();

  group('VisualSceneBuilder', () {
    test('monta cena a partir dos dados reais do orçamento', () {
      final quote = _quote(
        items: [
          sampleLineItem(name: 'Caixa de som 15"', quantity: 2),
          sampleLineItem(name: 'Painel de LED 3x2', quantity: 1),
          sampleLineItem(name: 'Cadeira austríaca', quantity: 80),
        ],
      );

      final scene = builder.build(quote: quote);

      expect(scene.eventName, 'Casamento Ana');
      expect(scene.eventType, 'Social');
      expect(scene.guestCount, 150);
      expect(scene.venueName, 'Espaço Villa');
      expect(scene.direction.style, VisualStyle.premium);
      expect(scene.elements, hasLength(3));

      final kinds = {for (final e in scene.elements) e.kind};
      expect(kinds, contains(VisualElementKind.sound));
      expect(kinds, contains(VisualElementKind.ledPanel));
      expect(kinds, contains(VisualElementKind.furniture));
    });

    test('agrega quantidades de itens idênticos', () {
      final quote = _quote(
        items: [
          sampleLineItem(name: 'Cadeira austríaca', quantity: 80),
          sampleLineItem(name: 'Cadeira austríaca', quantity: 20),
        ],
      );

      final scene = builder.build(quote: quote);

      expect(scene.elements, hasLength(1));
      expect(scene.elements.single.kind, VisualElementKind.furniture);
      expect(scene.elements.single.quantity, 100);
    });

    test('inclui equipamentos planejados com categoria', () {
      final quote = _quote();
      final category = EquipmentCategory(
        id: 'cat-light',
        name: 'Iluminação',
        createdAt: DateTime(2026, 1, 1),
        updatedAt: DateTime(2026, 1, 1),
      );
      final equipment = Equipment(
        id: 'eq-light',
        name: 'Moving head',
        categoryId: 'cat-light',
        totalQuantity: 4,
        status: EquipmentStatus.available,
        createdAt: DateTime(2026, 1, 1),
        updatedAt: DateTime(2026, 1, 1),
      );
      final link = QuoteEquipment(
        id: 'link-1',
        quoteId: 'quote-visual',
        equipmentId: 'eq-light',
        quantity: 4,
        createdAt: DateTime(2026, 1, 1),
        updatedAt: DateTime(2026, 1, 1),
      );

      final scene = builder.build(
        quote: quote,
        equipment: [link],
        equipmentById: {'eq-light': equipment},
        categoriesById: {'cat-light': category},
      );

      expect(scene.elements, hasLength(1));
      final element = scene.elements.single;
      expect(element.kind, VisualElementKind.lighting);
      expect(element.quantity, 4);
      expect(element.label, 'Moving head');
    });

    test('aplica a direção artística escolhida', () {
      final quote = _quote();
      final direction = const VisualDirection(
        style: VisualStyle.wedding,
        environment: VisualEnvironment.indoor,
      );

      final scene = builder.build(quote: quote, direction: direction);

      expect(scene.direction.style, VisualStyle.wedding);
      expect(scene.direction.environment, VisualEnvironment.indoor);
    });

    test('cena sem itens mantém elementos vazios', () {
      final quote = _quote(items: const []);
      final scene = builder.build(quote: quote);

      expect(scene.eventName, 'Casamento Ana');
      expect(scene.elements, isEmpty);
    });
  });
}
