/// Formatadores de apresentação para o PDF do contrato (valores, datas,
/// documentos e contatos). Independente dos formatadores dos orçamentos.
abstract class ContractPdfFormatter {
  static String money(int cents) {
    final reais = cents.abs() / 100;
    final signal = cents < 0 ? '-' : '';
    final parts = reais.toStringAsFixed(2).split('.');
    final integer = parts[0].replaceAllMapped(
      RegExp(r'(\d)(?=(\d{3})+$)'),
      (match) => '${match[1]}.',
    );
    return '${signal}R\$ $integer,${parts[1]}';
  }

  static String date(DateTime? date) {
    if (date == null) return '';
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '$day/$month/${date.year}';
  }

  /// Datas do evento como faixa (`07/11/2026 a 08/11/2026`) quando o evento
  /// termina em dia diferente do inicial.
  ///
  /// [end] nulo — o estado de toda fotografia congelada antes da v34 — ou igual
  /// a [start] devolve a data única de sempre, mantendo o PDF histórico
  /// inalterado.
  static String dateRange(DateTime? start, DateTime? end) {
    if (start == null) return '';
    if (end == null || _sameDay(start, end)) return date(start);
    return '${date(start)} a ${date(end)}';
  }

  static bool _sameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  static String document(String? digits) {
    if (digits == null || digits.isEmpty) return '';
    if (digits.length == 11) {
      return '${digits.substring(0, 3)}.${digits.substring(3, 6)}.'
          '${digits.substring(6, 9)}-${digits.substring(9)}';
    }
    if (digits.length == 14) {
      return '${digits.substring(0, 2)}.${digits.substring(2, 5)}.'
          '${digits.substring(5, 8)}/${digits.substring(8, 12)}-'
          '${digits.substring(12)}';
    }
    return digits;
  }

  static String phone(String? digits) {
    if (digits == null || digits.isEmpty) return '';
    if (digits.length == 11) {
      return '(${digits.substring(0, 2)}) '
          '${digits.substring(2, 7)}-${digits.substring(7)}';
    }
    if (digits.length == 10) {
      return '(${digits.substring(0, 2)}) '
          '${digits.substring(2, 6)}-${digits.substring(6)}';
    }
    return digits;
  }

  static String quantity(double quantity) {
    if (quantity == quantity.roundToDouble()) {
      return quantity.toInt().toString();
    }
    return quantity.toStringAsFixed(2).replaceAll('.', ',');
  }
}
