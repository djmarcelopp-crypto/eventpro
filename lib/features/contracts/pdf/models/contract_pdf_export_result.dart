/// Resultado da exportação do PDF do contrato.
enum ContractPdfExportStatus { success, cancelled, failed }

class ContractPdfExportResult {
  const ContractPdfExportResult._(this.status, [this.savedPath]);

  factory ContractPdfExportResult.success([String? savedPath]) =>
      ContractPdfExportResult._(ContractPdfExportStatus.success, savedPath);

  factory ContractPdfExportResult.cancelled() =>
      const ContractPdfExportResult._(ContractPdfExportStatus.cancelled);

  factory ContractPdfExportResult.failed() =>
      const ContractPdfExportResult._(ContractPdfExportStatus.failed);

  final ContractPdfExportStatus status;

  /// Caminho real do arquivo salvo em desktop (null em mobile/PDF compartilhado
  /// e nos demais estados). Usado para persistir [Contract.filePath].
  final String? savedPath;

  bool get isSuccess => status == ContractPdfExportStatus.success;
  bool get isCancelled => status == ContractPdfExportStatus.cancelled;
}
