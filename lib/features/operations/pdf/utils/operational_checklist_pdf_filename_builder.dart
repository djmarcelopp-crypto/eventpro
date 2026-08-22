/// Nome profissional do arquivo do checklist operacional, no formato
/// `CHECKLIST_LOT-2026-0001.pdf`, com caracteres inválidos sanitizados.
abstract class OperationalChecklistPdfFilenameBuilder {
  static const prefix = 'CHECKLIST_';
  static const extension = '.pdf';

  /// Caracteres inválidos (ou problemáticos) em nome de arquivo.
  static final _invalidCharacters = RegExp(r'[\\/:*?"<>|]');

  static String build(String lotNumber) {
    final cleaned = lotNumber
        .trim()
        .replaceAll(_invalidCharacters, ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    final token = cleaned.isEmpty ? 'LOTE' : cleaned;
    return '$prefix$token$extension';
  }
}
