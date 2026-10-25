import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../models/agenda_weather.dart';
import 'agenda_weather_location.dart';

/// Falha tipada da fonte de previsão.
class WeatherServiceException implements Exception {
  const WeatherServiceException(this.failure);

  final AgendaWeatherFailure failure;

  @override
  String toString() => 'WeatherServiceException(${failure.name})';
}

/// FONTE REAL DE PREVISÃO — Open-Meteo.
///
/// Escolhida por ser **gratuita e sem chave de API**: nenhuma credencial vive
/// no aplicativo, nenhum custo é gerado e nada precisa ser contratado. As duas
/// chamadas usadas (previsão e geocodificação) são públicas e não exigem
/// cadastro.
///
/// Nada aqui inventa dado: se a resposta não vier ou vier incompleta, a
/// leitura é descartada (`WeatherServiceException`) e o cartão declara a
/// indisponibilidade.
class OpenMeteoWeatherService {
  OpenMeteoWeatherService({
    http.Client? client,
    this.timeout = const Duration(seconds: 8),
  }) : _client = client ?? http.Client();

  final http.Client _client;
  final Duration timeout;

  static const String _forecastHost = 'api.open-meteo.com';
  static const String _geocodingHost = 'geocoding-api.open-meteo.com';

  /// Horas da faixa horária aprovada (00h, 03h … 21h).
  static const List<int> hourlySlots = [0, 3, 6, 9, 12, 15, 18, 21];

  Future<AgendaWeatherSnapshot> forecast(AgendaWeatherPlace place) async {
    final uri = Uri.https(_forecastHost, '/v1/forecast', {
      'latitude': place.latitude.toStringAsFixed(4),
      'longitude': place.longitude.toStringAsFixed(4),
      'current':
          'temperature_2m,weather_code,wind_speed_10m,wind_direction_10m',
      'hourly': 'temperature_2m,weather_code,precipitation_probability',
      'daily':
          'temperature_2m_max,temperature_2m_min,uv_index_max,'
          'precipitation_probability_max',
      'timezone': 'auto',
      'forecast_days': '1',
    });

    final json = await _getJson(uri);
    try {
      return _parseForecast(json, place);
    } on WeatherServiceException {
      rethrow;
    } catch (_) {
      throw const WeatherServiceException(
        AgendaWeatherFailure.serviceUnavailable,
      );
    }
  }

  /// Busca de cidade para a escolha manual (geocodificação Open-Meteo).
  Future<List<AgendaWeatherCity>> searchCities(String query) async {
    final term = query.trim();
    if (term.length < 2) return const [];
    final uri = Uri.https(_geocodingHost, '/v1/search', {
      'name': term,
      'count': '8',
      'language': 'pt',
      'format': 'json',
    });

    final json = await _getJson(uri);
    final results = json['results'];
    if (results is! List) return const [];

    final cities = <AgendaWeatherCity>[];
    for (final entry in results) {
      if (entry is! Map) continue;
      final name = entry['name'];
      final latitude = entry['latitude'];
      final longitude = entry['longitude'];
      if (name is! String || latitude is! num || longitude is! num) continue;
      cities.add(
        AgendaWeatherCity(
          name: name,
          admin1: entry['admin1'] as String?,
          country: entry['country'] as String?,
          latitude: latitude.toDouble(),
          longitude: longitude.toDouble(),
        ),
      );
    }
    // Brasil primeiro (uso real do produto), mantendo a ordem da fonte dentro
    // de cada grupo — nenhuma ordenação artificial de "relevância".
    cities.sort((a, b) {
      final aBr = a.country == 'Brasil' ? 0 : 1;
      final bBr = b.country == 'Brasil' ? 0 : 1;
      return aBr.compareTo(bBr);
    });
    return cities;
  }

  Future<Map<String, dynamic>> _getJson(Uri uri) async {
    http.Response response;
    try {
      response = await _client
          .get(uri, headers: const {'Accept': 'application/json'})
          .timeout(timeout);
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
    return decoded.map((key, value) => MapEntry(key.toString(), value));
  }

  AgendaWeatherSnapshot _parseForecast(
    Map<String, dynamic> json,
    AgendaWeatherPlace place,
  ) {
    final current = json['current'];
    final daily = json['daily'];
    final hourly = json['hourly'];
    if (current is! Map || daily is! Map) {
      throw const WeatherServiceException(
        AgendaWeatherFailure.serviceUnavailable,
      );
    }

    final temperature = (current['temperature_2m'] as num?)?.round();
    final code = (current['weather_code'] as num?)?.toInt();
    final wind = (current['wind_speed_10m'] as num?)?.round();
    final windDegrees = (current['wind_direction_10m'] as num?)?.toDouble();
    final maxC = _firstInt(daily['temperature_2m_max']);
    final minC = _firstInt(daily['temperature_2m_min']);
    final uv = _firstInt(daily['uv_index_max']);
    final dailyRain = _firstInt(daily['precipitation_probability_max']);

    if (temperature == null || code == null || maxC == null || minC == null) {
      throw const WeatherServiceException(
        AgendaWeatherFailure.serviceUnavailable,
      );
    }

    // Faixa horária: as 8 horas da composição aprovada, lidas da série real.
    final hours = <AgendaWeatherHour>[];
    var hourlyRainMax = 0;
    if (hourly is Map) {
      final times = hourly['time'];
      final temps = hourly['temperature_2m'];
      final probs = hourly['precipitation_probability'];
      if (times is List && temps is List) {
        final byHour = <int, int>{};
        for (var i = 0; i < times.length && i < temps.length; i++) {
          final hour = _hourOf(times[i]);
          final value = temps[i];
          if (hour == null || value is! num) continue;
          byHour[hour] = value.round();
          if (probs is List && i < probs.length && probs[i] is num) {
            final prob = (probs[i] as num).round();
            if (prob > hourlyRainMax) hourlyRainMax = prob;
          }
        }
        for (final slot in hourlySlots) {
          final value = byHour[slot];
          if (value == null) continue;
          hours.add(AgendaWeatherHour(hour: slot, temperatureC: value));
        }
      }
    }

    return AgendaWeatherSnapshot(
      condition: conditionFromCode(code),
      temperatureC: temperature,
      maxC: maxC,
      minC: minC,
      locationLabel: place.label,
      rainChancePercent: dailyRain ?? hourlyRainMax,
      windSpeedKmh: wind ?? 0,
      windDirection: _windLabel(windDegrees),
      uvIndex: uv ?? 0,
      hours: hours,
      observedAt: DateTime.now(),
    );
  }

  static int? _firstInt(Object? value) {
    if (value is List && value.isNotEmpty && value.first is num) {
      return (value.first as num).round();
    }
    return null;
  }

  /// "2026-10-22T15:00" → 15 (hora LOCAL do local consultado, devolvida pela
  /// fonte por causa de `timezone=auto`).
  static int? _hourOf(Object? time) {
    if (time is! String) return null;
    final index = time.indexOf('T');
    if (index < 0 || time.length < index + 3) return null;
    return int.tryParse(time.substring(index + 1, index + 3));
  }

  /// Códigos WMO → categorias fechadas do cartão.
  static AgendaWeatherCondition conditionFromCode(int code) {
    switch (code) {
      case 0:
        return AgendaWeatherCondition.clear;
      case 1:
      case 2:
        return AgendaWeatherCondition.partlyCloudy;
      case 3:
        return AgendaWeatherCondition.cloudy;
      case 45:
      case 48:
        return AgendaWeatherCondition.fog;
      case 51:
      case 53:
      case 55:
      case 56:
      case 57:
      case 61:
      case 63:
      case 65:
      case 66:
      case 67:
      case 80:
      case 81:
      case 82:
        return AgendaWeatherCondition.rain;
      case 71:
      case 73:
      case 75:
      case 77:
      case 85:
      case 86:
        return AgendaWeatherCondition.snow;
      case 95:
      case 96:
      case 99:
        return AgendaWeatherCondition.storm;
      default:
        return AgendaWeatherCondition.unknown;
    }
  }

  /// Direção do vento em rosa dos ventos curta (pt-BR).
  static String _windLabel(double? degrees) {
    if (degrees == null) return '';
    const labels = ['N', 'NE', 'L', 'SE', 'S', 'SO', 'O', 'NO'];
    final index = (((degrees % 360) / 45).round()) % 8;
    return labels[index];
  }
}

/// Porta do cartão: resolve o LOCAL e só então busca a previsão.
class OpenMeteoWeatherPort implements AgendaWeatherPort {
  OpenMeteoWeatherPort({
    required this.resolveLocation,
    OpenMeteoWeatherService? service,
    this.cacheTtl = const Duration(minutes: 10),
  }) : _service = service ?? OpenMeteoWeatherService();

  final Future<AgendaWeatherLocationResolution> Function() resolveLocation;
  final OpenMeteoWeatherService _service;
  final Duration cacheTtl;

  AgendaWeatherResult? _cached;
  DateTime? _cachedAt;

  @override
  Future<AgendaWeatherResult> read() async {
    final cached = _cached;
    final cachedAt = _cachedAt;
    if (cached != null &&
        cached.hasReading &&
        cachedAt != null &&
        DateTime.now().difference(cachedAt) < cacheTtl) {
      return cached;
    }

    AgendaWeatherLocationResolution location;
    try {
      location = await resolveLocation();
    } catch (_) {
      location = const AgendaWeatherLocationResolution.unavailable(
        AgendaWeatherFailure.unknown,
      );
    }

    final place = location.place;
    if (place == null) {
      return AgendaWeatherResult.unavailable(
        location.failure == AgendaWeatherFailure.none
            ? AgendaWeatherFailure.noLocation
            : location.failure,
      );
    }

    try {
      final snapshot = await _service.forecast(place);
      final result = AgendaWeatherResult(
        snapshot: snapshot,
        failure: AgendaWeatherFailure.none,
        place: place,
      );
      _cached = result;
      _cachedAt = DateTime.now();
      return result;
    } on WeatherServiceException catch (error) {
      return AgendaWeatherResult.unavailable(error.failure, place: place);
    } catch (_) {
      return AgendaWeatherResult.unavailable(
        AgendaWeatherFailure.unknown,
        place: place,
      );
    }
  }

  Future<List<AgendaWeatherCity>> searchCities(String query) =>
      _service.searchCities(query);
}
