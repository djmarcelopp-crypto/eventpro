import 'dart:typed_data';

import 'package:eventpro/features/equipment/providers/equipment_category_provider.dart';
import 'package:eventpro/features/equipment/providers/equipment_provider.dart';
import 'package:eventpro/features/equipment/providers/quote_equipment_provider.dart';
import 'package:eventpro/features/quotes/providers/quotes_provider.dart';
import 'package:eventpro/features/visual_preview/data/mock_visual_render_provider.dart';
import 'package:eventpro/features/visual_preview/domain/visual_render_error.dart';
import 'package:eventpro/features/visual_preview/domain/visual_render_provider.dart';
import 'package:eventpro/features/visual_preview/models/visual_brief.dart';
import 'package:eventpro/features/visual_preview/models/visual_direction.dart';
import 'package:eventpro/features/visual_preview/models/visual_render_request.dart';
import 'package:eventpro/features/visual_preview/models/visual_render_result.dart';
import 'package:eventpro/features/visual_preview/providers/visual_preview_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../equipment/fakes/equipment_repository_test_overrides.dart';
import '../quotes/quotes_test_helpers.dart';

const _defaultPrompt = 'premium cinematic visualization. Casamento Ana.';

VisualBrief _brief({String prompt = _defaultPrompt}) {
  return VisualBrief(
    factual: const VisualBriefFactual(
      eventName: 'Casamento Ana',
      eventType: 'Social',
      guestCount: 150,
    ),
    elements: const [],
    direction: const VisualDirection(),
    prompt: prompt,
  );
}

void main() {
  group('FASE B2 — VisualRenderRequest (fonte de geração)', () {
    test('effectivePrompt usa o prompt do brief quando não há override', () {
      final request = VisualRenderRequest(brief: _brief());

      expect(request.effectivePrompt, _defaultPrompt);
    });

    test('promptOverride transporta o prompt editado pela Etapa 1', () {
      final request = VisualRenderRequest(
        brief: _brief(),
        promptOverride: 'Prompt editado pelo usuário.',
      );

      expect(request.effectivePrompt, 'Prompt editado pelo usuário.');
    });

    test(
      'promptOverride vazio/em branco cai de volta para o prompt do brief',
      () {
        final request = VisualRenderRequest(
          brief: _brief(),
          promptOverride: '   ',
        );

        expect(request.effectivePrompt, _defaultPrompt);
      },
    );
  });

  group('FASE B2 — MockVisualRenderProvider', () {
    test(
      'retorna resultado válido para um request com prompt override',
      () async {
        const provider = MockVisualRenderProvider(delay: Duration.zero);

        final response = await provider.render(
          VisualRenderRequest(
            brief: _brief(),
            promptOverride: 'Prompt editado pelo usuário.',
          ),
        );

        expect(response.isSuccess, isTrue);
        final result = response.result;
        expect(result, isNotNull);
        expect(result!.mimeType, 'image/png');
        expect(result.isMock, isTrue);
        expect(result.imageBytes, isNotEmpty);
      },
    );

    test(
      'gera imagem DIFERENTE quando o prompt muda (prova do transporte)',
      () async {
        const provider = MockVisualRenderProvider(delay: Duration.zero);

        final original = await provider.render(
          VisualRenderRequest(brief: _brief()),
        );
        final edited = await provider.render(
          VisualRenderRequest(
            brief: _brief(),
            promptOverride: 'Prompt editado pelo usuário.',
          ),
        );

        expect(
          edited.result!.imageBytes,
          isNot(equals(original.result!.imageBytes)),
        );
      },
    );

    test('é determinístico: mesmo prompt produz a mesma imagem', () async {
      const provider = MockVisualRenderProvider(delay: Duration.zero);

      final a = await provider.render(VisualRenderRequest(brief: _brief()));
      final b = await provider.render(VisualRenderRequest(brief: _brief()));

      expect(a.result!.imageBytes, equals(b.result!.imageBytes));
    });

    test('falha interna não lança exceção (resposta estruturada)', () async {
      const provider = MockVisualRenderProvider(delay: Duration.zero);

      final response = await provider.render(
        VisualRenderRequest(
          brief: _brief(),
          width: -1,
          height: -1,
          promptOverride: 'x',
        ),
      );

      expect(response.result ?? response.error, isNotNull);
    });
  });

  group('FASE B2 — VisualRenderController', () {
    Future<ProviderContainer> createContainer({
      VisualRenderProvider? provider,
    }) async {
      final container = ProviderContainer(
        overrides: [
          ...equipmentRepositoryOverrides(),
          visualRenderProvider.overrideWithValue(
            provider ?? const MockVisualRenderProvider(delay: Duration.zero),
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

    test(
      'provider recebe o request com o prompt editado via generate',
      () async {
        final spy = _SpyProvider();
        final container = await createContainer(provider: spy);
        addTearDown(container.dispose);

        await container
            .read(visualRenderControllerProvider('quote-visual').notifier)
            .generate(prompt: 'Prompt editado pelo usuário.');

        final request = spy.lastRequest;
        expect(request, isNotNull);
        expect(request!.effectivePrompt, 'Prompt editado pelo usuário.');
      },
    );

    test('pemanece em generating enquanto o provider processa', () async {
      final container = await createContainer();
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

      expect(seen.first, isA<VisualRenderIdle>());
      expect(seen.any((s) => s is VisualRenderPreparing), isTrue);
      expect(seen.any((s) => s is VisualRenderGenerating), isTrue);
      expect(seen.last, isA<VisualRenderReady>());
    });

    test('erro controlado produz estado Failed sem lançar exceção', () async {
      final container = await createContainer(provider: _AlwaysFailsProvider());
      addTearDown(container.dispose);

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

class _AlwaysFailsProvider implements VisualRenderProvider {
  @override
  String get id => 'test.failing';

  @override
  String get displayName => 'Failing provider';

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
