import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:eventpro/features/assistant/domain/play_local_speech/play_local_speech.dart';
import 'package:eventpro/features/assistant/services/macos_on_device_speech_adapter.dart';

/// App composition root for PLAY local speech (RC-MM-VOICE-001).
///
/// Non-macOS receives [UnsupportedPlayLocalSpeechPort] — CTA stays absent.
final playLocalSpeechPortProvider = Provider<PlayLocalSpeechPort>((ref) {
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.macOS) {
    return MacOsOnDeviceSpeechAdapter();
  }
  return UnsupportedPlayLocalSpeechPort();
});
