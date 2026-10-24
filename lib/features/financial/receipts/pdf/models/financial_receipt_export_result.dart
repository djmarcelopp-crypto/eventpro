/// Resultado de salvar o PDF do recibo.
class FinancialReceiptExportResult {
  const FinancialReceiptExportResult({
    required this.saved,
    required this.cancelled,
    this.savedPath,
    this.errorMessage,
  });

  final bool saved;
  final bool cancelled;
  final String? savedPath;
  final String? errorMessage;

  bool get isSuccess => saved;
  bool get isCancelled => cancelled;

  static FinancialReceiptExportResult success([String? path]) {
    return FinancialReceiptExportResult(
      saved: true,
      cancelled: false,
      savedPath: path,
    );
  }

  static const cancelledResult = FinancialReceiptExportResult(
    saved: false,
    cancelled: true,
  );

  static FinancialReceiptExportResult failed([String? message]) {
    return FinancialReceiptExportResult(
      saved: false,
      cancelled: false,
      errorMessage: message,
    );
  }
}
