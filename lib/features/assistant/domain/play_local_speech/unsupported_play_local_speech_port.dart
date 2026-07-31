import 'dart:async';

import 'play_local_speech_errors.dart';
import 'play_local_speech_limits.dart';
import 'play_local_speech_port.dart';
import 'play_local_speech_types.dart';

/// Explicit unavailable port for non-macOS / unsupported composition roots.
final class UnsupportedPlayLocalSpeechPort implements PlayLocalSpeechPort {
  UnsupportedPlayLocalSpeechPort();

  final _controller = StreamController<PlayLocalSpeechEvent>.broadcast();

  @override
  bool get isPlatformSupported => false;

  @override
  Stream<PlayLocalSpeechEvent> get events => _controller.stream;

  @override
  Future<PlayLocalSpeechProbeResult> probe() async =>
      const PlayLocalSpeechProbeResult(
        supported: false,
        localeId: PlayLocalSpeechLimits.localeId,
        recognizerAvailable: false,
        supportsOnDeviceRecognition: false,
      );

  @override
  Future<void> start({required String sessionId}) async {
    throw const PlayLocalSpeechUnsupportedPlatformException(
      PlayLocalSpeechLimits.unsupportedPlatformPt,
    );
  }

  @override
  Future<void> finish({required String sessionId}) async {}

  @override
  Future<void> cancel({required String sessionId}) async {}

  @override
  Future<void> disposeSession() async {
    await _controller.close();
  }
}
