/// Forma de pagamento registrada na emissão do recibo.
///
/// Deliberadamente uma lista fechada: o recibo afirma um fato sobre o
/// recebimento, então o campo aceita apenas meios conhecidos — nunca texto
/// livre que possa virar informação duvidosa no documento. Ausente quando o
/// usuário escolhe "Não informar"; nesse caso o PDF simplesmente omite a linha.
enum FinancialReceiptPaymentMethod {
  pix,
  cash,
  creditCard,
  debitCard,
  bankTransfer,
  boleto,
  check,
  other,
}

extension FinancialReceiptPaymentMethodLabels on FinancialReceiptPaymentMethod {
  String get label => switch (this) {
    FinancialReceiptPaymentMethod.pix => 'Pix',
    FinancialReceiptPaymentMethod.cash => 'Dinheiro',
    FinancialReceiptPaymentMethod.creditCard => 'Cartão de crédito',
    FinancialReceiptPaymentMethod.debitCard => 'Cartão de débito',
    FinancialReceiptPaymentMethod.bankTransfer => 'Transferência bancária',
    FinancialReceiptPaymentMethod.boleto => 'Boleto',
    FinancialReceiptPaymentMethod.check => 'Cheque',
    FinancialReceiptPaymentMethod.other => 'Outro',
  };

  static FinancialReceiptPaymentMethod? fromStorage(String? value) {
    if (value == null || value.isEmpty) {
      return null;
    }
    for (final method in FinancialReceiptPaymentMethod.values) {
      if (method.name == value) {
        return method;
      }
    }
    return null;
  }
}
