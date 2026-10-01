abstract class QuoteDateFormatter {
  static const _monthNames = [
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

  static String format(DateTime date) {
    final normalized = DateTime(date.year, date.month, date.day);
    final day = normalized.day.toString().padLeft(2, '0');
    final month = _monthNames[normalized.month - 1];
    return '$day/$month/${normalized.year}';
  }

  /// Duas datas no mesmo dia civil (ano/mês/dia). A hora é irrelevante aqui:
  /// os snapshots guardam apenas datas civis.
  static bool isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  /// Datas do evento como **uma faixa** quando [end] cai em dia diferente de
  /// [start]; caso contrário, exatamente o mesmo texto de [format] para
  /// [start].
  ///
  /// A condição de igualdade é o que preserva o comportamento de eventos de um
  /// único dia: `end` nulo (todo orçamento anterior à v34) ou igual a `start`
  /// produz a data única de sempre, sem faixa e sem repetição.
  static String formatRange(DateTime start, DateTime? end) {
    if (end == null || isSameDay(start, end)) {
      return format(start);
    }
    return '${format(start)} a ${format(end)}';
  }

  static DateTime dateOnly(DateTime date) {
    return DateTime(date.year, date.month, date.day);
  }

  /// `DD/MM` — forma CURTA, para rótulo de linha onde o ano já está no contexto
  /// (cabeçalho do orçamento, faixa do evento). Um congresso de 15 dias viraria
  /// ruído se cada linha repetisse o ano.
  static String formatShort(DateTime date) {
    final normalized = DateTime(date.year, date.month, date.day);
    final day = normalized.day.toString().padLeft(2, '0');
    final month = normalized.month.toString().padLeft(2, '0');
    return '$day/$month';
  }

  /// Chave civil estável (`YYYY-MM-DD`) de [date].
  ///
  /// É a identidade de um dia para quem precisa **indexá-lo** — uma ocupação da
  /// agenda, uma linha de horário por dia. Um `DateTime` não serve como chave:
  /// duas instâncias do mesmo dia civil podem carregar horas ou `isUtc`
  /// diferentes e simplesmente não serem iguais entre si.
  static String dayKey(DateTime date) {
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '${date.year}-$month-$day';
  }

  static DateTime addDays(DateTime date, int days) {
    final normalized = dateOnly(date);
    return DateTime(normalized.year, normalized.month, normalized.day + days);
  }
}
