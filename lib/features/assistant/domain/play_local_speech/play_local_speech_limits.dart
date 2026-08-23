/// RC-MM-VOICE-001 — closed limits (immutable public constants).
abstract final class PlayLocalSpeechLimits {
  static const String localeId = 'pt-BR';
  static const Duration maxListen = Duration(seconds: 60);
  static const Duration initialSilence = Duration(seconds: 8);
  static const Duration finishWait = Duration(seconds: 5);
  static const int maxFinalScalars = 2000;

  static const String methodChannelName = 'eventpro/play_local_speech';

  static const String permissionDeniedPt =
      'Permissão de microfone ou Speech Recognition negada.';
  static const String onDeviceUnavailablePt =
      'Reconhecimento de fala local indisponível neste Mac.';
  static const String noSpeechDetectedPt =
      'Nenhuma fala foi detectada. Tente novamente.';
  static const String timedOutPt =
      'O reconhecimento demorou demais. Tente novamente.';
  static const String engineFailedPt =
      'Não foi possível iniciar a captura de áudio.';
  static const String unsupportedPlatformPt =
      'Fala local do DJ PRO AI está disponível apenas no macOS.';
  static const String busyPt = 'Já existe uma sessão de fala em andamento.';
  static const String genericFailedPt =
      'Não foi possível reconhecer a fala. Tente novamente.';
}
