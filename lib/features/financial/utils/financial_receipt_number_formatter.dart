/// Formatação do número do recibo: `REC-AAAA-####`.
///
/// O prefixo é fixo (`REC`) e a sequência tem 4 dígitos, como no faturamento
/// (`INV-AAAA-####`) — mesma família visual, document type distinto. A
/// sequência cresce por ano e nunca é reaproveitada.
abstract class FinancialReceiptNumberFormatter {
  static const prefix = 'REC';

  static String format({required int year, required int sequence}) {
    return '$prefix-$year-${sequence.toString().padLeft(4, '0')}';
  }
}
