import '../models/agenda_occupancy.dart';
import '../models/agenda_month_day.dart';

/// Builds the pure grid of days for a monthly calendar. Handles the grid
/// alignment (weekday offset), month boundaries and conflict detection.
/// No Flutter, no Riverpod — fully unit-testable.
abstract class AgendaCalendarBuilder {
  /// Number of cells shown: up to 6 full weeks (42) always, so the grid size
  /// is stable across months.
  static const int gridSize = 42;

  /// Ordem OFICIAL da semana no OPPER PRO (padrão pt-BR, igual ao celular):
  /// DOMINGO → SEGUNDA → TERÇA → QUARTA → QUINTA → SEXTA → SÁBADO.
  static const List<String> weekDayLabels = [
    'Dom',
    'Seg',
    'Ter',
    'Qua',
    'Qui',
    'Sex',
    'Sáb',
  ];

  /// Rótulos longos na MESMA ordem (índice 0 = Domingo).
  static const List<String> weekDayLongLabels = [
    'Domingo',
    'Segunda-feira',
    'Terça-feira',
    'Quarta-feira',
    'Quinta-feira',
    'Sexta-feira',
    'Sábado',
  ];

  /// Primeiro dia da semana oficial do OPPER PRO. Fonte ÚNICA: os widgets da
  /// Agenda consomem esta constante em vez de duplicarem a matemática.
  static const int weekStartDay = DateTime.sunday;

  /// Meses abreviados (pt-BR) para rótulos COMPACTOS de dia, na mesma fonte
  /// única — usados pelo bloco PRÓXIMOS EVENTOS, que lista vários dias.
  static const List<String> monthShortLabels = [
    'jan',
    'fev',
    'mar',
    'abr',
    'mai',
    'jun',
    'jul',
    'ago',
    'set',
    'out',
    'nov',
    'dez',
  ];

  /// Rótulo curto e legível de um dia (ex.: `Seg, 28 de set`), na ordem
  /// oficial Dom→Sáb e na fonte única dos rótulos.
  static String shortDateLabel(DateTime date) {
    final weekDay = weekDayLabels[date.weekday % 7];
    final month = monthShortLabels[date.month - 1];
    return '$weekDay, ${date.day} de $month';
  }

  /// Coluna (0..6) de [date] na grade DOMINGO-first.
  static int weekColumnOf(DateTime date) => date.weekday % 7;

  /// Primeira célula da grade do mês de [month] (DOMINGO-first).
  static DateTime gridStartFor(DateTime month) {
    final first = DateTime(month.year, month.month);
    return first.subtract(Duration(days: weekColumnOf(first)));
  }

  /// Total de células (múltiplo de 7) do mês de [month], DOMINGO-first.
  static int gridLengthFor(DateTime month) {
    final first = DateTime(month.year, month.month);
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    return ((weekColumnOf(first) + daysInMonth + 6) ~/ 7) * 7;
  }

  /// Builds all [gridSize] cells for the month that contains [reference].
  ///
  /// [firstDayOfWeek] uses `DateTime.weekday` numbering (1 = Monday, ...
  /// 7 = Sunday). Defaults to Sunday (7), a common calendar start for
  /// Brazilian event planning.
  ///
  /// Each cell lists every occupancy that **covers** that day — see
  /// [_indexOccupanciesByCivilDate] — so a multi-day event shows up on all the
  /// days of its range, exactly as the day panel and the availability
  /// resolvers already treat it.
  static List<AgendaMonthDay> buildForMonth({
    required DateTime reference,
    required List<AgendaOccupancy> occupancies,
    int firstDayOfWeek = weekStartDay,
  }) {
    final month = DateTime(reference.year, reference.month);

    final leadingOffset = _leadingOffset(month.weekday, firstDayOfWeek);
    final firstCell = DateTime(
      month.year,
      month.month,
      1,
    ).subtract(Duration(days: leadingOffset));

    // As [gridSize] datas da grade, geradas antes da indexação para que o
    // agrupamento por dia seja filtrado exatamente sobre a janela visível.
    final days = List<DateTime>.generate(
      gridSize,
      (index) => DateTime(
        firstCell.year,
        firstCell.month,
        firstCell.day + index,
      ),
      growable: false,
    );

    final byCivilDate = _indexOccupanciesByCivilDate(occupancies, days);

    return [
      for (final date in days)
        _buildDay(
          date: date,
          month: month,
          occupancies: byCivilDate[_civilDateKeyOf(date)] ?? const [],
        ),
    ];
  }

  static AgendaMonthDay _buildDay({
    required DateTime date,
    required DateTime month,
    required List<AgendaOccupancy> occupancies,
  }) {
    final isInMonth = date.month == month.month;
    return AgendaMonthDay(
      date: date,
      isInMonth: isInMonth,
      occupancies: occupancies,
      hasConflict: isInMonth && _hasOverlap(occupancies),
    );
  }

  /// Groups occupancies by the civil day they **cover**, restricted to the
  /// visible [days] window (year/month/day only, time ignored) using a
  /// fixed-width key, so days of adjacent months never collide in the grid.
  ///
  /// An occupancy is registered on every day its interval `[start, end)`
  /// reaches — not only on its start day. A multi-day event (07/11 10:00 →
  /// 08/11 16:00) therefore appears on the 7th **and** the 8th, and an
  /// overnight event (22:00 → 02:00) appears on both days too: the civil day
  /// the operator sees is every day the commitment occupies.
  ///
  /// The predicate is the SAME half-open rule the day panel uses
  /// (`start < dayEnd && end > dayStart`), so the monthly grid and the day
  /// panel can never disagree about which days a commitment occupies. Two
  /// consequences of the rule are intentional: an occupancy ending exactly at
  /// midnight does **not** mark the following day, and one whose end is not
  /// after its start marks no day at all (degenerate data).
  ///
  /// Filtering per visible day — instead of iterating every day a span covers —
  /// also bounds the work to `gridSize × occupancies`, so a corrupt span (an
  /// end date in a far future year) can never turn this into an unbounded loop.
  static Map<String, List<AgendaOccupancy>> _indexOccupanciesByCivilDate(
    List<AgendaOccupancy> occupancies,
    List<DateTime> days,
  ) {
    final byDate = <String, List<AgendaOccupancy>>{};

    for (final day in days) {
      final dayEnd = day.add(const Duration(days: 1));
      for (final occupancy in occupancies) {
        final coversDay =
            occupancy.start.isBefore(dayEnd) && occupancy.end.isAfter(day);
        if (!coversDay) {
          continue;
        }
        byDate
            .putIfAbsent(_civilDateKeyOf(day), () => <AgendaOccupancy>[])
            .add(occupancy);
      }
    }

    return byDate;
  }

  static String _civilDateKeyOf(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  /// Number of leading cells so that the first day lands in the correct
  /// column for the chosen week start.
  static int _leadingOffset(int firstWeekday, int firstDayOfWeek) {
    final diff = firstWeekday - firstDayOfWeek;
    if (diff >= 0) {
      return diff;
    }
    // Wrap around the week (e.g. a month that starts on Monday when the
    // week begins on Sunday gives an offset of 1).
    return diff + 7;
  }

  /// True when at least two occupancies overlap using the half-open rule
  /// (the same rule already used by `AgendaOverlapChecker`).
  static bool _hasOverlap(List<AgendaOccupancy> occurrences) {
    for (var i = 0; i < occurrences.length; i++) {
      for (var j = i + 1; j < occurrences.length; j++) {
        final a = occurrences[i];
        final b = occurrences[j];
        final overlaps = a.start.isBefore(b.end) && b.start.isBefore(a.end);
        if (overlaps) {
          return true;
        }
      }
    }
    return false;
  }
}
