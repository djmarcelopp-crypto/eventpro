import '../../models/agenda_weather.dart';

/// Resultado da resolução do LOCAL da previsão.
///
/// Separa "onde" de "qual é o clima": quando não há local, o cartão precisa
/// saber POR QUE (permissão negada, serviço desligado, sem cidade) para dizer
/// a verdade ao usuário em vez de um erro genérico.
class AgendaWeatherLocationResolution {
  const AgendaWeatherLocationResolution({
    required this.place,
    this.failure = AgendaWeatherFailure.none,
  });

  const AgendaWeatherLocationResolution.unavailable(
    AgendaWeatherFailure failure,
  ) : this(place: null, failure: failure);

  final AgendaWeatherPlace? place;
  final AgendaWeatherFailure failure;

  bool get hasPlace => place != null;
}
