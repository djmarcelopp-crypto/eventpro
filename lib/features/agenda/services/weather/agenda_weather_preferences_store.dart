import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../../models/agenda_weather.dart';

/// Como o local da previsão é escolhido.
enum AgendaWeatherLocationMode {
  /// Localização do dispositivo (pede autorização ao sistema).
  device,

  /// Cidade escolhida manualmente pelo usuário.
  manual,

  /// Cidade da empresa, já cadastrada em Configurações.
  company,
}

/// Preferência persistida do local do clima.
class AgendaWeatherPreference {
  const AgendaWeatherPreference({
    this.mode = AgendaWeatherLocationMode.company,
    this.city,
  });

  final AgendaWeatherLocationMode mode;

  /// Cidade escolhida manualmente (só vale no modo [manual]).
  final AgendaWeatherCity? city;

  Map<String, Object?> toJson() => {
    'mode': mode.name,
    'city': city == null
        ? null
        : {
            'name': city!.name,
            'admin1': city!.admin1,
            'country': city!.country,
            'latitude': city!.latitude,
            'longitude': city!.longitude,
          },
  };

  static AgendaWeatherPreference fromJson(Map<String, Object?> json) {
    final rawMode = json['mode'];
    final mode = AgendaWeatherLocationMode.values.firstWhere(
      (value) => value.name == rawMode,
      orElse: () => AgendaWeatherLocationMode.company,
    );
    final rawCity = json['city'];
    AgendaWeatherCity? city;
    if (rawCity is Map) {
      final name = rawCity['name'];
      final latitude = rawCity['latitude'];
      final longitude = rawCity['longitude'];
      if (name is String && latitude is num && longitude is num) {
        city = AgendaWeatherCity(
          name: name,
          admin1: rawCity['admin1'] as String?,
          country: rawCity['country'] as String?,
          latitude: latitude.toDouble(),
          longitude: longitude.toDouble(),
        );
      }
    }
    if (mode == AgendaWeatherLocationMode.manual && city == null) {
      return const AgendaWeatherPreference();
    }
    return AgendaWeatherPreference(mode: mode, city: city);
  }
}

/// Persistência do local do clima em ARQUIVO PRÓPRIO da feature.
///
/// Deliberadamente fora do banco: o clima é preferência de interface, não
/// dado de negócio. Assim nenhuma migração de schema é necessária — o banco
/// oficial (e o de homologação) permanece intocado.
class AgendaWeatherPreferencesStore {
  AgendaWeatherPreferencesStore({this.fileName = 'agenda_weather.json'});

  final String fileName;

  /// Fallback em memória: se o diretório não estiver disponível (por exemplo
  /// em ambiente de teste), a sessão continua funcionando sem persistir.
  AgendaWeatherPreference? _memory;

  /// Locais candidatos, em ordem de preferência. O primeiro fica ao lado dos
  /// dados locais do app (diretório que o próprio aplicativo já cria); o
  /// segundo é a raiz de Application Support. Ler e escrever usam a MESMA
  /// lista, então a preferência sobrevive ao reinício.
  Future<List<File>> _candidates() async {
    final base = await getApplicationSupportDirectory();
    return [
      File('${base.path}/eventpro/$fileName'),
      File('${base.path}/$fileName'),
    ];
  }

  Future<AgendaWeatherPreference> read() async {
    if (_memory != null) return _memory!;
    try {
      for (final file in await _candidates()) {
        if (!await file.exists()) continue;
        final decoded = jsonDecode(await file.readAsString());
        if (decoded is! Map) continue;
        return AgendaWeatherPreference.fromJson(
          decoded.map((key, value) => MapEntry(key.toString(), value)),
        );
      }
    } catch (error) {
      debugPrint('[agenda-weather] falha ao ler local salvo: $error');
    }
    return const AgendaWeatherPreference();
  }

  Future<void> write(AgendaWeatherPreference preference) async {
    _memory = preference;
    try {
      final json = jsonEncode(preference.toJson());
      for (final file in await _candidates()) {
        try {
          await file.parent.create(recursive: true);
          await file.writeAsString(json, flush: true);
          return;
        } catch (error) {
          debugPrint(
            '[agenda-weather] falha ao persistir em ${file.path}: $error',
          );
        }
      }
    } catch (error) {
      // Persistir é conveniência: falhar aqui não impede a leitura do clima.
      debugPrint('[agenda-weather] falha ao resolver diretório: $error');
    }
  }
}
