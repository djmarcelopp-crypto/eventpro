import 'dart:io';

import 'package:eventpro/features/visual_preview/data/visual_preview_image_exporter.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PlatformVisualPreviewImageExporter', () {
    late _FakeSavePathService fakeDialog;
    late _FakeImageWriter fakeWriter;
    late PlatformVisualPreviewImageExporter exporter;
    late Uint8List bytes;

    setUp(() {
      fakeDialog = _FakeSavePathService();
      fakeWriter = _FakeImageWriter();
      exporter = PlatformVisualPreviewImageExporter(
        savePathService: fakeDialog,
        writer: fakeWriter,
      );
      bytes = Uint8List.fromList(const [0x89, 0x50, 0x4E, 0x47]);
    });

    test('grava após destino escolhido', () async {
      fakeDialog.nextPath = '/tmp/visualizacao_premium.png';

      final outcome = await exporter.export(
        bytes: bytes,
        filename: 'visualizacao_premium.png',
      );

      expect(outcome.isSuccess, isTrue);
      expect(outcome.savedPath, '/tmp/visualizacao_premium.png');
      expect(fakeDialog.pickCallCount, 1);
      expect(fakeDialog.lastFilename, 'visualizacao_premium.png');
      expect(fakeWriter.writeCallCount, 1);
      expect(fakeWriter.lastBytes, same(bytes));
    });

    test('cancelamento do diálogo é silencioso', () async {
      fakeDialog.nextPath = null;

      final outcome = await exporter.export(
        bytes: bytes,
        filename: 'visualizacao_premium.png',
      );

      expect(outcome.cancelled, isTrue);
      expect(outcome.isSuccess, isFalse);
      expect(fakeWriter.writeCallCount, 0);
    });

    test('falha no diálogo devolve falha genérica', () async {
      fakeDialog.errorToThrow = PlatformException(code: 'dialog_error');

      final outcome = await exporter.export(
        bytes: bytes,
        filename: 'visualizacao_premium.png',
      );

      expect(outcome.failed, isTrue);
      expect(fakeWriter.writeCallCount, 0);
    });

    test('falha ao gravar devolve falha genérica', () async {
      fakeDialog.nextPath = '/tmp/visualizacao_premium.png';
      fakeWriter.nextWriteSuccess = false;

      final outcome = await exporter.export(
        bytes: bytes,
        filename: 'visualizacao_premium.png',
      );

      expect(outcome.failed, isTrue);
      expect(fakeWriter.writeCallCount, 1);
    });

    test('FileSystemException ao gravar devolve falha genérica', () async {
      fakeDialog.nextPath = '/tmp/visualizacao_premium.png';
      fakeWriter.errorToThrow = const FileSystemException('write failed');

      final outcome = await exporter.export(
        bytes: bytes,
        filename: 'visualizacao_premium.png',
      );

      expect(outcome.failed, isTrue);
    });
  });

  group('LocalVisualPreviewImageWriter', () {
    const writer = LocalVisualPreviewImageWriter();

    test('grava e confirma o tamanho', () async {
      final tempDir = await Directory.systemTemp.createTemp('visual_preview_w');
      addTearDown(() => tempDir.deleteSync(recursive: true));

      final path = '${tempDir.path}/img.png';
      final bytes = Uint8List.fromList(const [1, 2, 3, 4]);

      expect(await writer.writeBytes(path: path, bytes: bytes), isTrue);
      expect(await File(path).readAsBytes(), bytes);
    });

    test('falha em caminho inválido lança FileSystemException', () async {
      await expectLater(
        writer.writeBytes(
          path: '/inexistente/img.png',
          bytes: Uint8List.fromList(const [1]),
        ),
        throwsA(isA<FileSystemException>()),
      );
    });
  });
}

class _FakeSavePathService implements VisualPreviewSavePathService {
  int pickCallCount = 0;
  String? nextPath;
  Object? errorToThrow;
  String? lastFilename;

  @override
  Future<String?> pickSavePath({required String filename}) async {
    pickCallCount++;
    lastFilename = filename;
    if (errorToThrow != null) {
      throw errorToThrow!;
    }
    return nextPath;
  }
}

class _FakeImageWriter implements VisualPreviewImageWriter {
  int writeCallCount = 0;
  bool nextWriteSuccess = true;
  Object? errorToThrow;
  String? lastPath;
  Uint8List? lastBytes;

  @override
  Future<bool> writeBytes({
    required String path,
    required Uint8List bytes,
  }) async {
    writeCallCount++;
    lastPath = path;
    lastBytes = bytes;
    if (errorToThrow != null) {
      throw errorToThrow!;
    }
    return nextWriteSuccess;
  }
}
