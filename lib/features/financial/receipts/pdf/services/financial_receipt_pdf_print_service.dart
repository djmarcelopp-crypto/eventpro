import 'package:flutter/services.dart';
import 'package:printing/printing.dart';

/// Impressão direta do PDF do recibo pelo diálogo de impressão do sistema.
///
/// É uma ação de saída: o documento real gerado é enviado à impressora, sem
/// criar arquivo intermediário nem tocar em qualquer dado persistido.
abstract class FinancialReceiptPdfPrintService {
  Future<bool> print({required Uint8List bytes, required String filename});
}

class PlatformFinancialReceiptPdfPrintService
    implements FinancialReceiptPdfPrintService {
  const PlatformFinancialReceiptPdfPrintService();

  @override
  Future<bool> print({
    required Uint8List bytes,
    required String filename,
  }) async {
    if (bytes.isEmpty) {
      return false;
    }
    try {
      await Printing.layoutPdf(
        name: filename,
        onLayout: (_) async => bytes,
      );
      return true;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    } catch (_) {
      return false;
    }
  }
}
