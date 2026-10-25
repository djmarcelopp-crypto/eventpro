import 'package:flutter/services.dart';

/// Coordenada lida do dispositivo.
class DeviceLocation {
  const DeviceLocation({
    required this.latitude,
    required this.longitude,
    this.accuracyMeters,
  });

  final double latitude;
  final double longitude;
  final double? accuracyMeters;
}

/// Por que a localização do dispositivo não foi obtida.
enum DeviceLocationFailure {
  /// O usuário negou o acesso (ou o sistema restringiu).
  permissionDenied,

  /// Serviço de localização desligado / sem sinal.
  unavailable,

  /// Não respondeu dentro do tempo limite.
  timeout,

  /// Plataforma sem suporte (ex.: harness de teste, build sem o plugin).
  unsupported,
}

class DeviceLocationException implements Exception {
  const DeviceLocationException(this.failure);

  final DeviceLocationFailure failure;

  @override
  String toString() => 'DeviceLocationException(${failure.name})';
}

/// Ponte com a LOCALIZAÇÃO DO SISTEMA (CoreLocation, macOS).
///
/// A permissão é SEMPRE pedida pelo sistema no momento do uso — o app nunca
/// lê coordenada sem autorização. Se o plugin não existir (teste, outra
/// plataforma), a chamada falha como [DeviceLocationFailure.unsupported] e a
/// Agenda segue com a cidade configurada ou a escolha manual.
class DeviceLocationService {
  const DeviceLocationService();

  static const MethodChannel _channel = MethodChannel(
    'eventpro/agenda_location',
  );

  /// Autorização atual, sem disparar diálogo: `authorized`, `denied`,
  /// `restricted`, `notDetermined` ou `unsupported`.
  Future<String> status() async {
    try {
      final value = await _channel.invokeMethod<String>('status');
      return value ?? 'unsupported';
    } on MissingPluginException {
      return 'unsupported';
    } on PlatformException {
      return 'unsupported';
    }
  }

  /// Pede autorização (se necessário) e devolve UMA coordenada.
  Future<DeviceLocation> current() async {
    try {
      final result = await _channel.invokeMapMethod<String, dynamic>(
        'requestLocation',
      );
      final latitude = result?['latitude'];
      final longitude = result?['longitude'];
      if (latitude is! num || longitude is! num) {
        throw const DeviceLocationException(DeviceLocationFailure.unavailable);
      }
      return DeviceLocation(
        latitude: latitude.toDouble(),
        longitude: longitude.toDouble(),
        accuracyMeters: (result?['accuracy'] as num?)?.toDouble(),
      );
    } on MissingPluginException {
      throw const DeviceLocationException(DeviceLocationFailure.unsupported);
    } on PlatformException catch (error) {
      throw DeviceLocationException(switch (error.code) {
        'permissionDenied' => DeviceLocationFailure.permissionDenied,
        'permissionRestricted' => DeviceLocationFailure.permissionDenied,
        'servicesDisabled' => DeviceLocationFailure.unavailable,
        'timeout' => DeviceLocationFailure.timeout,
        'unsupported' => DeviceLocationFailure.unsupported,
        _ => DeviceLocationFailure.unavailable,
      });
    }
  }
}
