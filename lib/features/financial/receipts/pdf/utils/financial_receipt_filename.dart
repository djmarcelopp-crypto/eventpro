import '../../../models/financial_receipt.dart';

/// Nome do arquivo exportado a partir do documento real.
///
/// O número do recibo e a via entram no nome para que o arquivo salvo continue
/// rastreável fora do aplicativo (o usuário costuma reenviar o PDF por
/// WhatsApp e por e-mail).
abstract class FinancialReceiptFilename {
  static String forReceipt(FinancialReceipt receipt, {int? copyNumber}) {
    final via = copyNumber ?? receipt.copyCount;
    final suffix = via <= 1 ? '' : ' - ${via}a via';
    return 'Recibo ${receipt.number}$suffix.pdf';
  }
}
