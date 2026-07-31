/// RC-MM-VOICE-001 — typed speech failures.
sealed class PlayLocalSpeechException implements Exception {
  const PlayLocalSpeechException(this.message);
  final String message;

  @override
  String toString() => message;
}

final class PlayLocalSpeechPermissionDeniedException
    extends PlayLocalSpeechException {
  const PlayLocalSpeechPermissionDeniedException([super.message = '']);
}

final class PlayLocalSpeechOnDeviceUnavailableException
    extends PlayLocalSpeechException {
  const PlayLocalSpeechOnDeviceUnavailableException([super.message = '']);
}

final class PlayLocalSpeechUnsupportedPlatformException
    extends PlayLocalSpeechException {
  const PlayLocalSpeechUnsupportedPlatformException([super.message = '']);
}

final class PlayLocalSpeechBusyException extends PlayLocalSpeechException {
  const PlayLocalSpeechBusyException([super.message = '']);
}

final class PlayLocalSpeechEngineException extends PlayLocalSpeechException {
  const PlayLocalSpeechEngineException([super.message = '']);
}

final class PlayLocalSpeechTimedOutException extends PlayLocalSpeechException {
  const PlayLocalSpeechTimedOutException([super.message = '']);
}

final class PlayLocalSpeechGenericException extends PlayLocalSpeechException {
  const PlayLocalSpeechGenericException([super.message = '']);
}
