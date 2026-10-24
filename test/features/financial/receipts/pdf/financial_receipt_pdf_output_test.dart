import 'dart:typed_data';

import 'package:eventpro/features/financial/receipts/pdf/models/financial_receipt_export_result.dart';
import 'package:eventpro/features/financial/receipts/pdf/services/financial_receipt_pdf_export_service.dart';
import 'package:eventpro/features/financial/receipts/pdf/services/financial_receipt_pdf_print_service.dart';
import 'package:eventpro/features/financial/receipts/pdf/utils/financial_receipt_filename.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../utils/support/financial_receipt_test_data.dart';

void main() {
  group('FinancialReceiptFilename', () {
    test('primeira via usa apenas o número do recibo', () {
      expect(
        FinancialReceiptFilename.forReceipt(sampleReceipt()),
        'Recibo REC-2026-0001.pdf',
      );
    });

    test('segunda via é identificada no nome do arquivo', () {
      expect(
        FinancialReceiptFilename.forReceipt(
          sampleReceipt(copyCount: 2),
          copyNumber: 2,
        ),
        'Recibo REC-2026-0001 - 2a via.pdf',
      );
    });

    test('terceira via também é identificada', () {
      expect(
        FinancialReceiptFilename.forReceipt(
          sampleReceipt(copyCount: 3),
          copyNumber: 3,
        ),
        'Recibo REC-2026-0001 - 3a via.pdf',
      );
    });
  });

  group('FinancialReceiptExportResult', () {
    test('success, cancelled e failed expõem o estado correto', () {
      final success = FinancialReceiptExportResult.success('/tmp/recibo.pdf');
      expect(success.isSuccess, isTrue);
      expect(success.isCancelled, isFalse);
      expect(success.savedPath, '/tmp/recibo.pdf');

      expect(FinancialReceiptExportResult.cancelledResult.isCancelled, isTrue);
      expect(FinancialReceiptExportResult.cancelledResult.isSuccess, isFalse);

      final failed = FinancialReceiptExportResult.failed('erro');
      expect(failed.isSuccess, isFalse);
      expect(failed.isCancelled, isFalse);
      expect(failed.errorMessage, 'erro');
    });
  });

  group('serviços de saída do PDF', () {
    test('exportação rejeita bytes vazios sem tocar no sistema', () async {
      const service = PlatformFinancialReceiptPdfExportService();

      final result = await service.save(
        bytes: Uint8List(0),
        filename: 'Recibo REC-2026-0001.pdf',
      );

      expect(result.isSuccess, isFalse);
      expect(result.errorMessage, contains('vazio'));
    });

    test('impressão rejeita bytes vazios sem abrir o diálogo', () async {
      const service = PlatformFinancialReceiptPdfPrintService();

      final printed = await service.print(
        bytes: Uint8List(0),
        filename: 'Recibo REC-2026-0001.pdf',
      );

      expect(printed, isFalse);
    });
  });
}
