import 'package:eventpro/features/equipment/models/equipment.dart';
import 'package:eventpro/features/equipment/models/equipment_category.dart';
import 'package:eventpro/features/equipment/models/equipment_status.dart';
import 'package:eventpro/features/equipment/models/quote_equipment.dart';
import 'package:eventpro/features/quotes/models/quote_event_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_line_item.dart';
import 'package:eventpro/features/quotes/models/quote_status.dart';
import 'package:eventpro/features/quotes/models/quote.dart';
import 'package:eventpro/features/visual_preview/models/visual_brief.dart';
import 'package:eventpro/features/visual_preview/models/visual_direction.dart';
import 'package:eventpro/features/visual_preview/providers/visual_preview_providers.dart';
import 'package:eventpro/features/visual_preview/services/visual_brief_builder.dart';
import 'package:eventpro/features/visual_preview/services/visual_scene_builder.dart';
import 'package:eventpro/features/visual_preview/widgets/visual_concept_prompt_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../quotes/quotes_test_helpers.dart';

Quote _quote({
  String eventName = 'Casamento Ana',
  String eventType = 'Social',
  int? guestCount = 150,
  String venueName = 'Espaço Villa',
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
      venueName: venueName,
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
  const sceneBuilder = VisualSceneBuilder();
  const briefBuilder = VisualBriefBuilder();

  group('FASE A — prompt premium a partir do orçamento', () {
    test('gera prompt usando os dados reais do evento', () {
      final quote = _quote(
        items: [sampleLineItem(name: 'Caixa de som 15"', quantity: 2)],
      );

      final scene = sceneBuilder.build(quote: quote);
      final brief = briefBuilder.build(scene);

      expect(brief.prompt, contains('Casamento Ana'));
      expect(brief.prompt, contains('Social'));
      expect(brief.prompt, contains('150 convidados'));
      expect(brief.prompt, contains('Espaço Villa'));
      expect(brief.prompt, contains('premium cinematic visualization'));
    });

    test('quantidades reais são refletidas na cena e no prompt', () {
      final quote = _quote(
        items: [
          sampleLineItem(name: 'Moving head', quantity: 12),
          sampleLineItem(name: 'Palco', quantity: 1),
        ],
      );

      final scene = sceneBuilder.build(quote: quote);

      final lighting = scene.elements.firstWhere(
        (e) => e.kind.name == 'lighting',
      );
      expect(lighting.quantity, 12);

      final brief = briefBuilder.build(scene);
      expect(brief.prompt.toLowerCase(), contains('iluminação'));
      expect(brief.prompt.toLowerCase(), contains('palco'));
    });

    test('classifica equipamentos reais por categoria', () {
      final quote = _quote();
      final category = EquipmentCategory(
        id: 'cat-sound',
        name: 'Som',
        createdAt: DateTime(2026, 1, 1),
        updatedAt: DateTime(2026, 1, 1),
      );
      final equipment = Equipment(
        id: 'eq-sound',
        name: 'Line array',
        categoryId: 'cat-sound',
        totalQuantity: 8,
        status: EquipmentStatus.available,
        createdAt: DateTime(2026, 1, 1),
        updatedAt: DateTime(2026, 1, 1),
      );
      final link = QuoteEquipment(
        id: 'link-1',
        quoteId: 'quote-visual',
        equipmentId: 'eq-sound',
        quantity: 8,
        createdAt: DateTime(2026, 1, 1),
        updatedAt: DateTime(2026, 1, 1),
      );

      final scene = sceneBuilder.build(
        quote: quote,
        equipment: [link],
        equipmentById: {'eq-sound': equipment},
        categoriesById: {'cat-sound': category},
      );

      final element = scene.elements.firstWhere((e) => e.label == 'Line array');
      expect(element.kind.name, 'sound');
      expect(element.quantity, 8);
    });
  });

  group('FASE A — Etapa 1 UI (VisualConceptPromptCard)', () {
    const brief = VisualBrief(
      factual: VisualBriefFactual(eventName: 'Casamento Ana', guestCount: 50),
      elements: [],
      direction: VisualDirection(),
      prompt:
          'premium cinematic visualization inspired by the actual event equipment configuration. Casamento Ana.',
    );

    final briefProviderOverride = visualBriefProvider.overrideWith((
      ref,
      String arg,
    ) async {
      return brief;
    });

    Widget wrap(Widget child) {
      return ProviderScope(
        overrides: [briefProviderOverride],
        child: MaterialApp(
          home: Scaffold(body: SingleChildScrollView(child: child)),
        ),
      );
    }

    testWidgets('exibe o prompt gerado', (tester) async {
      await tester.pumpWidget(
        wrap(const VisualConceptPromptCard(quoteId: 'quote-visual')),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('visual_concept_prompt_text')),
        findsOneWidget,
      );
      expect(find.textContaining('Casamento Ana'), findsWidgets);
    });

    testWidgets('permite editar o prompt', (tester) async {
      await tester.pumpWidget(
        wrap(const VisualConceptPromptCard(quoteId: 'quote-visual')),
      );
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const Key('visual_concept_prompt_edit_button')),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('visual_concept_prompt_editor')),
        findsOneWidget,
      );
    });

    testWidgets('ação copiar envia o prompt para a área de transferência', (
      tester,
    ) async {
      String? copiedText;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            final args = call.arguments as Map<Object?, Object?>;
            copiedText = args['text'] as String?;
          }
          return null;
        },
      );
      addTearDown(() {
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        );
      });

      await tester.pumpWidget(
        wrap(const VisualConceptPromptCard(quoteId: 'quote-visual')),
      );
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const Key('visual_concept_prompt_copy_button')),
      );
      await tester.pumpAndSettle();

      expect(copiedText, isNotNull);
      expect(copiedText, contains('premium cinematic visualization'));
    });
  });
}
