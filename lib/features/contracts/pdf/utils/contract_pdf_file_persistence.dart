import '../../models/contract.dart';

/// Gate de escrita de `Contract.filePath` por ações de documento.
///
/// O contrato é um documento histórico: quando CONGELADO (`sent`, `signed`,
/// `cancelled`, `expired`) nenhuma ação de visualizar/baixar/reenviar PDF pode
/// gravar no registro — nem mesmo o caminho do arquivo, porque isso stampa
/// `updatedAt` e altera o documento.
///
/// Somente contratos ainda editáveis (`draft`, `generated`) registram o
/// caminho do arquivo gerado, preservando o comportamento homologado.
abstract class ContractPdfFilePersistence {
  /// `true` quando o contrato aceita registrar o caminho do PDF exportado.
  static bool allowsFilePathWrite(Contract contract) =>
      contract.isDraft || contract.isGenerated;
}
