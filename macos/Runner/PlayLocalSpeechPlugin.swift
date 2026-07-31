import AVFoundation
import FlutterMacOS
import Foundation
import Speech

/// RC-MM-VOICE-001 — macOS on-device speech plugin (Path B).
/// Fail-closed: never starts without supportsOnDeviceRecognition +
/// requiresOnDeviceRecognition=true. Audio stays in memory only.
final class PlayLocalSpeechPlugin: NSObject {
  static let channelName = "eventpro/play_local_speech"

  private let channel: FlutterMethodChannel
  private var recognizer: SFSpeechRecognizer?
  private var request: SFSpeechAudioBufferRecognitionRequest?
  private var task: SFSpeechRecognitionTask?
  private var engine: AVAudioEngine?
  private var tapInstalled = false
  private var activeSessionId: String?
  private var terminalEmitted = false
  private var finishing = false

  /// Session waiting on Speech/mic TCC — cancel/dispose invalidate immediately.
  private var pendingPermissionSessionId: String?
  private var pendingPermissionEpoch: UInt64 = 0
  private var pendingStartResult: FlutterResult?
  private var startResultCompleted = false

  init(messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(
      name: PlayLocalSpeechPlugin.channelName,
      binaryMessenger: messenger
    )
    super.init()
    channel.setMethodCallHandler { [weak self] call, result in
      self?.handle(call, result: result)
    }
  }

  private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "probe":
      result(probe())
    case "start":
      guard let args = call.arguments as? [String: Any],
            let sessionId = args["sessionId"] as? String
      else {
        result(
          FlutterError(code: "badArgs", message: "sessionId required", details: nil)
        )
        return
      }
      start(sessionId: sessionId, result: result)
    case "finish":
      guard let args = call.arguments as? [String: Any],
            let sessionId = args["sessionId"] as? String
      else {
        result(
          FlutterError(code: "badArgs", message: "sessionId required", details: nil)
        )
        return
      }
      finish(sessionId: sessionId, result: result)
    case "cancel":
      guard let args = call.arguments as? [String: Any],
            let sessionId = args["sessionId"] as? String
      else {
        result(
          FlutterError(code: "badArgs", message: "sessionId required", details: nil)
        )
        return
      }
      cancel(sessionId: sessionId, result: result)
    case "dispose":
      invalidatePendingPermission(
        completeStartWith: FlutterError(
          code: "cancelled",
          message: "Speech session disposed before permission completed.",
          details: nil
        )
      )
      if let active = activeSessionId {
        task?.cancel()
        request?.endAudio()
        emitTerminal(sessionId: active, type: "cancelled", code: nil, message: nil)
      } else {
        teardown(emitCancelled: false)
        activeSessionId = nil
      }
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func probe() -> [String: Any] {
    let localeId = "pt-BR"
    let recognizer = SFSpeechRecognizer(locale: Locale(identifier: localeId))
    let speechStatus = SFSpeechRecognizer.authorizationStatus()
    let micStatus = AVCaptureDevice.authorizationStatus(for: .audio)
    return [
      "supported": true,
      "localeId": localeId,
      "recognizerAvailable": recognizer?.isAvailable ?? false,
      "supportsOnDeviceRecognition": recognizer?.supportsOnDeviceRecognition ?? false,
      "speechAuth": speechAuthLabel(speechStatus),
      "micAuth": micAuthLabel(micStatus),
    ]
  }

  private func speechAuthLabel(_ status: SFSpeechRecognizerAuthorizationStatus) -> String {
    switch status {
    case .authorized: return "authorized"
    case .denied: return "denied"
    case .restricted: return "restricted"
    case .notDetermined: return "notDetermined"
    @unknown default: return "unknown"
    }
  }

  private func micAuthLabel(_ status: AVAuthorizationStatus) -> String {
    switch status {
    case .authorized: return "authorized"
    case .denied: return "denied"
    case .restricted: return "restricted"
    case .notDetermined: return "notDetermined"
    @unknown default: return "unknown"
    }
  }

  /// Completes the pending `start` FlutterResult exactly once.
  private func completeStartOnce(_ value: Any?) {
    guard !startResultCompleted else { return }
    startResultCompleted = true
    let pending = pendingStartResult
    pendingStartResult = nil
    pending?(value)
  }

  private func invalidatePendingPermission(completeStartWith value: Any?) {
    guard pendingPermissionSessionId != nil || pendingStartResult != nil else {
      return
    }
    pendingPermissionSessionId = nil
    pendingPermissionEpoch &+= 1
    completeStartOnce(value)
  }

  private func isPendingPermissionCurrent(sessionId: String, epoch: UInt64) -> Bool {
    pendingPermissionSessionId == sessionId && pendingPermissionEpoch == epoch
  }

  private func start(sessionId: String, result: @escaping FlutterResult) {
    if activeSessionId != nil || pendingPermissionSessionId != nil {
      result(
        FlutterError(
          code: "busy",
          message: "Já existe uma sessão de fala em andamento.",
          details: nil
        )
      )
      return
    }

    pendingPermissionSessionId = sessionId
    pendingPermissionEpoch &+= 1
    let epoch = pendingPermissionEpoch
    pendingStartResult = result
    startResultCompleted = false

    requestPermissions { [weak self] ok, code, message in
      guard let self else { return }
      guard self.isPendingPermissionCurrent(sessionId: sessionId, epoch: epoch) else {
        // cancel/dispose already completed start exactly once — never start engine.
        return
      }
      self.pendingPermissionSessionId = nil
      if !ok {
        self.completeStartOnce(
          FlutterError(
            code: code ?? "permissionDenied",
            message: message,
            details: nil
          )
        )
        return
      }
      self.beginListening(sessionId: sessionId)
    }
  }

  private func requestPermissions(
    completion: @escaping (_ ok: Bool, _ code: String?, _ message: String?) -> Void
  ) {
    let afterSpeech: () -> Void = {
      let micStatus = AVCaptureDevice.authorizationStatus(for: .audio)
      switch micStatus {
      case .authorized:
        completion(true, nil, nil)
      case .notDetermined:
        AVCaptureDevice.requestAccess(for: .audio) { granted in
          DispatchQueue.main.async {
            if granted {
              completion(true, nil, nil)
            } else {
              completion(false, "permissionDenied", "Permissão de microfone negada.")
            }
          }
        }
      case .denied, .restricted:
        completion(false, "permissionDenied", "Permissão de microfone negada.")
      @unknown default:
        completion(false, "permissionDenied", "Estado de microfone desconhecido.")
      }
    }

    switch SFSpeechRecognizer.authorizationStatus() {
    case .authorized:
      afterSpeech()
    case .notDetermined:
      SFSpeechRecognizer.requestAuthorization { status in
        DispatchQueue.main.async {
          if status == .authorized {
            afterSpeech()
          } else {
            completion(
              false, "permissionDenied", "Permissão de Speech Recognition negada."
            )
          }
        }
      }
    case .denied, .restricted:
      completion(false, "permissionDenied", "Permissão de Speech Recognition negada.")
    @unknown default:
      completion(false, "permissionDenied", "Estado de Speech Recognition desconhecido.")
    }
  }

  private func beginListening(sessionId: String) {
    // Defense in depth: never start if a newer cancel/dispose invalidated us.
    if pendingPermissionSessionId != nil {
      completeStartOnce(
        FlutterError(
          code: "cancelled",
          message: "Speech session cancelled before listening.",
          details: nil
        )
      )
      return
    }
    if activeSessionId != nil {
      completeStartOnce(
        FlutterError(
          code: "busy",
          message: "Já existe uma sessão de fala em andamento.",
          details: nil
        )
      )
      return
    }

    let localeId = "pt-BR"
    guard let recognizer = SFSpeechRecognizer(locale: Locale(identifier: localeId)) else {
      completeStartOnce(
        FlutterError(
          code: "onDeviceUnavailable",
          message: "Não foi possível criar SFSpeechRecognizer para pt-BR.",
          details: nil
        )
      )
      return
    }
    guard recognizer.isAvailable else {
      completeStartOnce(
        FlutterError(
          code: "onDeviceUnavailable",
          message: "Recognizer pt-BR indisponível.",
          details: nil
        )
      )
      return
    }
    guard recognizer.supportsOnDeviceRecognition else {
      completeStartOnce(
        FlutterError(
          code: "onDeviceUnavailable",
          message: "supportsOnDeviceRecognition == false para pt-BR.",
          details: nil
        )
      )
      return
    }

    self.recognizer = recognizer
    let request = SFSpeechAudioBufferRecognitionRequest()
    // Fail-closed: always on-device. No alternate path with false.
    request.requiresOnDeviceRecognition = true
    request.shouldReportPartialResults = true
    request.taskHint = .dictation
    self.request = request

    let engine = AVAudioEngine()
    self.engine = engine
    let input = engine.inputNode
    let format = input.outputFormat(forBus: 0)
    if format.channelCount == 0 {
      teardown(emitCancelled: false)
      completeStartOnce(
        FlutterError(
          code: "engineFailed",
          message: "Nenhuma entrada de áudio disponível.",
          details: nil
        )
      )
      return
    }

    input.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
      self?.request?.append(buffer)
    }
    tapInstalled = true

    do {
      try engine.start()
    } catch {
      teardown(emitCancelled: false)
      completeStartOnce(
        FlutterError(
          code: "engineFailed",
          message: "Falha ao iniciar AVAudioEngine.",
          details: nil
        )
      )
      return
    }

    activeSessionId = sessionId
    terminalEmitted = false
    finishing = false

    task = recognizer.recognitionTask(with: request) { [weak self] speechResult, error in
      guard let self else { return }
      DispatchQueue.main.async {
        self.handleRecognition(
          sessionId: sessionId,
          speechResult: speechResult,
          error: error
        )
      }
    }

    emit(
      sessionId: sessionId,
      type: "started",
      payload: [
        "localeId": localeId,
        "supportsOnDeviceRecognition": true,
        "requiresOnDeviceRecognition": true,
      ]
    )
    completeStartOnce(nil)
  }

  private func handleRecognition(
    sessionId: String,
    speechResult: SFSpeechRecognitionResult?,
    error: Error?
  ) {
    guard activeSessionId == sessionId, !terminalEmitted else { return }

    if let error {
      // Ignore cancellation errors when we already terminalled.
      if finishing { return }
      emitTerminal(
        sessionId: sessionId,
        type: "failed",
        code: "recognitionError",
        message: error.localizedDescription
      )
      return
    }
    guard let speechResult else { return }
    let text = speechResult.bestTranscription.formattedString
    if speechResult.isFinal {
      if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
        emitTerminal(sessionId: sessionId, type: "noSpeech", code: nil, message: nil)
      } else {
        emitTerminal(
          sessionId: sessionId,
          type: "finalResult",
          text: text,
          code: nil,
          message: nil
        )
      }
    } else {
      emit(
        sessionId: sessionId,
        type: "partial",
        payload: ["text": text]
      )
    }
  }

  private func finish(sessionId: String, result: @escaping FlutterResult) {
    guard activeSessionId == sessionId else {
      result(false)
      return
    }
    finishing = true
    request?.endAudio()
    task?.finish()
    // Engine cleanup after finish wait is owned by Dart timeout / terminal path;
    // still stop tap input promptly.
    if tapInstalled, let engine {
      engine.inputNode.removeTap(onBus: 0)
      tapInstalled = false
    }
    engine?.stop()
    result(true)
  }

  private func cancel(sessionId: String, result: @escaping FlutterResult) {
    if pendingPermissionSessionId == sessionId {
      invalidatePendingPermission(
        completeStartWith: FlutterError(
          code: "cancelled",
          message: "Speech session cancelled before permission completed.",
          details: nil
        )
      )
      result(true)
      return
    }
    guard activeSessionId == sessionId else {
      result(false)
      return
    }
    task?.cancel()
    request?.endAudio()
    emitTerminal(sessionId: sessionId, type: "cancelled", code: nil, message: nil)
    result(true)
  }

  private func emitTerminal(
    sessionId: String,
    type: String,
    text: String? = nil,
    code: String?,
    message: String?
  ) {
    guard activeSessionId == sessionId, !terminalEmitted else { return }
    terminalEmitted = true
    var payload: [String: Any] = [:]
    if let text { payload["text"] = text }
    if let code { payload["code"] = code }
    if let message { payload["message"] = message }
    emit(sessionId: sessionId, type: type, payload: payload)
    teardown(emitCancelled: false)
    activeSessionId = nil
    finishing = false
  }

  private func emit(sessionId: String, type: String, payload: [String: Any]) {
    var args: [String: Any] = [
      "sessionId": sessionId,
      "type": type,
    ]
    for (k, v) in payload {
      args[k] = v
    }
    DispatchQueue.main.async { [weak self] in
      self?.channel.invokeMethod("onEvent", arguments: args)
    }
  }

  private func teardown(emitCancelled: Bool) {
    if tapInstalled, let engine {
      engine.inputNode.removeTap(onBus: 0)
      tapInstalled = false
    }
    engine?.stop()
    engine = nil
    request = nil
    task = nil
    recognizer = nil
  }

  deinit {
    invalidatePendingPermission(
      completeStartWith: FlutterError(
        code: "cancelled",
        message: "Speech plugin deallocated.",
        details: nil
      )
    )
    teardown(emitCancelled: false)
  }
}
