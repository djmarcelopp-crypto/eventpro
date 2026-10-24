/// Datas do recibo em português, tanto na tela quanto no PDF.
abstract class FinancialReceiptDateFormatter {
  static const _months = [
    'janeiro',
    'fevereiro',
    'março',
    'abril',
    'maio',
    'junho',
    'julho',
    'agosto',
    'setembro',
    'outubro',
    'novembro',
    'dezembro',
  ];

  /// `23 de outubro de 2026` — forma usada no fecho do documento.
  static String longDate(DateTime date) {
    return '${date.day} de ${_months[date.month - 1]} de ${date.year}';
  }

  /// `23/10/2026`
  static String shortDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '$day/$month/${date.year}';
  }

  /// `23/10/2026 22:31` — data e hora de emissão.
  static String dateTime(DateTime value) {
    final hour = value.hour.toString().padLeft(2, '0');
    final minute = value.minute.toString().padLeft(2, '0');
    return '${shortDate(value)} $hour:$minute';
  }

  static DateTime dateOnly(DateTime value) {
    return DateTime(value.year, value.month, value.day);
  }
}
