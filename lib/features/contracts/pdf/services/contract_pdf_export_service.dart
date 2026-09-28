import 'dart:io';

import 'package:flutter/services.dart';
import 'package:printing/printing.dart';

import '../models/contract_pdf_export_result.dart';
import 'contract_pdf_file_writer_service.dart';
import 'contract_pdf_save_dialog_service.dart';

/// Exporta o PDF do contrato (compartilhar em mobile / salvar em desktop).
abstract class ContractPdfExportService {
  Future<ContractPdfExportResult> export({
    required Uint8List bytes,
    required String filename,
  });
}

class PlatformContractPdfExportService implements ContractPdfExportService {
  const PlatformContractPdfExportService({
    ContractPdfSaveDialogService? saveDialog,
    ContractPdfFileWriterService? fileWriter,
  }) : _saveDialog =
           saveDialog ?? const FilePickerContractPdfSaveDialogService(),
       _fileWriter = fileWriter ?? const LocalContractPdfFileWriterService();

  final ContractPdfSaveDialogService _saveDialog;
  final ContractPdfFileWriterService _fileWriter;

  @override
  Future<ContractPdfExportResult> export({
    required Uint8List bytes,
    required String filename,
  }) async {
    try {
      if (Platform.isAndroid || Platform.isIOS) {
        final shared = await Printing.sharePdf(
          bytes: bytes,
          filename: filename,
        );
        return shared
            ? ContractPdfExportResult.success()
            : ContractPdfExportResult.failed();
      }

      final savedPath = await _saveDialog.pickSavePath(filename: filename);
      if (savedPath == null) {
        return ContractPdfExportResult.cancelled();
      }

      final written = await _fileWriter.writeBytes(
        path: savedPath,
        bytes: bytes,
      );
      if (!written) {
        return ContractPdfExportResult.failed();
      }

      return ContractPdfExportResult.success(savedPath);
    } on PlatformException {
      return ContractPdfExportResult.failed();
    } on FileSystemException {
      return ContractPdfExportResult.failed();
    } catch (_) {
      return ContractPdfExportResult.failed();
    }
  }
}
