/// Estado de um recibo de pagamento.
///
/// Um recibo nunca é apagado: quando o pagamento é estornado ou o documento é
/// cancelado, ele passa a [cancelled] e continua no histórico, com motivo e
/// data — a reimpressão sai carimbada como cancelada.
enum FinancialReceiptStatus { issued, cancelled }

extension FinancialReceiptStatusLabels on FinancialReceiptStatus {
  String get label => switch (this) {
    FinancialReceiptStatus.issued => 'Emitido',
    FinancialReceiptStatus.cancelled => 'Cancelado',
  };
}
