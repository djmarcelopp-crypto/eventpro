import CoreLocation
import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    // Clima da Visão Geral / Agenda: localização do dispositivo no iPhone.
    // Sem este registro, o canal `eventpro/agenda_location` respondia
    // "unsupported" e "Usar minha localização" nunca funcionava no aparelho.
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "AgendaLocationPlugin") {
      AgendaLocationPlugin.register(with: registrar)
    }
  }
}

/// CLIMA — localização do dispositivo (CoreLocation, iOS).
///
/// Mesmo contrato do plugin do macOS (`macos/Runner/AgendaLocationPlugin.swift`):
/// `status` devolve a autorização sem disparar diálogo; `requestLocation` só
/// devolve coordenada depois da autorização do sistema. Qualquer falha é
/// tipada (`permissionDenied`, `permissionRestricted`, `servicesDisabled`,
/// `timeout`, `unavailable`) — o app então cai para a cidade da empresa ou
/// para a escolha manual, nunca para um local inventado.
final class AgendaLocationPlugin: NSObject, FlutterPlugin, CLLocationManagerDelegate {
  static let channelName = "eventpro/agenda_location"

  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: channelName,
      binaryMessenger: registrar.messenger()
    )
    let instance = AgendaLocationPlugin(channel: channel)
    registrar.addMethodCallDelegate(instance, channel: channel)
  }

  private let channel: FlutterMethodChannel
  private let manager = CLLocationManager()
  private var pending: FlutterResult?
  private var timeoutWorkItem: DispatchWorkItem?

  init(channel: FlutterMethodChannel) {
    self.channel = channel
    super.init()
    manager.delegate = self
    manager.desiredAccuracy = kCLLocationAccuracyKilometer
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "status":
      result(statusLabel())
    case "requestLocation":
      requestLocation(result: result)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func statusLabel() -> String {
    switch CLLocationManager.authorizationStatus() {
    case .authorizedAlways, .authorizedWhenInUse:
      return "authorized"
    case .denied:
      return "denied"
    case .restricted:
      return "restricted"
    case .notDetermined:
      return "notDetermined"
    @unknown default:
      return "unknown"
    }
  }

  private func requestLocation(result: @escaping FlutterResult) {
    if pending != nil {
      result(
        FlutterError(
          code: "busy",
          message: "Já existe uma leitura em andamento.",
          details: nil
        )
      )
      return
    }
    guard CLLocationManager.locationServicesEnabled() else {
      result(
        FlutterError(
          code: "servicesDisabled",
          message: "Serviço de localização desligado.",
          details: nil
        )
      )
      return
    }

    pending = result
    startTimeout()

    switch CLLocationManager.authorizationStatus() {
    case .authorizedAlways, .authorizedWhenInUse:
      manager.startUpdatingLocation()
    case .notDetermined:
      manager.requestWhenInUseAuthorization()
    case .denied:
      finish(
        with: FlutterError(
          code: "permissionDenied",
          message: "Permissão de localização negada.",
          details: nil
        )
      )
    case .restricted:
      finish(
        with: FlutterError(
          code: "permissionRestricted",
          message: "Localização restringida pelo sistema.",
          details: nil
        )
      )
    @unknown default:
      finish(
        with: FlutterError(
          code: "unavailable",
          message: "Estado de autorização desconhecido.",
          details: nil
        )
      )
    }
  }

  private func startTimeout() {
    timeoutWorkItem?.cancel()
    let item = DispatchWorkItem { [weak self] in
      self?.manager.stopUpdatingLocation()
      self?.finish(
        with: FlutterError(
          code: "timeout",
          message: "Tempo esgotado ao obter a localização.",
          details: nil
        )
      )
    }
    timeoutWorkItem = item
    DispatchQueue.main.asyncAfter(deadline: .now() + 15, execute: item)
  }

  /// Completa o `FlutterResult` pendente exatamente uma vez.
  private func finish(with value: Any?) {
    timeoutWorkItem?.cancel()
    timeoutWorkItem = nil
    manager.stopUpdatingLocation()
    let callback = pending
    pending = nil
    callback?(value)
  }

  func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
    handleAuthorizationChange(manager)
  }

  /// Delegate legado (iOS 13): a mudança de autorização continua tratada.
  func locationManager(
    _ manager: CLLocationManager,
    didChangeAuthorization status: CLAuthorizationStatus
  ) {
    handleAuthorizationChange(manager)
  }

  private func handleAuthorizationChange(_ manager: CLLocationManager) {
    guard pending != nil else { return }
    switch CLLocationManager.authorizationStatus() {
    case .authorizedAlways, .authorizedWhenInUse:
      manager.startUpdatingLocation()
    case .denied:
      finish(
        with: FlutterError(
          code: "permissionDenied",
          message: "Permissão de localização negada.",
          details: nil
        )
      )
    case .restricted:
      finish(
        with: FlutterError(
          code: "permissionRestricted",
          message: "Localização restringida pelo sistema.",
          details: nil
        )
      )
    case .notDetermined:
      break
    @unknown default:
      break
    }
  }

  func locationManager(
    _ manager: CLLocationManager,
    didUpdateLocations locations: [CLLocation]
  ) {
    guard let location = locations.last else { return }
    finish(
      with: [
        "latitude": location.coordinate.latitude,
        "longitude": location.coordinate.longitude,
        "accuracy": location.horizontalAccuracy,
      ]
    )
  }

  func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
    let nsError = error as NSError
    if nsError.domain == kCLErrorDomain,
       nsError.code == CLError.denied.rawValue {
      finish(
        with: FlutterError(
          code: "permissionDenied",
          message: "Permissão de localização negada.",
          details: nil
        )
      )
      return
    }
    finish(
      with: FlutterError(
        code: "unavailable",
        message: error.localizedDescription,
        details: nil
      )
    )
  }
}
