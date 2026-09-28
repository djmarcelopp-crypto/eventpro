import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/contract_pdf_providers.dart';
import '../../providers/contract_provider.dart';
import '../models/contract_pdf_export_result.dart';
import '../models/contract_pdf_preview_state.dart';
import '../utils/contract_pdf_file_persistence.dart';
import '../utils/contract_pdf_filename.dart';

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

    final contract = ref.read(contractProvider.notifier).findById(contractId);
    if (!ref.mounted) return;
    if (contract == null) {
      state = const ContractPdfPreviewNotFound();
      return;
    }

    final generation = await ref
        .read(contractPdfGeneratorServiceProvider)
        .generate(contract);
    if (!ref.mounted) return;
    if (generation.snapshotMissing) {
      state = const ContractPdfPreviewMissingSnapshot();
      return;
    }
    if (!generation.isSuccess || generation.bytes == null) {
      state = const ContractPdfPreviewError();
      return;
    }

    _cachedBytes = generation.bytes;
    state = ContractPdfPreviewReady(
      bytes: generation.bytes!,
      filename: ContractPdfFilename.forNumber(contract.contractNumber),
    );
  }

  /// Exporta o PDF gerado (salva em desktop / compartilha em mobile) e
  /// persiste o caminho real do arquivo no contrato ([Contract.filePath]).
  ///
  /// O `filePath` é registrado SOMENTE em contrato editável (`draft`/
  /// `generated`). Em contrato congelado a exportação é somente leitura: o
  /// arquivo é salvo, mas nenhum campo do contrato é gravado.
  Future<ContractPdfExportResult> exportPdf() async {
    final current = state;
    if (current is! ContractPdfPreviewReady || current.busy) {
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
      final savedPath = result.savedPath;
      if (result.isSuccess && savedPath != null) {
        final contract = ref
            .read(contractProvider.notifier)
            .findById(contractId);
        if (contract != null &&
            ContractPdfFilePersistence.allowsFilePathWrite(contract)) {
          await ref
              .read(contractProvider.notifier)
              .saveFilePath(contractId, savedPath);
        }
      }
      return result;
    } finally {
      final latest = state;
      if (latest is ContractPdfPreviewReady) {
        state = latest.copyWith(isExporting: false);
      }
    }
  }

  /// Reenvia o MESMO contrato pelo compartilhamento nativo do sistema.
  ///
  /// Operação de distribuição: reutiliza o mesmo `contractId`, o mesmo número e
  /// o mesmo documento gerado a partir da fotografia congelada. Não cria
  /// contrato, não cria snapshot e não altera `status`, `frozenAt` nem qualquer
  /// outro campo do contrato ou do orçamento.
  Future<bool> sharePdf() async {
    final current = state;
    if (current is! ContractPdfPreviewReady || current.busy) return false;

    final bytes = _cachedBytes;
    if (bytes == null || bytes.isEmpty) return false;

    state = current.copyWith(isSharing: true);
    try {
      final contract = ref.read(contractProvider.notifier).findById(contractId);
      return await ref
          .read(contractPdfShareServiceProvider)
          .share(
            bytes: bytes,
            filename: current.filename,
            subject: contract == null
                ? null
                : 'Contrato ${contract.contractNumber}',
            body: contract == null
                ? null
                : 'Segue novamente o contrato '
                      '${contract.contractNumber} para sua conferência e '
                      'assinatura.',
          );
    } finally {
      final latest = state;
      if (latest is ContractPdfPreviewReady) {
        state = latest.copyWith(isSharing: false);
      }
    }
  }
}

final contractPdfPreviewControllerProvider = NotifierProvider.autoDispose
    .family<ContractPdfPreviewController, ContractPdfPreviewState, String>(
      ContractPdfPreviewController.new,
    );
