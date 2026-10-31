import '../../domain/agent_core/agent_core.dart';
import '../../../agenda/models/agenda_weather.dart';
import '../../../agenda/services/weather/open_meteo_daily_forecast.dart';
import '../../../agenda/services/weather/open_meteo_weather_service.dart';

/// PREVISÃO DO TEMPO como ferramenta de LEITURA do DJ PRO AI.
///
/// A Agenda já tem um cartão de clima alimentado pelo Open-Meteo (fonte
/// pública, sem chave). O que faltava era a conversa conseguir PERGUNTAR por
/// outro dia — "vai chover amanhã?", "e no sábado à noite?" — em vez de só
/// mostrar o retrato de hoje. Esta ferramenta reusa a mesma fonte e o mesmo
/// local já resolvido pela Agenda (cidade da empresa, cidade escolhida ou
/// localização do aparelho); ela não tem local próprio e não geocodifica nada.
///
/// Somente leitura: nenhum estado do ERP é tocado. Quando não há local ou a
/// fonte não responde, devolve falha — o modelo então diz que não conseguiu
/// ver, nunca inventa temperatura nem chuva.
class WeatherAgentTool implements AgentToolHandler {
  WeatherAgentTool({
    required this.service,
    required this.resolvePlace,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  /// Fonte de previsão (Open-Meteo) — injetada para poder ser substituída em
  /// teste sem tocar na rede.
  final OpenMeteoDailyForecastService service;

  /// De onde vem o LOCAL: o mesmo resolvedor da Agenda. Nulo = sem cidade e
  /// sem permissão, e aí nada é lido.
  final Future<AgendaWeatherPlace?> Function() resolvePlace;

  final DateTime Function() _clock;

  @override
  String get name => 'consult_weather';

  @override
  AgentToolKind get kind => AgentToolKind.read;

  @override
  Future<AgentToolResult> handle(
    AgentToolCall call,
    AgentToolContext context,
  ) async {
    final today = _dateOnly(_clock());
    final dayArg = (call.stringArg('day') ?? 'hoje').trim();
    final target = _resolveDay(dayArg, today);
    if (target == null) {
      return AgentToolResult.failure(
        callId: call.id,
        name: name,
        error: 'weather_invalid_day',
      );
    }
    final offset = target.difference(today).inDays;
    if (offset < 0 || offset > 6) {
      return AgentToolResult.failure(
        callId: call.id,
        name: name,
        error: 'weather_day_out_of_range',
      );
    }

    final place = await resolvePlace();
    if (place == null) {
      return AgentToolResult.failure(
        callId: call.id,
        name: name,
        error: 'weather_location_unavailable',
      );
    }

    late final List<AgendaWeatherDayForecast> days;
    try {
      days = await service.forecast(place, days: 4);
    } on WeatherServiceException catch (error) {
      return AgentToolResult.failure(
        callId: call.id,
        name: name,
        error: 'weather_${error.failure.name}',
      );
    } catch (_) {
      return AgentToolResult.failure(
        callId: call.id,
        name: name,
        error: 'weather_unavailable',
      );
    }
    if (days.isEmpty) {
      return AgentToolResult.failure(
        callId: call.id,
        name: name,
        error: 'weather_unavailable',
      );
    }

    final day = _pickDay(days, target);
    if (day == null) {
      return AgentToolResult.failure(
        callId: call.id,
        name: name,
        error: 'weather_day_unavailable',
      );
    }

    final period = (call.stringArg('period') ?? 'dia').trim().toLowerCase();
    return AgentToolResult(
      callId: call.id,
      name: name,
      ok: true,
      data: {
        'source': 'open-meteo',
        'location': day.locationLabel,
        'date': _iso(day.date),
        'dayOffset': offset,
        'dayLabel': _dayLabel(offset),
        'condition': day.condition.label,
        'minC': day.minC,
        'maxC': day.maxC,
        'rainChancePercent': day.rainChancePercent,
        if (day.hasEvening)
          'evening': {
            'fromHour': OpenMeteoDailyForecastService.eveningHours.first,
            'toHour': OpenMeteoDailyForecastService.eveningHours.last,
            'rainChancePercent': day.eveningRainChancePercent,
            if (day.eveningMinC != null) 'minC': day.eveningMinC,
            if (day.eveningMaxC != null) 'maxC': day.eveningMaxC,
          },
        'requestedPeriod': period,
      },
    );
  }

  /// "hoje", "amanhã", "depois de amanhã", um dia da semana ("sábado") ou uma
  /// data ISO. Um dia da semana aponta para a PRÓXIMA ocorrência, contando
  /// hoje — que é como as pessoas falam.
  static DateTime? _resolveDay(String raw, DateTime today) {
    final text = _fold(raw.replaceAll('?', '').trim());
    if (text.isEmpty || text == 'hoje' || text == 'agora') return today;
    if (text == 'amanha' || text == 'amanhã') {
      return today.add(const Duration(days: 1));
    }
    if (text == 'depois de amanha' || text == 'depois de amanhã') {
      return today.add(const Duration(days: 2));
    }
    final iso = DateTime.tryParse(raw.trim());
    if (iso != null) return _dateOnly(iso);
    const weekdays = {
      'segunda': DateTime.monday,
      'terca': DateTime.tuesday,
      'quarta': DateTime.wednesday,
      'quinta': DateTime.thursday,
      'sexta': DateTime.friday,
      'sabado': DateTime.saturday,
      'domingo': DateTime.sunday,
    };
    for (final entry in weekdays.entries) {
      if (text == entry.key || text == '${entry.key}-feira') {
        final delta = (entry.value - today.weekday) % 7;
        return today.add(Duration(days: delta));
      }
    }
    return null;
  }

  static AgendaWeatherDayForecast? _pickDay(
    List<AgendaWeatherDayForecast> days,
    DateTime target,
  ) {
    for (final day in days) {
      if (day.date.year == target.year &&
          day.date.month == target.month &&
          day.date.day == target.day) {
        return day;
      }
    }
    return null;
  }

  static String _dayLabel(int offset) => switch (offset) {
    0 => 'hoje',
    1 => 'amanhã',
    2 => 'depois de amanhã',
    _ => 'em $offset dias',
  };

  static DateTime _dateOnly(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  static String _iso(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-'
      '${value.month.toString().padLeft(2, '0')}-'
      '${value.day.toString().padLeft(2, '0')}';

  /// Minúsculas e sem acento, para comparar o que a pessoa falou.
  static String _fold(String value) {
    const from = 'áàâãäéèêëíìîïóòôõöúùûüçÁÀÂÃÄÉÈÊËÍÌÎÏÓÒÔÕÖÚÙÛÜÇ';
    const to = 'aaaaaeeeeiiiiooooouuuucAAAAAEEEEIIIIOOOOOUUUUC';
    final buffer = StringBuffer();
    for (final unit in value.trim().toLowerCase().runes) {
      final char = String.fromCharCode(unit);
      final index = from.indexOf(char);
      buffer.write(index >= 0 ? to[index] : char);
    }
    return buffer.toString();
  }
}
