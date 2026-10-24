import 'financial_receipt.dart';

/// Resultado de uma operação de escrita de recibo (emissão, segunda via ou
/// cancelamento).
enum FinancialReceiptWriteStatus {
  success,
  notFound,
  blocked,
  validationFailed,
  failure,
}

class FinancialReceiptWriteResult {
  const FinancialReceiptWriteResult({
    required this.status,
    this.receipt,
    this.errors = const [],
  });

  final FinancialReceiptWriteStatus status;
  final FinancialReceipt? receipt;

  /// Mensagens prontas para a UI (nunca códigos crus).
  final List<String> errors;

  bool get isSuccess =>
      status == FinancialReceiptWriteStatus.success && receipt != null;

  static FinancialReceiptWriteResult success(FinancialReceipt receipt) {
    return FinancialReceiptWriteResult(
      status: FinancialReceiptWriteStatus.success,
      receipt: receipt,
    );
  }

  static FinancialReceiptWriteResult notFound() {
    return const FinancialReceiptWriteResult(
      status: FinancialReceiptWriteStatus.notFound,
      errors: ['Recibo ou lançamento não encontrado.'],
    );
  }

  static FinancialReceiptWriteResult blocked(String reason) {
    return FinancialReceiptWriteResult(
      status: FinancialReceiptWriteStatus.blocked,
      errors: [reason],
    );
  }

  static FinancialReceiptWriteResult validationFailed(List<String> errors) {
    return FinancialReceiptWriteResult(
      status: FinancialReceiptWriteStatus.validationFailed,
      errors: errors,
    );
  }

  static FinancialReceiptWriteResult failure() {
    return const FinancialReceiptWriteResult(
      status: FinancialReceiptWriteStatus.failure,
      errors: ['Não foi possível concluir a operação. Tente novamente.'],
    );
  }
}
