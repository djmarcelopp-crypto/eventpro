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

/// O contrato não possui a fotografia congelada do evento
/// ([ContractEventSnapshot]): o documento histórico não pode ser reconstruído
/// a partir do orçamento vivo.
class ContractPdfPreviewMissingSnapshot extends ContractPdfPreviewState {
  const ContractPdfPreviewMissingSnapshot();
}

class ContractPdfPreviewReady extends ContractPdfPreviewState {
  const ContractPdfPreviewReady({
    required this.bytes,
    required this.filename,
    this.isExporting = false,
    this.isSharing = false,
  });

  final Uint8List bytes;
  final String filename;
  final bool isExporting;
  final bool isSharing;

  bool get busy => isExporting || isSharing;

  ContractPdfPreviewReady copyWith({bool? isExporting, bool? isSharing}) {
    return ContractPdfPreviewReady(
      bytes: bytes,
      filename: filename,
      isExporting: isExporting ?? this.isExporting,
      isSharing: isSharing ?? this.isSharing,
    );
  }
}
