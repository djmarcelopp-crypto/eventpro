import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../models/agenda_weather.dart';
import 'open_meteo_weather_service.dart';

/// Previsão POR DIA para a conversa do DJ PRO AI.
///
/// A Agenda mostra o retrato de HOJE (uma linha do tempo de 8 horas). Uma
/// pergunta falada, porém, quase sempre é sobre outro dia — "vai chover
/// amanhã?", "e no sábado?", "e à noite?". Este serviço lê a mesma fonte
/// pública (Open-Meteo, sem chave) com `forecast_days`, e devolve um registro
/// por dia, com o recorte da noite (18h–23h) separado — que é o que decide se
/// um evento externo corre risco.
///
/// É somente leitura e nunca inventa: sem local resolvido ou sem resposta da
/// fonte, a exceção diz a causa e o assistente admite que não conseguiu ver.
class OpenMeteoDailyForecastService {
  OpenMeteoDailyForecastService({
    http.Client? client,
    this.timeout = const Duration(seconds: 8),
  }) : _client = client ?? http.Client();

  final http.Client _client;
  final Duration timeout;

  static const String _host = 'api.open-meteo.com';

  /// Horas que compõem a "noite" de um evento (18h às 23h).
  static const List<int> eveningHours = [18, 19, 20, 21, 22, 23];

  Future<List<AgendaWeatherDayForecast>> forecast(
    AgendaWeatherPlace place, {
    int days = 4,
  }) async {
    final uri = Uri.https(_host, '/v1/forecast', {
      'latitude': place.latitude.toStringAsFixed(4),
      'longitude': place.longitude.toStringAsFixed(4),
      'daily':
          'weather_code,temperature_2m_max,temperature_2m_min,'
          'precipitation_probability_max',
      'hourly': 'temperature_2m,precipitation_probability',
      'timezone': 'auto',
      'forecast_days': '$days',
    });

    late final http.Response response;
    try {
      response = await _client.get(uri).timeout(timeout);
    } on TimeoutException {
      throw const WeatherServiceException(AgendaWeatherFailure.network);
    } on SocketException {
      throw const WeatherServiceException(AgendaWeatherFailure.network);
    } on http.ClientException {
      throw const WeatherServiceException(AgendaWeatherFailure.network);
    }
    if (response.statusCode != 200) {
      throw const WeatherServiceException(
        AgendaWeatherFailure.serviceUnavailable,
      );
    }

    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (decoded is! Map) {
      throw const WeatherServiceException(
        AgendaWeatherFailure.serviceUnavailable,
      );
    }
    return _parse(decoded.cast<String, dynamic>(), place);
  }

  List<AgendaWeatherDayForecast> _parse(
    Map<String, dynamic> json,
    AgendaWeatherPlace place,
  ) {
    final daily = json['daily'];
    if (daily is! Map) {
      throw const WeatherServiceException(
        AgendaWeatherFailure.serviceUnavailable,
      );
    }
    final dates = daily['time'];
    final codes = daily['weather_code'];
    final maxes = daily['temperature_2m_max'];
    final mins = daily['temperature_2m_min'];
    final rains = daily['precipitation_probability_max'];
    if (dates is! List || maxes is! List || mins is! List) {
      throw const WeatherServiceException(
        AgendaWeatherFailure.serviceUnavailable,
      );
    }

    final hourlyByDay = _hourlyByDay(json['hourly']);

    final result = <AgendaWeatherDayForecast>[];
    for (var i = 0; i < dates.length; i++) {
      final date = DateTime.tryParse(dates[i].toString());
      if (date == null) continue;
      final maxC = _intAt(maxes, i);
      final minC = _intAt(mins, i);
      if (maxC == null || minC == null) continue;
      final code = _intAt(codes, i) ?? 0;
      final rain = _intAt(rains, i);
      final evening = hourlyByDay[_dayKey(date)] ?? const <_HourReading>[];
      result.add(
        AgendaWeatherDayForecast(
          date: DateTime(date.year, date.month, date.day),
          condition: OpenMeteoWeatherService.conditionFromCode(code),
          maxC: maxC,
          minC: minC,
          rainChancePercent: rain ?? _maxRain(evening),
          eveningRainChancePercent: _maxRain(evening),
          eveningMinC: _minTemp(evening),
          eveningMaxC: _maxTemp(evening),
          eveningHoursRead: evening.length,
          locationLabel: place.label,
        ),
      );
    }
    if (result.isEmpty) {
      throw const WeatherServiceException(
        AgendaWeatherFailure.serviceUnavailable,
      );
    }
    return result;
  }

  Map<String, List<_HourReading>> _hourlyByDay(Object? hourly) {
    final byDay = <String, List<_HourReading>>{};
    if (hourly is! Map) return byDay;
    final times = hourly['time'];
    final temps = hourly['temperature_2m'];
    final rains = hourly['precipitation_probability'];
    if (times is! List) return byDay;
    for (var i = 0; i < times.length; i++) {
      final parsed = DateTime.tryParse(times[i].toString());
      if (parsed == null) continue;
      if (!eveningHours.contains(parsed.hour)) continue;
      final temp = temps is List ? _intAt(temps, i) : null;
      final rain = rains is List ? _intAt(rains, i) : null;
      if (temp == null && rain == null) continue;
      byDay
          .putIfAbsent(_dayKey(parsed), () => <_HourReading>[])
          .add(_HourReading(temperatureC: temp, rainChancePercent: rain));
    }
    return byDay;
  }

  static String _dayKey(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  static int? _intAt(List<dynamic> values, int index) {
    if (index < 0 || index >= values.length) return null;
    final value = values[index];
    return value is num ? value.round() : null;
  }

  static int _maxRain(List<_HourReading> readings) {
    var max = 0;
    for (final reading in readings) {
      final value = reading.rainChancePercent;
      if (value != null && value > max) max = value;
    }
    return max;
  }

  static int? _minTemp(List<_HourReading> readings) {
    int? min;
    for (final reading in readings) {
      final value = reading.temperatureC;
      if (value == null) continue;
      if (min == null || value < min) min = value;
    }
    return min;
  }

  static int? _maxTemp(List<_HourReading> readings) {
    int? max;
    for (final reading in readings) {
      final value = reading.temperatureC;
      if (value == null) continue;
      if (max == null || value > max) max = value;
    }
    return max;
  }
}

/// Leitura horária mínima usada no recorte da noite.
class _HourReading {
  const _HourReading({this.temperatureC, this.rainChancePercent});

  final int? temperatureC;
  final int? rainChancePercent;
}

/// Previsão de UM dia, pronta para virar resposta.
class AgendaWeatherDayForecast {
  const AgendaWeatherDayForecast({
    required this.date,
    required this.condition,
    required this.maxC,
    required this.minC,
    required this.rainChancePercent,
    required this.eveningRainChancePercent,
    required this.eveningMinC,
    required this.eveningMaxC,
    required this.eveningHoursRead,
    required this.locationLabel,
  });

  /// Dia local da previsão (hora zerada).
  final DateTime date;
  final AgendaWeatherCondition condition;
  final int maxC;
  final int minC;

  /// Maior chance de chuva do dia (%).
  final int rainChancePercent;

  /// Maior chance de chuva entre 18h e 23h (%).
  final int eveningRainChancePercent;

  /// Faixa de temperatura da noite. Nulos quando a fonte não devolveu horas
  /// noturnas — nesse caso nada é estimado.
  final int? eveningMinC;
  final int? eveningMaxC;

  /// Quantas horas da noite a fonte realmente devolveu.
  final int eveningHoursRead;

  final String locationLabel;

  bool get hasEvening => eveningHoursRead > 0;
}
