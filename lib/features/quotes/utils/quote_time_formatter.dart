abstract class QuoteTimeFormatter {
  static String format(TimeOfDayValue time) {
    final hour = time.hour.toString().padLeft(2, '0');
    final minute = time.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  static String? formatOptional(TimeOfDayValue? time) {
    if (time == null) {
      return null;
    }
    return format(time);
  }

  /// Lê `HH:mm` de um campo de formulário. Devolve `null` quando vazio ou
  /// malformado — nunca lança.
  ///
  /// É deliberadamente **leniente** com a faixa: quem digita é o próprio
  /// formulário (o texto sempre vem de [format]), então validar faixa aqui não
  /// protegeria nada. A validação estrita de `HH:mm` de dado PERSISTIDO mora em
  /// `EventDaySpanBuilder.parseTime`, que rejeita `25:00` e precisa rejeitar —
  /// são públicos diferentes, e misturá-los faria o motor aceitar horário
  /// inválido.
  static TimeOfDayValue? parse(String? text) {
    if (text == null) {
      return null;
    }
    final trimmed = text.trim();
    if (trimmed.isEmpty) {
      return null;
    }

    final parts = trimmed.split(':');
    if (parts.length != 2) {
      return null;
    }

    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    if (hour == null || minute == null) {
      return null;
    }

    return TimeOfDayValue(hour: hour, minute: minute);
  }
}

class TimeOfDayValue {
  const TimeOfDayValue({required this.hour, required this.minute});

  final int hour;
  final int minute;
}
