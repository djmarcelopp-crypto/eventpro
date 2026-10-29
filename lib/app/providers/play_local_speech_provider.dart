import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:eventpro/features/assistant/domain/play_local_speech/play_local_speech.dart';
import 'package:eventpro/features/assistant/services/macos_on_device_speech_adapter.dart';
import 'package:eventpro/features/assistant/services/speech_to_text_play_local_speech_adapter.dart';

/// App composition root for PLAY local speech (RC-MM-VOICE-001).
///
/// * macOS → MethodChannel nativo (on-device).
/// * iPhone / Android → `speech_to_text` (reconhecedor do sistema), o mesmo
///   contrato [PlayLocalSpeechPort] consumido pelo composer do DJ PRO AI.
/// * Demais plataformas → [UnsupportedPlayLocalSpeechPort] (CTA fica ausente).
final playLocalSpeechPortProvider = Provider<PlayLocalSpeechPort>((ref) {
  if (kIsWeb) return UnsupportedPlayLocalSpeechPort();
  switch (defaultTargetPlatform) {
    case TargetPlatform.macOS:
      return MacOsOnDeviceSpeechAdapter();
    case TargetPlatform.iOS:
    case TargetPlatform.android:
      return SpeechToTextPlayLocalSpeechAdapter();
    default:
      return UnsupportedPlayLocalSpeechPort();
  }
});
