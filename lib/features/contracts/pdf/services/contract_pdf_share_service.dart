import 'package:flutter/services.dart';
import 'package:printing/printing.dart';

/// Abre o compartilhamento NATIVO do sistema operacional com o PDF informado.
///
/// Reutiliza a infraestrutura já existente no projeto (`Printing.sharePdf`,
/// do package `printing`, o mesmo usado por orçamentos e checklists
/// operacionais). No macOS isso abre o `NSSharingServicePicker` (AirDrop,
/// Mail, Mensagens, WhatsApp instalado…); nas demais plataformas usa o share
/// sheet equivalente do sistema.
///
/// Nenhuma infraestrutura paralela de arquivos é criada e nenhum dado é
/// gravado no banco: os bytes vêm do PDF gerado a partir da fotografia
/// congelada do contrato (`ContractEventSnapshot`).
abstract class ContractPdfShareService {
  Future<bool> share({
    required Uint8List bytes,
    required String filename,
    String? subject,
    String? body,
  });
}

class PlatformContractPdfShareService implements ContractPdfShareService {
  const PlatformContractPdfShareService();

  @override
  Future<bool> share({
    required Uint8List bytes,
    required String filename,
    String? subject,
    String? body,
  }) async {
    if (bytes.isEmpty) return false;

    try {
      return await Printing.sharePdf(
        bytes: bytes,
        filename: filename,
        subject: subject,
        body: body,
      );
    } on PlatformException {
      return false;
    } on MissingPluginException {
      // Plataforma sem implementação de share sheet: tratado como falha
      // explícita para que a UI informe o usuário em vez de falhar em silêncio.
      return false;
    } catch (_) {
      return false;
    }
  }
}
