/// Nome de arquivo do PDF do contrato.
///
/// Regra única: `contrato_<numero com separadores normalizados>.pdf`.
/// Centralizada para que a pré-visualização, a exportação e o reenvio gerem
/// sempre o MESMO nome de arquivo para o mesmo contrato.
abstract class ContractPdfFilename {
  static String forNumber(String contractNumber) {
    final safe = contractNumber.replaceAll(RegExp(r'[^A-Za-z0-9-]'), '_');
    return 'contrato_$safe.pdf';
  }
}
