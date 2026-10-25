import CoreLocation
import FlutterMacOS
import Foundation

/// CLIMA DA AGENDA — localização do dispositivo (CoreLocation, macOS).
///
/// Fail-closed: a coordenada só é devolvida depois da autorização do sistema
/// (`requestWhenInUseAuthorization`). Sem autorização, sem serviço ou sem
/// sinal, o canal responde um erro tipado — a Agenda então cai para a cidade
/// configurada ou para a escolha manual, nunca para um local inventado.
final class AgendaLocationPlugin: NSObject, CLLocationManagerDelegate {
  static let channelName = "eventpro/agenda_location"

  private let channel: FlutterMethodChannel
  private let manager = CLLocationManager()
  private var pending: FlutterResult?
  private var timeoutWorkItem: DispatchWorkItem?

  init(messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(
      name: AgendaLocationPlugin.channelName,
      binaryMessenger: messenger
    )
    super.init()
    manager.delegate = self
    manager.desiredAccuracy = kCLLocationAccuracyKilometer
    channel.setMethodCallHandler { [weak self] call, result in
      self?.handle(call, result: result)
    }
  }

  private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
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
    case .authorizedAlways:
      return "authorized"
    case .authorizedWhenInUse:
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

  private func isLocationServiceEnabled() -> Bool {
    return CLLocationManager.locationServicesEnabled()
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
    guard isLocationServiceEnabled() else {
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

  /// Delegate legado (macOS < 11): a mudança de autorização continua tratada.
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

  deinit {
    timeoutWorkItem?.cancel()
    manager.stopUpdatingLocation()
    let callback = pending
    pending = nil
    callback?(
      FlutterError(
        code: "unavailable",
        message: "Plugin de localização liberado.",
        details: nil
      )
    )
  }
}
