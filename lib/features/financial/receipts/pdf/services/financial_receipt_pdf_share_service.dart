import 'package:flutter/services.dart';
import 'package:printing/printing.dart';

/// Compartilhamento nativo do PDF do recibo (share sheet do sistema).
///
/// Reutiliza a mesma infraestrutura de `printing` já usada por orçamentos e
/// contratos — nenhuma pasta temporária paralela é criada.
abstract class FinancialReceiptPdfShareService {
  Future<bool> share({
    required Uint8List bytes,
    required String filename,
    String? subject,
    String? body,
  });
}

class PlatformFinancialReceiptPdfShareService
    implements FinancialReceiptPdfShareService {
  const PlatformFinancialReceiptPdfShareService();

  @override
  Future<bool> share({
    required Uint8List bytes,
    required String filename,
    String? subject,
    String? body,
  }) async {
    if (bytes.isEmpty) {
      return false;
    }
    try {
      return await Printing.sharePdf(
        bytes: bytes,
        filename: filename,
        subject: subject,
        body: body,
      );
    } on PlatformException {
      return false;
    } on MissingPluginException {
      // Plataforma sem share sheet: falha explícita, nunca silenciosa.
      return false;
    } catch (_) {
      return false;
    }
  }
}
