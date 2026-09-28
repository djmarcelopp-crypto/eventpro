import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/contract.dart';
import '../../providers/contract_pdf_providers.dart';
import '../../providers/contract_provider.dart';
import '../models/contract_pdf_export_result.dart';
import '../utils/contract_pdf_file_persistence.dart';
import '../utils/contract_pdf_filename.dart';

/// Ação de documento disparada a partir do detalhe do contrato.
enum ContractPdfAction { download, resend }

class ContractPdfDetailActionsState {
  const ContractPdfDetailActionsState({this.busyAction});

  /// Ação em andamento (para feedback visual). `null` = ocioso.
  final ContractPdfAction? busyAction;

  bool get busy => busyAction != null;
}

/// Ações de distribuição do contrato: baixar e reenviar.
///
/// Fonte única do documento: o PDF é SEMPRE gerado por
/// [ContractPdfGeneratorService], que lê os dados do evento exclusivamente da
/// fotografia congelada (`ContractEventSnapshot`) e as cláusulas persistidas no
/// contrato. O orçamento vivo nunca é usado para reconstruir o documento.
///
/// Imutabilidade: reenviar NÃO cria contrato, NÃO cria snapshot, NÃO altera
/// `status`, `frozenAt`, `revision`, conteúdo jurídico ou dados financeiros.
/// Baixar só registra `filePath` quando o contrato ainda é editável
/// (`draft`/`generated`); em contrato congelado a operação é somente leitura.
///
/// O estado é intencionalmente efêmero (apenas `busyAction`) e os bytes NÃO são
/// mantidos em memória após cada operação — nenhum documento fica retido.
class ContractPdfDetailActionsController
    extends Notifier<ContractPdfDetailActionsState> {
  ContractPdfDetailActionsController(this.contractId);

  final String contractId;

  var _inFlight = false;

  @override
  ContractPdfDetailActionsState build() {
    return const ContractPdfDetailActionsState();
  }

  /// Baixa/salva o PDF do contrato.
  ///
  /// Em contrato congelado o arquivo é gerado e salvo, mas o registro NÃO é
  /// tocado (sem `saveFilePath`).
  Future<ContractPdfExportResult> download() async {
    final resolved = await _resolve(ContractPdfAction.download);
    if (resolved == null) return ContractPdfExportResult.failed();

    try {
      final result = await ref
          .read(contractPdfExportServiceProvider)
          .export(bytes: resolved.bytes, filename: resolved.filename);

      // Só persiste o caminho em contrato editável: contrato congelado é
      // documento histórico e não pode sofrer nenhum write.
      final savedPath = result.savedPath;
      if (result.isSuccess &&
          savedPath != null &&
          ContractPdfFilePersistence.allowsFilePathWrite(resolved.contract)) {
        await ref
            .read(contractProvider.notifier)
            .saveFilePath(resolved.contract.id, savedPath);
      }

      return result;
    } finally {
      _finish();
    }
  }

  /// Reenvia o MESMO contrato ao cliente pelo compartilhamento nativo.
  ///
  /// Utiliza o mesmo `contractId`, o mesmo número, o mesmo snapshot e o mesmo
  /// conteúdo. Nada é criado e nada é alterado no banco.
  Future<bool> resend() async {
    final resolved = await _resolve(ContractPdfAction.resend);
    if (resolved == null) return false;

    try {
      return await ref
          .read(contractPdfShareServiceProvider)
          .share(
            bytes: resolved.bytes,
            filename: resolved.filename,
            subject: 'Contrato ${resolved.contract.contractNumber}',
            body:
                'Segue novamente o contrato '
                '${resolved.contract.contractNumber} para sua conferência '
                'e assinatura.',
          );
    } finally {
      _finish();
    }
  }

  Future<_ResolvedContract?> _resolve(ContractPdfAction action) async {
    if (_inFlight) return null;
    _inFlight = true;
    if (ref.mounted) {
      state = ContractPdfDetailActionsState(busyAction: action);
    }

    final contract = ref.read(contractProvider.notifier).findById(contractId);
    if (contract == null) {
      _finish();
      return null;
    }

    final generation = await ref
        .read(contractPdfGeneratorServiceProvider)
        .generate(contract);
    if (!generation.isSuccess || generation.bytes == null) {
      _finish();
      return null;
    }

    return _ResolvedContract(
      contract: contract,
      bytes: generation.bytes!,
      filename: ContractPdfFilename.forNumber(contract.contractNumber),
    );
  }

  void _finish() {
    _inFlight = false;
    if (ref.mounted && state.busy) {
      state = const ContractPdfDetailActionsState();
    }
  }
}

class _ResolvedContract {
  const _ResolvedContract({
    required this.contract,
    required this.bytes,
    required this.filename,
  });

  final Contract contract;
  final Uint8List bytes;
  final String filename;
}

/// Ações de documento por contrato.
///
/// Não é `autoDispose`: o estado é apenas o indicador de ação em andamento e
/// nenhum byte de PDF é retido. Isso evita o agendamento de dispose do Riverpod
/// durante a troca de telas — que deixaria timers pendentes em testes.
final contractPdfDetailActionsControllerProvider = NotifierProvider.family<
  ContractPdfDetailActionsController,
  ContractPdfDetailActionsState,
  String
>(ContractPdfDetailActionsController.new);
