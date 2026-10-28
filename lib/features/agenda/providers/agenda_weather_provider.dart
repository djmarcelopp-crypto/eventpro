import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../settings/providers/company_profile_provider.dart';
import '../models/agenda_weather.dart';
import '../services/weather/agenda_weather_location.dart';
import '../services/weather/agenda_weather_preferences_store.dart';
import '../services/weather/device_location_service.dart';
import '../services/weather/open_meteo_weather_service.dart';

/// Armazenamento do LOCAL do clima (arquivo próprio da feature, fora do banco).
final agendaWeatherPreferencesStoreProvider =
    Provider<AgendaWeatherPreferencesStore>(
      (ref) => AgendaWeatherPreferencesStore(),
    );

/// Preferência do local: localização do dispositivo, cidade manual ou a
/// cidade da empresa. Persistida no arquivo acima.
final agendaWeatherPreferenceProvider = FutureProvider<AgendaWeatherPreference>(
  (ref) => ref.watch(agendaWeatherPreferencesStoreProvider).read(),
);

/// Ponte com a localização do sistema (CoreLocation no macOS).
final deviceLocationServiceProvider = Provider<DeviceLocationService>(
  (ref) => const DeviceLocationService(),
);

/// Fonte de previsão + geocodificação (Open-Meteo: gratuita, sem chave).
final agendaWeatherServiceProvider = Provider<OpenMeteoWeatherService>(
  (ref) => OpenMeteoWeatherService(),
);

/// Cache em memória da geocodificação da cidade da empresa (evita repetir a
/// mesma busca a cada leitura do cartão).
final _companyGeocodeCache = <String, AgendaWeatherCity>{};

/// Resolve ONDE ler o clima, na ordem que respeita a escolha do usuário:
///
///   1. cidade escolhida manualmente;
///   2. localização do dispositivo (com autorização do sistema) — se falhar,
///      cai para a cidade da empresa em vez de esconder o cartão;
///   3. cidade da empresa (Configurações), geocodificada na hora.
///
/// A causa da ausência é sempre devolvida junto — o cartão nunca mostra um
/// erro genérico quando o problema é permissão.
final agendaWeatherLocationProvider =
    FutureProvider<AgendaWeatherLocationResolution>((ref) async {
      final preference = await ref.watch(
        agendaWeatherPreferenceProvider.future,
      );

      if (preference.mode == AgendaWeatherLocationMode.manual) {
        final city = preference.city;
        if (city != null) {
          return AgendaWeatherLocationResolution(place: city.toPlace());
        }
      }

      if (preference.mode == AgendaWeatherLocationMode.device) {
        return _devicePlace(ref);
      }

      return _companyPlace(ref);
    });

/// Localização do dispositivo, com a causa devolvida quando falha.
Future<AgendaWeatherLocationResolution> _devicePlace(Ref ref) async {
  try {
    final location = await ref.read(deviceLocationServiceProvider).current();
    return AgendaWeatherLocationResolution(
      place: AgendaWeatherPlace(
        latitude: location.latitude,
        longitude: location.longitude,
        label: 'Sua localização atual',
        source: AgendaWeatherPlaceSource.device,
      ),
    );
  } on DeviceLocationException catch (error) {
    // `allowDeviceFallback: false` impede o ciclo
    // dispositivo → empresa → dispositivo quando não há cidade cadastrada.
    final fallback = await _companyPlace(ref, allowDeviceFallback: false);
    if (fallback.place != null) return fallback;
    return AgendaWeatherLocationResolution.unavailable(
      error.failure == DeviceLocationFailure.permissionDenied
          ? AgendaWeatherFailure.permissionDenied
          : AgendaWeatherFailure.locationUnavailable,
    );
  }
}

/// Cidade da empresa → coordenada. Sem cidade cadastrada não há leitura
/// (nada é assumido em nome do usuário).
///
/// Uma exceção deliberada: quando a empresa AINDA não tem cidade cadastrada,
/// tentar a localização do dispositivo é melhor do que mostrar "sem previsão" —
/// o sistema pede a autorização e, negada, continua indisponível. Só entra
/// quando o modo é `company` e não há cidade (o caso de uma instalação nova).
Future<AgendaWeatherLocationResolution> _companyPlace(
  Ref ref, {
  bool allowDeviceFallback = true,
}) async {
  final profile = ref.watch(companyProfileProvider);
  final city = profile?.address.city?.trim();
  if (city == null || city.isEmpty) {
    if (allowDeviceFallback) {
      final status = await ref.read(deviceLocationServiceProvider).status();
      if (status != 'unsupported') return _devicePlace(ref);
    }
    return const AgendaWeatherLocationResolution.unavailable(
      AgendaWeatherFailure.noLocation,
    );
  }
  final state = profile?.address.state?.trim();

  final cached = _companyGeocodeCache[city.toLowerCase()];
  if (cached != null) {
    return AgendaWeatherLocationResolution(
      place: AgendaWeatherPlace(
        latitude: cached.latitude,
        longitude: cached.longitude,
        label: state != null && state.isNotEmpty ? '$city, $state' : city,
        source: AgendaWeatherPlaceSource.company,
      ),
    );
  }

  try {
    // A busca usa o NOME da cidade (a geocodificação pública não entende
    // "Cidade, UF"): o estado entra apenas no rótulo exibido.
    final matches = await ref
        .read(agendaWeatherServiceProvider)
        .searchCities(city);
    if (matches.isEmpty) {
      return const AgendaWeatherLocationResolution.unavailable(
        AgendaWeatherFailure.noLocation,
      );
    }
    final match = matches.first;
    _companyGeocodeCache[city.toLowerCase()] = match;
    return AgendaWeatherLocationResolution(
      place: AgendaWeatherPlace(
        latitude: match.latitude,
        longitude: match.longitude,
        label: state != null && state.isNotEmpty ? '$city, $state' : city,
        source: AgendaWeatherPlaceSource.company,
      ),
    );
  } on WeatherServiceException catch (error) {
    return AgendaWeatherLocationResolution.unavailable(error.failure);
  } catch (_) {
    return const AgendaWeatherLocationResolution.unavailable(
      AgendaWeatherFailure.unknown,
    );
  }
}

/// Porta de leitura do clima em uso pela Agenda.
///
/// O composition root pode sobrescrever este provider (testes/harness). O
/// padrão é a fonte REAL: Open-Meteo, sem credencial e sem custo.
final agendaWeatherPortProvider = Provider<AgendaWeatherPort?>((ref) {
  return OpenMeteoWeatherPort(
    resolveLocation: () => ref.read(agendaWeatherLocationProvider.future),
  );
});

/// Leitura atual do clima consumida pelo cartão da coluna esquerda.
///
/// Sempre devolve a CAUSA quando não há leitura — o cartão traduz cada causa
/// em uma mensagem própria. Uma falha nunca vira temperatura de exemplo.
final agendaWeatherProvider = FutureProvider<AgendaWeatherResult?>((ref) async {
  final port = ref.watch(agendaWeatherPortProvider);
  if (port == null) return null;
  try {
    return await port.read();
  } catch (_) {
    return const AgendaWeatherResult.unavailable(AgendaWeatherFailure.unknown);
  }
});

/// Ações do local (escolha manual, localização do dispositivo, atualização).
class AgendaWeatherLocationController {
  AgendaWeatherLocationController(this._ref);

  final Ref _ref;

  Future<void> useDeviceLocation() => _save(
    const AgendaWeatherPreference(mode: AgendaWeatherLocationMode.device),
  );

  Future<void> selectCity(AgendaWeatherCity city) => _save(
    AgendaWeatherPreference(
      mode: AgendaWeatherLocationMode.manual,
      city: city,
    ),
  );

  Future<void> useCompanyCity() => _save(
    const AgendaWeatherPreference(mode: AgendaWeatherLocationMode.company),
  );

  Future<List<AgendaWeatherCity>> searchCities(String query) =>
      _ref.read(agendaWeatherServiceProvider).searchCities(query);

  /// Força nova leitura (ignora o cache do cartão).
  void refresh() {
    _ref.invalidate(agendaWeatherLocationProvider);
    _ref.invalidate(agendaWeatherProvider);
  }

  Future<void> _save(AgendaWeatherPreference preference) async {
    await _ref
        .read(agendaWeatherPreferencesStoreProvider)
        .write(preference);
    _ref.invalidate(agendaWeatherPreferenceProvider);
    refresh();
  }
}

final agendaWeatherLocationControllerProvider =
    Provider<AgendaWeatherLocationController>(
      AgendaWeatherLocationController.new,
    );
