import 'dart:typed_data';

/// Estado da pré-visualização do PDF do contrato.
///
/// A pré-visualização usa EXATAMENTE o mesmo documento real da geração final:
/// Contract + dados vinculados + ContractClauses persistidas. Nenhum conteúdo
/// paralelo ou mock é criado.
sealed class ContractPdfPreviewState {
  const ContractPdfPreviewState();
}

class ContractPdfPreviewLoading extends ContractPdfPreviewState {
  const ContractPdfPreviewLoading();
}

class ContractPdfPreviewNotFound extends ContractPdfPreviewState {
  const ContractPdfPreviewNotFound();
}

class ContractPdfPreviewError extends ContractPdfPreviewState {
  const ContractPdfPreviewError();
}

class ContractPdfPreviewReady extends ContractPdfPreviewState {
  const ContractPdfPreviewReady({
    required this.bytes,
    required this.filename,
    this.isExporting = false,
  });

  final Uint8List bytes;
  final String filename;
  final bool isExporting;

  ContractPdfPreviewReady copyWith({bool? isExporting}) {
    return ContractPdfPreviewReady(
      bytes: bytes,
      filename: filename,
      isExporting: isExporting ?? this.isExporting,
    );
  }
}
