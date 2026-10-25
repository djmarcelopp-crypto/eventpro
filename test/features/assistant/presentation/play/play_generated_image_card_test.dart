import 'dart:convert';
import 'dart:typed_data';

import 'package:eventpro/features/assistant/domain/play_generated_image/play_generated_image.dart';
import 'package:eventpro/features/assistant/domain/play_generated_image/play_generated_image_saver.dart';
import 'package:eventpro/features/assistant/presentation/play/play_generated_image_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Rótulos exatamente como o usuário os lê.
const String _saveLabel = 'Salvar imagem';
const String _cancelledLabel = 'Salvamento cancelado.';
const String _failedLabel = 'Não foi possível salvar a imagem. Tente novamente.';

/// A bolha da imagem dentro do chat.
///
/// Três decisões de produto estão travadas aqui: a imagem é exibida de verdade
/// (`Image.memory` sobre os bytes do provedor), o preview conceitual se declara
/// como preview, e salvar é uma ação explícita e separada da geração.
void main() {
  /// PNG 1x1 válido — o suficiente para o `Image.memory` montar de verdade.
  final pngBytes = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8DwHwAFAAH/'
    'q842iQAAAABJRU5ErkJggg==',
  );

  PlayGeneratedImage image({
    bool isMock = false,
    String model = 'gpt-image-1',
    String size = '1024x1024',
  }) {
    return PlayGeneratedImage(
      id: 'img-1',
      bytes: Uint8List.fromList(pngBytes),
      mimeType: 'image/png',
      prompt: 'Palco premium dourado',
      providerId: isMock ? 'local.mock' : 'openai.gpt-image',
      createdAt: DateTime.utc(2026, 10, 14),
      model: isMock ? '' : model,
      size: isMock ? '' : size,
      quality: 'medium',
      isMock: isMock,
    );
  }

  Future<void> pumpCard(
    WidgetTester tester, {
    required PlayGeneratedImage value,
    PlayGeneratedImageSaver? saver,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: PlayGeneratedImageCard(image: value, saver: saver),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 50));
  }

  testWidgets('exibe a imagem gerada com a origem declarada', (tester) async {
    await pumpCard(tester, value: image());

    expect(find.byType(Image), findsOneWidget);
    expect(find.textContaining('Imagem gerada por IA'), findsOneWidget);
    expect(find.textContaining('gpt-image-1'), findsOneWidget);
    expect(find.textContaining('1024x1024'), findsOneWidget);
    // Sem preview conceitual não pode existir aviso de preview.
    expect(find.textContaining('Preview conceitual'), findsNothing);
  });

  testWidgets('preview conceitual se declara como preview', (tester) async {
    await pumpCard(tester, value: image(isMock: true));

    expect(
      find.text(
        'Preview conceitual local — não é o resultado do provedor de imagem.',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('Imagem gerada por IA'), findsNothing);
  });

  testWidgets('sem saver o botão não é oferecido ativo', (tester) async {
    await pumpCard(tester, value: image());

    final button = tester.widget<FilledButton>(find.byType(FilledButton));
    expect(button.onPressed, isNull);
  });

  testWidgets('salvar grava e informa o caminho', (tester) async {
    final saver = _FakeSaver(
      outcome: const PlayGeneratedImageSaveOutcome.saved('/tmp/imagem.png'),
    );

    await pumpCard(tester, value: image(), saver: saver);
    await tester.tap(find.text(_saveLabel));
    await tester.pumpAndSettle();

    expect(saver.savedCount, 1);
    expect(saver.lastImage!.id, 'img-1');
    expect(find.text('Imagem salva em /tmp/imagem.png'), findsOneWidget);
  });

  testWidgets('cancelar o diálogo não vira erro na tela', (tester) async {
    final saver = _FakeSaver(
      outcome: const PlayGeneratedImageSaveOutcome.cancelled(),
    );

    await pumpCard(tester, value: image(), saver: saver);
    await tester.tap(find.text(_saveLabel));
    await tester.pumpAndSettle();

    expect(find.text(_cancelledLabel), findsOneWidget);
    expect(find.textContaining('Não foi possível salvar'), findsNothing);
  });

  testWidgets('falha de gravação é comunicada sem perder a imagem',
      (tester) async {
    final saver = _FakeSaver(
      outcome: const PlayGeneratedImageSaveOutcome.failed(),
    );

    await pumpCard(tester, value: image(), saver: saver);
    await tester.tap(find.text(_saveLabel));
    await tester.pumpAndSettle();

    expect(find.text(_failedLabel), findsOneWidget);
    expect(find.byType(Image), findsOneWidget);
  });

  testWidgets('bytes inválidos não quebram a bolha', (tester) async {
    final broken = PlayGeneratedImage(
      id: 'img-quebrada',
      bytes: Uint8List.fromList(const [1, 2, 3]),
      mimeType: 'image/png',
      prompt: 'Palco',
      providerId: 'openai.gpt-image',
      createdAt: DateTime.utc(2026, 10, 14),
    );

    await pumpCard(tester, value: broken);
    await tester.pump(const Duration(milliseconds: 100));

    expect(tester.takeException(), isNull);
  });
}

class _FakeSaver implements PlayGeneratedImageSaver {
  _FakeSaver({required this.outcome});

  final PlayGeneratedImageSaveOutcome outcome;
  int savedCount = 0;
  PlayGeneratedImage? lastImage;

  @override
  Future<PlayGeneratedImageSaveOutcome> save(PlayGeneratedImage image) async {
    savedCount++;
    lastImage = image;
    return outcome;
  }

  @override
  String suggestedFilename(PlayGeneratedImage image) =>
      'djproai-imagem-${image.id}.png';
}
