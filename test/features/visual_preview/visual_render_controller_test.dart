import 'package:eventpro/features/equipment/providers/equipment_category_provider.dart';
import 'package:eventpro/features/equipment/providers/equipment_provider.dart';
import 'package:eventpro/features/equipment/providers/quote_equipment_provider.dart';
import 'package:eventpro/features/quotes/providers/quotes_provider.dart';
import 'package:eventpro/features/visual_preview/data/mock_visual_render_provider.dart';
import 'package:eventpro/features/visual_preview/domain/visual_render_error.dart';
import 'package:eventpro/features/visual_preview/domain/visual_render_provider.dart';
import 'package:eventpro/features/visual_preview/models/visual_render_request.dart';
import 'package:eventpro/features/visual_preview/providers/visual_preview_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../equipment/fakes/equipment_repository_test_overrides.dart';
import '../quotes/quotes_test_helpers.dart';

void main() {
  group('VisualRenderController', () {
    Future<ProviderContainer> createContainer({
      Duration delay = Duration.zero,
    }) async {
      final container = ProviderContainer(
        overrides: [
          ...equipmentRepositoryOverrides(),
          visualRenderProvider.overrideWithValue(
            MockVisualRenderProvider(delay: delay),
          ),
        ],
      );

      await container
          .read(quotesProvider.notifier)
          .addQuote(buildRichQuoteAddDraft(id: 'quote-visual'));
      await container.read(equipmentProvider.future);
      await container.read(equipmentCategoryProvider.future);
      await container.read(quoteEquipmentProvider('quote-visual').future);

      final subscription = container.listen(
        visualRenderControllerProvider('quote-visual'),
        (_, _) {},
        fireImmediately: true,
      );
      addTearDown(subscription.close);

      return container;
    }

    test('inicia em idle', () async {
      final container = await createContainer();
      addTearDown(container.dispose);

      final state = container.read(
        visualRenderControllerProvider('quote-visual'),
      );
      expect(state, isA<VisualRenderIdle>());
    });

    test('gera a visualização e chega ao estado ready', () async {
      final container = await createContainer();
      addTearDown(container.dispose);

      await container
          .read(visualRenderControllerProvider('quote-visual').notifier)
          .generate();

      final state = container.read(
        visualRenderControllerProvider('quote-visual'),
      );
      expect(state, isA<VisualRenderReady>());
      final ready = state as VisualRenderReady;
      expect(ready.result.imageBytes, isNotEmpty);
      expect(ready.result.isMock, isTrue);
    });

    test('passa pelos estados preparing e generating', () async {
      final container = await createContainer(
        delay: const Duration(milliseconds: 40),
      );
      addTearDown(container.dispose);

      final seen = <VisualRenderUiState>[];
      final subscription = container.listen(
        visualRenderControllerProvider('quote-visual'),
        (_, next) => seen.add(next),
        fireImmediately: true,
      );
      addTearDown(subscription.close);

      await container
          .read(visualRenderControllerProvider('quote-visual').notifier)
          .generate();

      expect(seen.any((s) => s is VisualRenderPreparing), isTrue);
      expect(seen.any((s) => s is VisualRenderGenerating), isTrue);
      expect(seen.last, isA<VisualRenderReady>());
    });

    test('reset volta ao estado idle', () async {
      final container = await createContainer();
      addTearDown(container.dispose);

      final notifier = container.read(
        visualRenderControllerProvider('quote-visual').notifier,
      );
      await notifier.generate();
      notifier.reset();

      final state = container.read(
        visualRenderControllerProvider('quote-visual'),
      );
      expect(state, isA<VisualRenderIdle>());
    });

    test('falha de forma estruturada quando o provider não responde', () async {
      final container = ProviderContainer(
        overrides: [
          ...equipmentRepositoryOverrides(),
          visualRenderProvider.overrideWithValue(_AlwaysFailsProvider()),
        ],
      );
      addTearDown(container.dispose);

      await container
          .read(quotesProvider.notifier)
          .addQuote(buildRichQuoteAddDraft(id: 'quote-visual'));
      await container.read(equipmentProvider.future);
      await container.read(equipmentCategoryProvider.future);
      await container.read(quoteEquipmentProvider('quote-visual').future);

      final subscription = container.listen(
        visualRenderControllerProvider('quote-visual'),
        (_, _) {},
        fireImmediately: true,
      );
      addTearDown(subscription.close);

      await container
          .read(visualRenderControllerProvider('quote-visual').notifier)
          .generate();

      final state = container.read(
        visualRenderControllerProvider('quote-visual'),
      );
      expect(state, isA<VisualRenderFailed>());
    });
  });
}

class _AlwaysFailsProvider implements VisualRenderProvider {
  @override
  String get id => 'test.failing';

  @override
  String get displayName => 'Failing test provider';

  @override
  Future<VisualRenderResponse> render(VisualRenderRequest request) async {
    return const VisualRenderResponse(
      error: VisualRenderError(
        code: 'render_failed',
        message: 'Não foi possível preparar sua visualização agora.',
        retryable: true,
      ),
    );
  }
}
