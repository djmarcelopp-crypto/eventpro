/// Clima da Agenda — modelo e porta de leitura.
///
/// A Agenda **não** inventa clima. A referência aprovada mostra um cartão com
/// temperatura atual, máxima/mínima, previsão horária, chance de chuva, vento e
/// índice UV — mas esses números só existem quando há uma fonte REAL de dados
/// configurada. Enquanto não houver, o cartão permanece na estrutura aprovada e
/// declara a indisponibilidade, em vez de exibir valores fictícios.
///
/// Nada aqui toca banco, rede ou credencial: a porta é injetada pelo
/// composition root e o provider apenas a consome.
library;

/// Condição do céu em categorias fechadas — o texto exibido é derivado daqui,
/// nunca de uma string arbitrária vinda da fonte.
enum AgendaWeatherCondition {
  clear('Céu limpo'),
  partlyCloudy('Parcialmente nublado'),
  cloudy('Nublado'),
  rain('Chuva'),
  storm('Tempestade'),
  snow('Neve'),
  fog('Neblina'),
  unknown('Condição não informada');

  const AgendaWeatherCondition(this.label);

  final String label;
}

/// Leitura horária da previsão (uma coluna do gráfico de 8 horas).
class AgendaWeatherHour {
  const AgendaWeatherHour({
    required this.hour,
    required this.temperatureC,
  });

  /// Hora cheia (0–23) em horário local.
  final int hour;

  /// Temperatura prevista, em graus Celsius.
  final int temperatureC;

  String get label => '${hour.toString().padLeft(2, '0')}h';
}

/// Fotografia imutável do clima de um local.
class AgendaWeatherSnapshot {
  const AgendaWeatherSnapshot({
    required this.condition,
    required this.temperatureC,
    required this.maxC,
    required this.minC,
    required this.locationLabel,
    required this.rainChancePercent,
    required this.windSpeedKmh,
    required this.windDirection,
    required this.uvIndex,
    required this.hours,
    required this.observedAt,
  });

  final AgendaWeatherCondition condition;
  final int temperatureC;
  final int maxC;
  final int minC;

  /// Rótulo do local ("Sua localização atual" ou a cidade configurada).
  final String locationLabel;

  final int rainChancePercent;
  final int windSpeedKmh;

  /// Direção do vento já em forma curta (ex.: "E", "NE").
  final String windDirection;

  final int uvIndex;

  /// Até 8 leituras horárias, em ordem cronológica.
  final List<AgendaWeatherHour> hours;

  final DateTime observedAt;
}

/// Porta de leitura do clima.
///
/// Implementações reais (rede/localização) ficam FORA desta feature e são
/// injetadas pelo composition root. Sem porta registrada o provider devolve
/// `null`, e a Agenda mostra o estado de indisponibilidade — nunca números
/// inventados.
abstract class AgendaWeatherPort {
  /// Devolve uma leitura ou o MOTIVO da ausência (sem localização, sem
  /// permissão, falha de rede). Falhas NÃO são convertidas em valores de
  /// exemplo: o resultado carrega `snapshot == null` e a causa.
  Future<AgendaWeatherResult> read();
}

/// Origem do local usado na leitura — o cartão precisa dizer de onde fala.
enum AgendaWeatherPlaceSource {
  /// Localização do dispositivo, autorizada pelo usuário.
  device,

  /// Cidade escolhida manualmente.
  manual,

  /// Cidade da empresa (Configurações) — dado já autorizado no app.
  company,
}

/// Local resolvido para a previsão.
class AgendaWeatherPlace {
  const AgendaWeatherPlace({
    required this.latitude,
    required this.longitude,
    required this.label,
    required this.source,
  });

  final double latitude;
  final double longitude;

  /// Texto exibido no cartão ("Sua localização atual" ou "Cidade, UF").
  final String label;

  final AgendaWeatherPlaceSource source;
}

/// Por que uma leitura não está disponível. Cada causa tem uma mensagem
/// própria no cartão — nunca um "erro genérico" que esconde permissão negada.
enum AgendaWeatherFailure {
  none,

  /// Nenhum local resolvido (sem GPS autorizado e sem cidade configurada).
  noLocation,

  /// O usuário negou/restingiu o acesso à localização.
  permissionDenied,

  /// Localização indisponível no sistema (serviço desligado, sem sinal).
  locationUnavailable,

  /// Sem conexão / host inalcançável.
  network,

  /// A fonte respondeu, mas sem dados válidos.
  serviceUnavailable,

  unknown,
}

/// Resultado de uma tentativa de leitura: ou há fotografia, ou há causa.
class AgendaWeatherResult {
  const AgendaWeatherResult({
    required this.snapshot,
    required this.failure,
    this.place,
  });

  const AgendaWeatherResult.unavailable(
    AgendaWeatherFailure failure, {
    AgendaWeatherPlace? place,
  }) : this(snapshot: null, failure: failure, place: place);

  final AgendaWeatherSnapshot? snapshot;
  final AgendaWeatherFailure failure;
  final AgendaWeatherPlace? place;

  bool get hasReading => snapshot != null;
}

/// Cidade retornada pela busca de local (escolha manual).
class AgendaWeatherCity {
  const AgendaWeatherCity({
    required this.name,
    required this.latitude,
    required this.longitude,
    this.admin1,
    this.country,
  });

  final String name;
  final String? admin1;
  final String? country;
  final double latitude;
  final double longitude;

  /// Rótulo curto e legível: "Cidade, UF" (ou "Cidade, País" sem UF).
  String get label {
    final region = admin1?.trim();
    if (region != null && region.isNotEmpty) return '$name, $region';
    final nation = country?.trim();
    if (nation != null && nation.isNotEmpty) return '$name, $nation';
    return name;
  }

  AgendaWeatherPlace toPlace() => AgendaWeatherPlace(
    latitude: latitude,
    longitude: longitude,
    label: label,
    source: AgendaWeatherPlaceSource.manual,
  );
}
