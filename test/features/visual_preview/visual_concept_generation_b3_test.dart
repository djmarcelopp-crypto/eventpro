import 'dart:typed_data';

import 'package:eventpro/features/equipment/providers/equipment_category_provider.dart';
import 'package:eventpro/features/equipment/providers/equipment_provider.dart';
import 'package:eventpro/features/equipment/providers/quote_equipment_provider.dart';
import 'package:eventpro/features/quotes/providers/quotes_provider.dart';
import 'package:eventpro/features/visual_preview/data/mock_visual_render_provider.dart';
import 'package:eventpro/features/visual_preview/domain/visual_render_error.dart';
import 'package:eventpro/features/visual_preview/domain/visual_render_provider.dart';
import 'package:eventpro/features/visual_preview/models/visual_render_request.dart';
import 'package:eventpro/features/visual_preview/models/visual_render_result.dart';
import 'package:eventpro/features/visual_preview/providers/visual_preview_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../equipment/fakes/equipment_repository_test_overrides.dart';
import '../quotes/quotes_test_helpers.dart';

void main() {
  Future<ProviderContainer> createContainer({
    VisualRenderProvider? renderProvider,
  }) async {
    final container = ProviderContainer(
      overrides: [
        ...equipmentRepositoryOverrides(),
        visualRenderProvider.overrideWithValue(
          renderProvider ??
              const MockVisualRenderProvider(delay: Duration.zero),
        ),
      ],
    );

    await container
        .read(quotesProvider.notifier)
        .addQuote(buildRichQuoteAddDraft(id: 'quote-visual'));
    await container.read(equipmentProvider.future);
    await container.read(equipmentCategoryProvider.future);
    await container.read(quoteEquipmentProvider('quote-visual').future);

    return container;
  }

  // Resolve o visualBrief para capturar o prompt gerado pela fundação.
  Future<String> generatedPrompt(ProviderContainer container) async {
    final brief = await container.read(
      visualBriefProvider('quote-visual').future,
    );
    return brief.prompt;
  }

  group('FASE B3 — Etapa 1 é a fonte do prompt de geração', () {
    test(
      'currentPrompt herda o prompt original quando não há edição',
      () async {
        final container = await createContainer();
        addTearDown(container.dispose);

        final generated = await generatedPrompt(container);
        await container.read(visualBriefProvider('quote-visual').future);
        // Aguarda o provider da Etapa 1 sincronizar com o brief.
        await Future<void>.delayed(const Duration(milliseconds: 20));

        final current = container
            .read(visualConceptPromptProvider('quote-visual'))
            .currentPrompt;
        expect(current, generated);
      },
    );

    test('edição via setCurrentPrompt muda o currentPrompt', () async {
      final container = await createContainer();
      addTearDown(container.dispose);
      await container.read(visualBriefProvider('quote-visual').future);
      await Future<void>.delayed(const Duration(milliseconds: 20));

      container
          .read(visualConceptPromptProvider('quote-visual').notifier)
          .setCurrentPrompt('Prompt editado pelo usuário.');

      expect(
        container
            .read(visualConceptPromptProvider('quote-visual'))
            .currentPrompt,
        'Prompt editado pelo usuário.',
      );
    });

    test('Regenerar restaura o prompt gerado automaticamente', () async {
      final container = await createContainer();
      addTearDown(container.dispose);
      await container.read(visualBriefProvider('quote-visual').future);
      await Future<void>.delayed(const Duration(milliseconds: 20));

      final controller = container.read(
        visualConceptPromptProvider('quote-visual').notifier,
      );
      controller.setCurrentPrompt('Prompt editado qualquer.');
      controller.resetToGenerated();

      final generated = await generatedPrompt(container);
      expect(
        container
            .read(visualConceptPromptProvider('quote-visual'))
            .currentPrompt,
        generated,
      );
    });

    test('botão gera com o prompt ORIGINAL (sem edição)', () async {
      final container = await createContainer();
      addTearDown(container.dispose);
      await container.read(visualBriefProvider('quote-visual').future);
      await Future<void>.delayed(const Duration(milliseconds: 20));

      // Mantém o notifier vivo (autoDispose) durante a geração, como o padrão
      // dos demais testes do controller.
      final subscription = container.listen(
        visualRenderControllerProvider('quote-visual'),
        (_, _) {},
      );
      addTearDown(subscription.close);

      final generated = await generatedPrompt(container);
      final current = container
          .read(visualConceptPromptProvider('quote-visual'))
          .currentPrompt;
      // Sem edição, o prompt atual deve ser exatamente o gerado pela fundação.
      expect(current, generated);

      await container
          .read(visualRenderControllerProvider('quote-visual').notifier)
          .generate(prompt: current);

      final state = container.read(
        visualRenderControllerProvider('quote-visual'),
      );
      expect(state, isA<VisualRenderReady>());
    });

    test(
      'prompt editado chega ao VisualRenderController.generate e ao provider',
      () async {
        final spy = _SpyProvider();
        final container = await createContainer(renderProvider: spy);
        addTearDown(container.dispose);
        await container.read(visualBriefProvider('quote-visual').future);
        await Future<void>.delayed(const Duration(milliseconds: 20));

        final edited = 'Prompt editado que deve chegar ao provider.';
        container
            .read(visualConceptPromptProvider('quote-visual').notifier)
            .setCurrentPrompt(edited);
        final current = container
            .read(visualConceptPromptProvider('quote-visual'))
            .currentPrompt;

        await container
            .read(visualRenderControllerProvider('quote-visual').notifier)
            .generate(prompt: current);

        expect(spy.lastRequest, isNotNull);
        expect(spy.lastRequest!.effectivePrompt, edited);
      },
    );

    test(
      'Cancelar não envia prompt inválido (usa o atual/hidratado)',
      () async {
        final container = await createContainer();
        addTearDown(container.dispose);
        await container.read(visualBriefProvider('quote-visual').future);
        await Future<void>.delayed(const Duration(milliseconds: 20));

        final controller = container.read(
          visualConceptPromptProvider('quote-visual').notifier,
        );
        // Cancelar restaura para o prompt gerado (idem "Regenerar").
        controller.resetToGenerated();

        final current = container
            .read(visualConceptPromptProvider('quote-visual'))
            .currentPrompt;
        expect(current.trim().isNotEmpty, isTrue);
      },
    );

    test('Retry reutiliza o mesmo prompt após falha', () async {
      final container = await createContainer(renderProvider: _FlakyProvider());
      addTearDown(container.dispose);
      await container.read(visualBriefProvider('quote-visual').future);
      await Future<void>.delayed(const Duration(milliseconds: 20));

      final edited = 'Prompt mantido para o retry.';
      final notifier = container.read(
        visualConceptPromptProvider('quote-visual').notifier,
      );
      notifier.setCurrentPrompt(edited);

      final renderNotifier = container.read(
        visualRenderControllerProvider('quote-visual').notifier,
      );
      final current = container
          .read(visualConceptPromptProvider('quote-visual'))
          .currentPrompt;

      // 1ª tentativa → erro.
      await renderNotifier.generate(prompt: current);
      expect(
        container.read(visualRenderControllerProvider('quote-visual')),
        isA<VisualRenderFailed>(),
      );

      // 2ª tentativa (retry) com o MESMO prompt → sucesso.
      // Após falha o provider fica pronto para o retry? Reset explícito não é
      // necessário: generate() re-executa. Mas o _FlakyProvider só falha uma vez.
      await renderNotifier.generate(prompt: current);
      expect(
        container.read(visualRenderControllerProvider('quote-visual')),
        isA<VisualRenderReady>(),
      );
      // O prompt não foi perdido entre as tentativas.
      expect(
        container
            .read(visualConceptPromptProvider('quote-visual'))
            .currentPrompt,
        edited,
      );
    });

    test(
      'nenhum prompt é perdido durante o loading (estado generating)',
      () async {
        final container = await createContainer(
          renderProvider: _SlowProvider(),
        );
        addTearDown(container.dispose);
        await container.read(visualBriefProvider('quote-visual').future);
        await Future<void>.delayed(const Duration(milliseconds: 20));

        final edited = 'Prompt que não pode sumir durante o loading.';
        final notifier = container.read(
          visualConceptPromptProvider('quote-visual').notifier,
        );
        notifier.setCurrentPrompt(edited);

        final subscription = container.listen(
          visualRenderControllerProvider('quote-visual'),
          (_, _) {},
        );
        addTearDown(subscription.close);

        final future = container
            .read(visualRenderControllerProvider('quote-visual').notifier)
            .generate(prompt: edited);

        // Durante o processamento o provider da Etapa 1 mantém o prompt.
        expect(
          container
              .read(visualConceptPromptProvider('quote-visual'))
              .currentPrompt,
          edited,
        );

        await future;
        expect(
          container.read(visualRenderControllerProvider('quote-visual')),
          isA<VisualRenderReady>(),
        );
      },
    );
  });
}

class _SpyProvider implements VisualRenderProvider {
  VisualRenderRequest? lastRequest;

  @override
  String get id => 'test.spy';

  @override
  String get displayName => 'Spy provider';

  @override
  Future<VisualRenderResponse> render(VisualRenderRequest request) async {
    lastRequest = request;
    return VisualRenderResponse(
      result: VisualRenderResult(
        imageBytes: Uint8List(0),
        mimeType: 'image/png',
        isMock: true,
      ),
    );
  }
}

class _FlakyProvider implements VisualRenderProvider {
  var _calls = 0;

  @override
  String get id => 'test.flaky';

  @override
  String get displayName => 'Flaky provider';

  @override
  Future<VisualRenderResponse> render(VisualRenderRequest request) async {
    _calls++;
    if (_calls == 1) {
      return const VisualRenderResponse(
        error: VisualRenderError(
          code: 'render_failed',
          message: 'Falha temporária para teste de retry.',
          retryable: true,
        ),
      );
    }
    return VisualRenderResponse(
      result: VisualRenderResult(
        imageBytes: Uint8List(1),
        mimeType: 'image/png',
        isMock: true,
      ),
    );
  }
}

class _SlowProvider implements VisualRenderProvider {
  @override
  String get id => 'test.slow';

  @override
  String get displayName => 'Slow provider';

  @override
  Future<VisualRenderResponse> render(VisualRenderRequest request) async {
    await Future<void>.delayed(const Duration(milliseconds: 50));
    return VisualRenderResponse(
      result: VisualRenderResult(
        imageBytes: Uint8List(2),
        mimeType: 'image/png',
        isMock: true,
      ),
    );
  }
}
