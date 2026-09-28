import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';

/// Diálogo de destino para salvar a imagem premium.
///
/// Mantém o mesmo padrão do módulo de contratos (`ContractPdfSaveDialogService`):
/// em desktop solicita um caminho; em mobile a exportação é delegada à
/// infraestrutura de tipo de arquivo. Nenhum caminho é inventado pela UI.
abstract class VisualPreviewSavePathService {
  Future<String?> pickSavePath({required String filename});
}

class FilePickerVisualPreviewSavePathService
    implements VisualPreviewSavePathService {
  const FilePickerVisualPreviewSavePathService();

  @override
  Future<String?> pickSavePath({required String filename}) {
    return FilePicker.platform.saveFile(
      dialogTitle: 'Salvar visualização premium',
      fileName: filename,
      type: FileType.custom,
      allowedExtensions: const ['png'],
    );
  }
}

/// Grava os bytes da imagem em disco.
abstract class VisualPreviewImageWriter {
  Future<bool> writeBytes({required String path, required Uint8List bytes});
}

class LocalVisualPreviewImageWriter implements VisualPreviewImageWriter {
  const LocalVisualPreviewImageWriter();

  @override
  Future<bool> writeBytes({
    required String path,
    required Uint8List bytes,
  }) async {
    final file = File(path);
    await file.writeAsBytes(bytes, flush: true);
    if (!await file.exists()) {
      return false;
    }
    final writtenLength = await file.length();
    return writtenLength == bytes.length;
  }
}

/// Resultado de uma exportação da imagem premium.
class VisualPreviewExportOutcome {
  const VisualPreviewExportOutcome({
    this.savedPath,
    this.cancelled = false,
    this.failed = false,
  });

  final String? savedPath;
  final bool cancelled;
  final bool failed;

  bool get isSuccess => savedPath != null && !cancelled && !failed;
}

/// Exporta a imagem premium gerada para um arquivo local.
///
/// No desktop solicita o caminho via diálogo e grava os bytes. Em mobile
/// apenas resolve o caminho (a persistência real é responsabilidade da
/// camada de apresentação, sem duplicar infraestrutura).
abstract class VisualPreviewImageExporter {
  Future<VisualPreviewExportOutcome> export({
    required Uint8List bytes,
    required String filename,
  });
}

class PlatformVisualPreviewImageExporter implements VisualPreviewImageExporter {
  const PlatformVisualPreviewImageExporter({
    VisualPreviewSavePathService? savePathService,
    VisualPreviewImageWriter? writer,
  }) : _savePathService =
           savePathService ?? const FilePickerVisualPreviewSavePathService(),
       _writer = writer ?? const LocalVisualPreviewImageWriter();

  final VisualPreviewSavePathService _savePathService;
  final VisualPreviewImageWriter _writer;

  @override
  Future<VisualPreviewExportOutcome> export({
    required Uint8List bytes,
    required String filename,
  }) async {
    try {
      final savedPath = await _savePathService.pickSavePath(filename: filename);
      if (savedPath == null) {
        return const VisualPreviewExportOutcome(cancelled: true);
      }

      final written = await _writer.writeBytes(path: savedPath, bytes: bytes);
      if (!written) {
        return const VisualPreviewExportOutcome(failed: true);
      }

      return VisualPreviewExportOutcome(savedPath: savedPath);
    } on PlatformException {
      return const VisualPreviewExportOutcome(failed: true);
    } on FileSystemException {
      return const VisualPreviewExportOutcome(failed: true);
    } on Object {
      return const VisualPreviewExportOutcome(failed: true);
    }
  }
}
