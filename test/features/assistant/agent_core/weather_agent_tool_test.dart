import 'dart:convert';

import 'package:eventpro/features/agenda/models/agenda_weather.dart';
import 'package:eventpro/features/agenda/services/weather/open_meteo_daily_forecast.dart';
import 'package:eventpro/features/assistant/domain/agent_core/agent_core.dart';
import 'package:eventpro/features/assistant/services/agent_core/weather_agent_tool.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _place = AgendaWeatherPlace(
  latitude: -20.44,
  longitude: -54.64,
  label: 'Campo Grande, MS',
  source: AgendaWeatherPlaceSource.company,
);

/// Serviço com resposta fixa: nenhum teste toca a rede.
class _FixedForecastService extends OpenMeteoDailyForecastService {
  _FixedForecastService(this.days);

  final List<AgendaWeatherDayForecast> days;

  @override
  Future<List<AgendaWeatherDayForecast>> forecast(
    AgendaWeatherPlace place, {
    int days = 4,
  }) async => this.days;
}

AgendaWeatherDayForecast _day(
  DateTime date, {
  int maxC = 30,
  int minC = 20,
  int rain = 10,
  int eveningRain = 80,
  AgendaWeatherCondition condition = AgendaWeatherCondition.rain,
}) => AgendaWeatherDayForecast(
  date: date,
  condition: condition,
  maxC: maxC,
  minC: minC,
  rainChancePercent: rain,
  eveningRainChancePercent: eveningRain,
  eveningMinC: 19,
  eveningMaxC: 24,
  eveningHoursRead: 6,
  locationLabel: 'Campo Grande, MS',
);

void main() {
  final today = DateTime(2026, 10, 30);

  group('OpenMeteoDailyForecastService', () {
    test('lê um registro por dia, com o recorte da noite', () async {
      final payload = {
        'daily': {
          'time': ['2026-10-30', '2026-10-31'],
          'weather_code': [61, 0],
          'temperature_2m_max': [27.4, 31.6],
          'temperature_2m_min': [18.2, 20.9],
          'precipitation_probability_max': [90, 5],
        },
        'hourly': {
          'time': [
            '2026-10-30T18:00',
            '2026-10-30T19:00',
            '2026-10-31T18:00',
            '2026-10-31T12:00',
          ],
          'temperature_2m': [21.0, 20.0, 26.0, 31.0],
          'precipitation_probability': [85, 70, 0, 0],
        },
      };
      final service = OpenMeteoDailyForecastService(
        client: MockClient(
          (_) async => http.Response(
            jsonEncode(payload),
            200,
            headers: {'content-type': 'application/json'},
          ),
        ),
      );

      final days = await service.forecast(_place);

      expect(days, hasLength(2));
      expect(days.first.date, DateTime(2026, 10, 30));
      expect(days.first.maxC, 27);
      expect(days.first.minC, 18);
      expect(days.first.rainChancePercent, 90);
      expect(days.first.eveningRainChancePercent, 85);
      expect(days.first.eveningMaxC, 21);
      expect(days.first.eveningMinC, 20);
      expect(days.first.condition, AgendaWeatherCondition.rain);
      expect(days.last.condition, AgendaWeatherCondition.clear);
      // Meio-dia não entra no recorte da noite.
      expect(days.last.eveningMaxC, 26);
    });

    test('resposta sem daily é falha, nunca previsão inventada', () async {
      final service = OpenMeteoDailyForecastService(
        client: MockClient((_) async => http.Response('{}', 200)),
      );

      await expectLater(
        service.forecast(_place),
        throwsA(isA<Exception>()),
      );
    });
  });

  group('WeatherAgentTool', () {
    test('amanhã à noite devolve o recorte da noite', () async {
      final tool = WeatherAgentTool(
        service: _FixedForecastService([
          _day(today, rain: 20, eveningRain: 30),
          _day(today.add(const Duration(days: 1)), rain: 95, eveningRain: 88),
        ]),
        resolvePlace: () async => _place,
        clock: () => DateTime(2026, 10, 30, 9),
      );

      final result = await tool.handle(
        const AgentToolCall(
          id: 'c1',
          name: 'consult_weather',
          arguments: {'day': 'amanhã', 'period': 'noite'},
        ),
        AgentToolContext(session: AgentSession(), userText: 'e à noite?'),
      );

      expect(result.ok, isTrue);
      final data = result.data! as Map<String, Object?>;
      expect(data['date'], '2026-10-31');
      expect(data['dayOffset'], 1);
      expect(data['dayLabel'], 'amanhã');
      expect(data['location'], 'Campo Grande, MS');
      expect(data['rainChancePercent'], 95);
      final evening = data['evening']! as Map<String, Object?>;
      expect(evening['rainChancePercent'], 88);
      expect(evening['fromHour'], 18);
      expect(evening['toHour'], 23);
      expect(data['requestedPeriod'], 'noite');
    });

    test('sábado aponta para a próxima ocorrência', () async {
      final tool = WeatherAgentTool(
        service: _FixedForecastService([
          _day(today),
          _day(today.add(const Duration(days: 1))),
          _day(today.add(const Duration(days: 2))),
        ]),
        resolvePlace: () async => _place,
        clock: () => DateTime(2026, 10, 30, 9),
      );

      final result = await tool.handle(
        const AgentToolCall(
          id: 'c1',
          name: 'consult_weather',
          arguments: {'day': 'sábado'},
        ),
        AgentToolContext(session: AgentSession(), userText: 'e sábado?'),
      );

      expect(result.ok, isTrue);
      final data = result.data! as Map<String, Object?>;
      expect(data['date'], '2026-10-31');
    });

    test('sem local resolvido falha em vez de supor uma cidade', () async {
      final tool = WeatherAgentTool(
        service: _FixedForecastService([_day(today)]),
        resolvePlace: () async => null,
        clock: () => today,
      );

      final result = await tool.handle(
        const AgentToolCall(
          id: 'c1',
          name: 'consult_weather',
          arguments: {'day': 'hoje'},
        ),
        AgentToolContext(session: AgentSession(), userText: 'vai chover?'),
      );

      expect(result.ok, isFalse);
      expect(result.error, 'weather_location_unavailable');
    });

    test('dia fora da janela da fonte falha em vez de inventar', () async {
      final tool = WeatherAgentTool(
        service: _FixedForecastService([_day(today)]),
        resolvePlace: () async => _place,
        clock: () => today,
      );

      final result = await tool.handle(
        const AgentToolCall(
          id: 'c1',
          name: 'consult_weather',
          arguments: {'day': '2026-12-25'},
        ),
        AgentToolContext(session: AgentSession(), userText: 'e no Natal?'),
      );

      expect(result.ok, isFalse);
      expect(result.error, 'weather_day_out_of_range');
    });
  });
}
