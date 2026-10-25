import 'dart:typed_data';

import 'package:eventpro/features/assistant/domain/play_generated_image/play_generated_image.dart';
import 'package:eventpro/features/visual_preview/data/play_generated_image_saver_adapter.dart';
import 'package:eventpro/features/visual_preview/data/visual_preview_image_exporter.dart';
import 'package:flutter_test/flutter_test.dart';

/// Salvar a imagem do chat reusa a **mesma** infraestrutura de arquivo da
/// visualização premium: um só comportamento por plataforma, sem duplicar
/// diálogo de destino nem gravação.
///
/// A distinção cancelado × falhou é preservada porque ela é visível ao usuário:
/// quem fechou o diálogo não deve ler "não foi possível salvar".
void main() {
  PlayGeneratedImage image({String id = 'img-1', String mimeType = 'image/png'}) {
    return PlayGeneratedImage(
      id: id,
      bytes: Uint8List.fromList(const [1, 2, 3, 4]),
      mimeType: mimeType,
      prompt: 'Palco premium',
      providerId: 'openai.gpt-image',
      createdAt: DateTime.utc(2026, 10, 14),
    );
  }

  group('nome sugerido', () {
    test('usa o id do artefato e a extensão do MIME real', () {
      final saver = PlayGeneratedImageSaverAdapter(exporter: _StubExporter());

      expect(saver.suggestedFilename(image()), 'djproai-imagem-img-1.png');
      expect(
        saver.suggestedFilename(image(id: 'img-2', mimeType: 'image/jpeg')),
        'djproai-imagem-img-2.jpg',
      );
      expect(
        saver.suggestedFilename(image(id: 'img-3', mimeType: 'image/webp')),
        'djproai-imagem-img-3.webp',
      );
    });

    test('ids diferentes nunca colidem no mesmo nome de arquivo', () {
      final saver = PlayGeneratedImageSaverAdapter(exporter: _StubExporter());

      expect(
        saver.suggestedFilename(image(id: 'a')),
        isNot(saver.suggestedFilename(image(id: 'b'))),
      );
    });
  });

  group('tradução do resultado', () {
    test('sucesso devolve o caminho gravado', () async {
      final saver = PlayGeneratedImageSaverAdapter(
        exporter: _StubExporter(
          outcome: const VisualPreviewExportOutcome(
            savedPath: '/tmp/djproai.png',
          ),
        ),
      );

      final outcome = await saver.save(image());

      expect(outcome.isSuccess, isTrue);
      expect(outcome.savedPath, '/tmp/djproai.png');
      expect(outcome.cancelled, isFalse);
      expect(outcome.failed, isFalse);
    });

    test('cancelamento do diálogo não é falha', () async {
      final saver = PlayGeneratedImageSaverAdapter(
        exporter: _StubExporter(
          outcome: const VisualPreviewExportOutcome(cancelled: true),
        ),
      );

      final outcome = await saver.save(image());

      expect(outcome.cancelled, isTrue);
      expect(outcome.failed, isFalse);
      expect(outcome.isSuccess, isFalse);
    });

    test('falha de gravação é reportada como falha', () async {
      final saver = PlayGeneratedImageSaverAdapter(
        exporter: _StubExporter(
          outcome: const VisualPreviewExportOutcome(failed: true),
        ),
      );

      final outcome = await saver.save(image());

      expect(outcome.failed, isTrue);
      expect(outcome.cancelled, isFalse);
      expect(outcome.isSuccess, isFalse);
    });

    test('grava os bytes reais com o nome sugerido', () async {
      final exporter = _StubExporter(
        outcome: const VisualPreviewExportOutcome(savedPath: '/tmp/x.png'),
      );
      final saver = PlayGeneratedImageSaverAdapter(exporter: exporter);

      await saver.save(image(id: 'img-9'));

      expect(exporter.lastFilename, 'djproai-imagem-img-9.png');
      expect(exporter.lastBytes, const [1, 2, 3, 4]);
    });
  });
}

class _StubExporter implements VisualPreviewImageExporter {
  _StubExporter({this.outcome = const VisualPreviewExportOutcome()});

  final VisualPreviewExportOutcome outcome;

  Uint8List? lastBytes;
  String? lastFilename;

  @override
  Future<VisualPreviewExportOutcome> export({
    required Uint8List bytes,
    required String filename,
  }) async {
    lastBytes = bytes;
    lastFilename = filename;
    return outcome;
  }
}
