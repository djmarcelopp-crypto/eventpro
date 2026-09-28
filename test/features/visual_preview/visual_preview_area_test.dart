import 'dart:typed_data';

import 'package:eventpro/features/visual_preview/data/mock_visual_render_provider.dart';
import 'package:eventpro/features/visual_preview/models/visual_brief.dart';
import 'package:eventpro/features/visual_preview/models/visual_direction.dart';
import 'package:eventpro/features/visual_preview/models/visual_render_request.dart';
import 'package:eventpro/features/visual_preview/models/visual_render_result.dart';
import 'package:eventpro/features/visual_preview/providers/visual_preview_providers.dart';
import 'package:eventpro/features/visual_preview/widgets/visual_preview_area.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget wrap(Widget child) {
    return MaterialApp(
      home: Scaffold(body: SingleChildScrollView(child: child)),
    );
  }

  group('VisualPreviewArea', () {
    testWidgets('estado vazio orienta o usuário', (tester) async {
      await tester.pumpWidget(
        wrap(
          const VisualPreviewArea(
            state: VisualRenderIdle(),
            onGenerate: _noop,
            onRetry: _noop,
          ),
        ),
      );

      expect(find.byKey(const Key('visual_preview_idle')), findsOneWidget);
      expect(find.textContaining('pronta para ser criada'), findsOneWidget);
    });

    testWidgets('estado preparando exibe mensagem amigável', (tester) async {
      await tester.pumpWidget(
        wrap(
          const VisualPreviewArea(
            state: VisualRenderPreparing(),
            onGenerate: _noop,
            onRetry: _noop,
          ),
        ),
      );

      expect(find.byKey(const Key('visual_preview_preparing')), findsOneWidget);
      expect(find.text('Preparando sua visualização...'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('estado gerando exibe mensagem amigável', (tester) async {
      await tester.pumpWidget(
        wrap(
          const VisualPreviewArea(
            state: VisualRenderGenerating(),
            onGenerate: _noop,
            onRetry: _noop,
          ),
        ),
      );

      expect(
        find.byKey(const Key('visual_preview_generating')),
        findsOneWidget,
      );
      expect(
        find.text('Criando a visualização premium do seu evento...'),
        findsOneWidget,
      );
    });

    testWidgets('estado sucesso exibe a imagem', (tester) async {
      final Uint8List bytes = (await tester.runAsync(() async {
        final response = await const MockVisualRenderProvider(
          delay: Duration.zero,
        ).render(VisualRenderRequest(brief: _minimalBrief()));
        return response.result!.imageBytes;
      }))!;

      await tester.pumpWidget(
        wrap(
          VisualPreviewArea(
            state: VisualRenderReady(
              VisualRenderResult(
                imageBytes: bytes,
                mimeType: 'image/png',
                isMock: true,
              ),
            ),
            onGenerate: _noop,
            onRetry: _noop,
          ),
        ),
      );
      await tester.pump();

      expect(find.byKey(const Key('visual_preview_ready')), findsOneWidget);
      expect(find.byType(Image), findsOneWidget);
      expect(find.text('VISUALIZAÇÃO PREMIUM'), findsOneWidget);
      expect(find.text('Ampliar'), findsOneWidget);
      expect(find.text('Preview conceitual gerado'), findsOneWidget);
    });

    testWidgets('estado sucesso oferece salvar quando onSave existe', (
      tester,
    ) async {
      final Uint8List bytes = (await tester.runAsync(() async {
        final response = await const MockVisualRenderProvider(
          delay: Duration.zero,
        ).render(VisualRenderRequest(brief: _minimalBrief()));
        return response.result!.imageBytes;
      }))!;

      var saved = false;
      await tester.pumpWidget(
        wrap(
          VisualPreviewArea(
            state: VisualRenderReady(
              VisualRenderResult(
                imageBytes: bytes,
                mimeType: 'image/png',
                isMock: true,
              ),
            ),
            onGenerate: _noop,
            onRetry: _noop,
            onSave: (result) async {
              saved = true;
            },
          ),
        ),
      );
      await tester.pump();

      expect(
        find.byKey(const Key('visual_preview_save_button')),
        findsOneWidget,
      );
      await tester.ensureVisible(
        find.byKey(const Key('visual_preview_save_button')),
      );
      await tester.tap(find.byKey(const Key('visual_preview_save_button')));
      await tester.pump();
      expect(saved, isTrue);
    });

    testWidgets('estado erro exibe retry e não usa termos técnicos', (
      tester,
    ) async {
      var retried = false;
      await tester.pumpWidget(
        wrap(
          VisualPreviewArea(
            state: const VisualRenderFailed(),
            onGenerate: _noop,
            onRetry: () => retried = true,
          ),
        ),
      );

      expect(find.byKey(const Key('visual_preview_error')), findsOneWidget);
      expect(
        find.text('Não foi possível criar sua visualização agora.'),
        findsOneWidget,
      );
      expect(find.text('Tentar novamente'), findsOneWidget);

      // Nenhum termo técnico visível ao usuário.
      expect(find.textContaining('Exception'), findsNothing);
      expect(find.textContaining('Provider'), findsNothing);
      expect(find.textContaining('Stacktrace'), findsNothing);

      await tester.tap(find.byKey(const Key('visual_preview_retry_button')));
      expect(retried, isTrue);
    });

    testWidgets('estado erro não retentável orienta a verificar dados', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrap(
          const VisualPreviewArea(
            state: VisualRenderFailed(retryable: false),
            onGenerate: _noop,
            onRetry: _noop,
          ),
        ),
      );

      expect(
        find.text('Verifique os dados do evento e tente novamente.'),
        findsOneWidget,
      );
    });
  });
}

void _noop() {}

VisualBrief _minimalBrief() {
  return VisualBrief(
    factual: const VisualBriefFactual(
      eventName: 'Evento teste',
      guestCount: 50,
    ),
    elements: const [],
    direction: const VisualDirection(),
    prompt: 'Render conceitual premium de evento.',
  );
}
