import '../models/quote_event_day_time.dart';
import '../models/quote_event_snapshot.dart';
import 'quote_event_revision_policy.dart';

/// Uma diferença atômica entre dois estados do evento.
///
/// [beforeValue] e [afterValue] já vêm serializados (texto) porque é assim que
/// são persistidos em `quote_revision_changes` — e porque o diff precisa
/// comparar valores de tipos diferentes (texto, inteiro, data) de forma
/// uniforme.
class QuoteEventFieldChange {
  const QuoteEventFieldChange({
    required this.fieldName,
    required this.beforeValue,
    required this.afterValue,
  });

  final String fieldName;
  final String? beforeValue;
  final String? afterValue;

  String get label => QuoteEventRevisionPolicy.labelFor(fieldName);
}

/// Comparação pura entre dois snapshots de evento.
///
/// Não conhece aprovação, bloqueio nem persistência: apenas responde "o que
/// mudou". A decisão sobre o que PODE mudar é da
/// [QuoteEventRevisionPolicy].
abstract class QuoteEventSnapshotDiff {
  /// Campos alterados, na ordem canônica de [QuoteEventFieldNames] — ordem
  /// estável para que a lista de registros gerados seja determinística.
  static List<QuoteEventFieldChange> compare({
    required QuoteEventSnapshot current,
    required QuoteEventSnapshot proposed,
  }) {
    final pairs = <String, (String?, String?)>{
      QuoteEventFieldNames.name: (
        _text(current.name),
        _text(proposed.name),
      ),
      QuoteEventFieldNames.type: (
        _text(current.type),
        _text(proposed.type),
      ),
      QuoteEventFieldNames.date: (
        _date(current.date),
        _date(proposed.date),
      ),
      QuoteEventFieldNames.endDate: (
        _date(current.endDate),
        _date(proposed.endDate),
      ),
      QuoteEventFieldNames.startTime: (
        _text(current.startTime),
        _text(proposed.startTime),
      ),
      QuoteEventFieldNames.endTime: (
        _text(current.endTime),
        _text(proposed.endTime),
      ),
      QuoteEventFieldNames.dayTimes: (
        _dayTimes(current.dayTimes),
        _dayTimes(proposed.dayTimes),
      ),
      QuoteEventFieldNames.venueName: (
        _text(current.venueName),
        _text(proposed.venueName),
      ),
      QuoteEventFieldNames.addressSummary: (
        _text(current.addressSummary),
        _text(proposed.addressSummary),
      ),
      QuoteEventFieldNames.guestCount: (
        _int(current.guestCount),
        _int(proposed.guestCount),
      ),
      QuoteEventFieldNames.honoreeName: (
        _text(current.honoreeName),
        _text(proposed.honoreeName),
      ),
    };

    return [
      for (final entry in pairs.entries)
        if (entry.value.$1 != entry.value.$2)
          QuoteEventFieldChange(
            fieldName: entry.key,
            beforeValue: entry.value.$1,
            afterValue: entry.value.$2,
          ),
    ];
  }

  /// Distingue "vazio" de "preenchido com string vazia": um campo apagado
  /// precisa gerar diff contra o valor anterior, então `''` normaliza para
  /// `null` — o mesmo que o formulário e os mappers fazem ao gravar.
  static String? _text(String? value) {
    if (value == null) return null;
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  static String? _int(int? value) => value?.toString();

  static String? _date(DateTime? value) {
    if (value == null) return null;
    final month = value.month.toString().padLeft(2, '0');
    final day = value.day.toString().padLeft(2, '0');
    return '${value.year}-$month-$day';
  }

  /// Serializa os horários por dia numa linha estável: `dia início-fim`,
  /// separados por `;`, ordenados por dia.
  ///
  /// A ordenação é o que torna a comparação insensível à ordem de gravação — o
  /// mesmo conjunto de dias nunca gera diff por ter sido lido em ordem
  /// diferente. `--:--` representa um campo herdado, e lista vazia vira `null`
  /// para que "sem linhas" e "continuo" comparem iguais.
  static String? _dayTimes(List<QuoteEventDayTime> dayTimes) {
    if (dayTimes.isEmpty) return null;

    final entries = [...dayTimes]
      ..sort((a, b) => _date(a.date)!.compareTo(_date(b.date)!));

    return entries
        .map(
          (dayTime) =>
              '${_date(dayTime.date)} ${dayTime.startTime ?? '--:--'}'
              '-${dayTime.endTime ?? '--:--'}',
        )
        .join(';');
  }
}
