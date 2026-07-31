import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../domain/play_local_speech/play_local_speech.dart';

/// macOS MethodChannel adapter for on-device PLAY speech (RC-MM-VOICE-001).
final class MacOsOnDeviceSpeechAdapter implements PlayLocalSpeechPort {
  MacOsOnDeviceSpeechAdapter({MethodChannel? channel})
    : _channel =
          channel ??
          const MethodChannel(PlayLocalSpeechLimits.methodChannelName) {
    _channel.setMethodCallHandler(_onMethodCall);
  }

  final MethodChannel _channel;
  final _events = StreamController<PlayLocalSpeechEvent>.broadcast();
  String? _activeSessionId;
  bool _terminalSeen = false;

  @override
  bool get isPlatformSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.macOS;

  @override
  Stream<PlayLocalSpeechEvent> get events => _events.stream;

  Future<dynamic> _onMethodCall(MethodCall call) async {
    if (call.method != 'onEvent') return null;
    final map = Map<String, dynamic>.from(call.arguments as Map? ?? {});
    final sessionId = '${map['sessionId'] ?? ''}';
    final typeRaw = '${map['type'] ?? ''}';
    if (sessionId.isEmpty ||
        _activeSessionId == null ||
        sessionId != _activeSessionId) {
      return null;
    }
    final type = _parseType(typeRaw);
    if (type == null) return null;
    if (_terminalSeen && type != PlayLocalSpeechEventType.partial) {
      return null;
    }
    final event = PlayLocalSpeechEvent(
      sessionId: sessionId,
      type: type,
      text: map['text'] as String?,
      code: map['code'] as String?,
      message: map['message'] as String?,
      truncated: map['truncated'] == true,
    );
    if (event.isTerminal) {
      _terminalSeen = true;
      _activeSessionId = null;
    }
    if (!_events.isClosed) {
      _events.add(event);
    }
    return null;
  }

  PlayLocalSpeechEventType? _parseType(String raw) {
    switch (raw) {
      case 'started':
        return PlayLocalSpeechEventType.started;
      case 'partial':
        return PlayLocalSpeechEventType.partial;
      case 'finalResult':
        return PlayLocalSpeechEventType.finalResult;
      case 'noSpeech':
        return PlayLocalSpeechEventType.noSpeech;
      case 'cancelled':
        return PlayLocalSpeechEventType.cancelled;
      case 'failed':
        return PlayLocalSpeechEventType.failed;
      default:
        return null;
    }
  }

  @override
  Future<PlayLocalSpeechProbeResult> probe() async {
    if (!isPlatformSupported) {
      return const PlayLocalSpeechProbeResult(
        supported: false,
        localeId: PlayLocalSpeechLimits.localeId,
        recognizerAvailable: false,
        supportsOnDeviceRecognition: false,
      );
    }
    try {
      final raw = await _channel.invokeMethod<dynamic>('probe');
      final map = Map<String, dynamic>.from(raw as Map? ?? {});
      return PlayLocalSpeechProbeResult(
        supported: map['supported'] == true,
        localeId: '${map['localeId'] ?? PlayLocalSpeechLimits.localeId}',
        recognizerAvailable: map['recognizerAvailable'] == true,
        supportsOnDeviceRecognition:
            map['supportsOnDeviceRecognition'] == true,
        speechAuth: '${map['speechAuth'] ?? 'unknown'}',
        micAuth: '${map['micAuth'] ?? 'unknown'}',
      );
    } on PlatformException {
      return const PlayLocalSpeechProbeResult(
        supported: false,
        localeId: PlayLocalSpeechLimits.localeId,
        recognizerAvailable: false,
        supportsOnDeviceRecognition: false,
      );
    }
  }

  @override
  Future<void> start({required String sessionId}) async {
    if (!isPlatformSupported) {
      throw const PlayLocalSpeechUnsupportedPlatformException(
        PlayLocalSpeechLimits.unsupportedPlatformPt,
      );
    }
    if (_activeSessionId != null) {
      throw const PlayLocalSpeechBusyException(PlayLocalSpeechLimits.busyPt);
    }
    _activeSessionId = sessionId;
    _terminalSeen = false;
    try {
      await _channel.invokeMethod<void>('start', {'sessionId': sessionId});
    } on PlatformException catch (e) {
      _activeSessionId = null;
      throw _mapPlatformException(e);
    }
  }

  @override
  Future<void> finish({required String sessionId}) async {
    if (_activeSessionId != sessionId) return;
    try {
      await _channel.invokeMethod<void>('finish', {'sessionId': sessionId});
    } on PlatformException {
      // Idempotent — Dart finish timeout still applies.
    }
  }

  @override
  Future<void> cancel({required String sessionId}) async {
    if (_activeSessionId != null && _activeSessionId != sessionId) return;
    try {
      await _channel.invokeMethod<void>('cancel', {'sessionId': sessionId});
    } on PlatformException {
      // Idempotent.
    }
    _activeSessionId = null;
    _terminalSeen = true;
  }

  @override
  Future<void> disposeSession() async {
    try {
      await _channel.invokeMethod<void>('dispose');
    } on PlatformException {
      // ignore
    }
    _activeSessionId = null;
    _terminalSeen = true;
  }

  Exception _mapPlatformException(PlatformException e) {
    switch (e.code) {
      case 'permissionDenied':
        return PlayLocalSpeechPermissionDeniedException(
          e.message ?? PlayLocalSpeechLimits.permissionDeniedPt,
        );
      case 'onDeviceUnavailable':
        return PlayLocalSpeechOnDeviceUnavailableException(
          e.message ?? PlayLocalSpeechLimits.onDeviceUnavailablePt,
        );
      case 'engineFailed':
        return PlayLocalSpeechEngineException(
          e.message ?? PlayLocalSpeechLimits.engineFailedPt,
        );
      case 'busy':
        return const PlayLocalSpeechBusyException(PlayLocalSpeechLimits.busyPt);
      case 'cancelled':
        return const PlayLocalSpeechGenericException(
          PlayLocalSpeechLimits.genericFailedPt,
        );
      default:
        return PlayLocalSpeechGenericException(
          e.message ?? PlayLocalSpeechLimits.genericFailedPt,
        );
    }
  }
}
