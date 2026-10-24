import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:printing/printing.dart';

import '../models/financial_receipt_export_result.dart';

/// Exporta o PDF do recibo.
///
/// Desktop: abre o diálogo nativo "Salvar como" e grava o arquivo.
/// Mobile: usa o share sheet do sistema (o usuário escolhe onde salvar).
///
/// Nada é gravado no banco nesta operação — exportar não altera o recibo nem
/// o lançamento.
abstract class FinancialReceiptPdfExportService {
  Future<FinancialReceiptExportResult> save({
    required Uint8List bytes,
    required String filename,
  });
}

class PlatformFinancialReceiptPdfExportService
    implements FinancialReceiptPdfExportService {
  const PlatformFinancialReceiptPdfExportService();

  @override
  Future<FinancialReceiptExportResult> save({
    required Uint8List bytes,
    required String filename,
  }) async {
    if (bytes.isEmpty) {
      return FinancialReceiptExportResult.failed(
        'O PDF do recibo está vazio. Tente novamente.',
      );
    }

    try {
      if (Platform.isAndroid || Platform.isIOS) {
        final shared = await Printing.sharePdf(
          bytes: bytes,
          filename: filename,
        );
        return shared
            ? FinancialReceiptExportResult.success()
            : FinancialReceiptExportResult.failed(
                'Não foi possível compartilhar o PDF do recibo.',
              );
      }

      final path = await FilePicker.platform.saveFile(
        dialogTitle: 'Salvar recibo em PDF',
        fileName: filename,
        type: FileType.custom,
        allowedExtensions: const ['pdf'],
      );
      if (path == null) {
        return FinancialReceiptExportResult.cancelledResult;
      }

      final file = File(path);
      await file.writeAsBytes(bytes, flush: true);
      if (!await file.exists() || await file.length() != bytes.length) {
        return FinancialReceiptExportResult.failed(
          'Não foi possível gravar o arquivo do recibo.',
        );
      }
      return FinancialReceiptExportResult.success(path);
    } on PlatformException {
      return FinancialReceiptExportResult.failed(
        'Não foi possível salvar o PDF do recibo.',
      );
    } on FileSystemException {
      return FinancialReceiptExportResult.failed(
        'Não foi possível gravar o arquivo do recibo.',
      );
    } catch (_) {
      return FinancialReceiptExportResult.failed(
        'Não foi possível salvar o PDF do recibo.',
      );
    }
  }
}
