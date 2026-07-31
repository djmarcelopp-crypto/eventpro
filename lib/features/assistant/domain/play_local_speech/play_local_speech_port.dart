import 'play_local_speech_types.dart';

/// Port for PLAY local on-device speech recognition.
///
/// Implementations must never persist audio or call remote STT APIs.
abstract interface class PlayLocalSpeechPort {
  /// Whether this port can drive recognition on the current platform.
  bool get isPlatformSupported;

  /// Capability probe — must not request microphone/speech TCC.
  Future<PlayLocalSpeechProbeResult> probe();

  /// Start a listen session. [sessionId] is owned by Dart.
  Future<void> start({required String sessionId});

  /// End audio input and wait for a terminal final (native finish).
  Future<void> finish({required String sessionId});

  /// Abort immediately; must not produce a composer edit.
  Future<void> cancel({required String sessionId});

  /// Tear down native resources.
  Future<void> disposeSession();

  /// Stream of typed events (session-scoped).
  Stream<PlayLocalSpeechEvent> get events;
}
