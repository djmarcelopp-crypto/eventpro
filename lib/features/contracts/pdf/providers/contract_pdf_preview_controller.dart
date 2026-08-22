import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/contract_pdf_providers.dart';
import '../../providers/contract_provider.dart';
import '../models/contract_pdf_export_result.dart';
import '../models/contract_pdf_preview_state.dart';

/// Controla a pré-visualização do PDF do contrato.
///
/// A pré-visualização gera o MESMO documento real (via
/// [ContractPdfGeneratorService]) que a geração final — nunca um preview
/// paralelo. Os dados vêm exclusivamente do contrato persistido, do orçamento
/// vinculado e das ContractClauses persistidas. Alterações devem estar salvas
/// antes de abrir a pré-visualização.
class ContractPdfPreviewController extends Notifier<ContractPdfPreviewState> {
  ContractPdfPreviewController(this.contractId);

  final String contractId;
  Uint8List? _cachedBytes;
  var _generationStarted = false;

  @override
  ContractPdfPreviewState build() {
    Future.microtask(_generateOnce);
    return const ContractPdfPreviewLoading();
  }

  /// Força uma nova geração com os dados atuais (usada antes de exportar).
  Future<void> regeneratePdf() async {
    if (state is ContractPdfPreviewLoading) {
      await _generateOnce();
      return;
    }
    _generationStarted = false;
    state = const ContractPdfPreviewLoading();
    await _generateOnce();
  }

  Future<void> _generateOnce() async {
    if (_generationStarted) return;
    _generationStarted = true;

    final contract = ref
        .read(contractProvider.notifier)
        .findById(contractId);
    if (!ref.mounted) return;
    if (contract == null) {
      state = const ContractPdfPreviewNotFound();
      return;
    }

    final generation = await ref
        .read(contractPdfGeneratorServiceProvider)
        .generate(contract);
    if (!ref.mounted) return;
    if (!generation.isSuccess || generation.bytes == null) {
      state = const ContractPdfPreviewError();
      return;
    }

    _cachedBytes = generation.bytes;
    final filename =
        'contrato_${contract.contractNumber.replaceAll(RegExp(r'[^A-Za-z0-9-]'), '_')}.pdf';
    state = ContractPdfPreviewReady(
      bytes: generation.bytes!,
      filename: filename,
    );
  }

  /// Exporta o PDF gerado (salva em desktop / compartilha em mobile) e
  /// persiste o caminho real do arquivo no contrato ([Contract.filePath]).
  Future<ContractPdfExportResult> exportPdf() async {
    final current = state;
    if (current is! ContractPdfPreviewReady || current.isExporting) {
      return ContractPdfExportResult.cancelled();
    }

    final bytes = _cachedBytes;
    if (bytes == null || bytes.isEmpty) {
      return ContractPdfExportResult.failed();
    }

    state = current.copyWith(isExporting: true);
    try {
      final result = await ref
          .read(contractPdfExportServiceProvider)
          .export(bytes: bytes, filename: current.filename);
      if (result.isSuccess && result.savedPath != null) {
        await ref
            .read(contractProvider.notifier)
            .saveFilePath(contractId, result.savedPath!);
      }
      return result;
    } finally {
      final latest = state;
      if (latest is ContractPdfPreviewReady) {
        state = latest.copyWith(isExporting: false);
      }
    }
  }
}

final contractPdfPreviewControllerProvider =
    NotifierProvider.autoDispose.family<ContractPdfPreviewController,
        ContractPdfPreviewState, String>(
  ContractPdfPreviewController.new,
);
