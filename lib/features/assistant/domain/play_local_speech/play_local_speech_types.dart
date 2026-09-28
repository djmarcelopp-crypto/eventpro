import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'play_local_speech_limits.dart';

/// UI status for the PLAY local speech session.
enum PlayLocalSpeechUiStatus {
  idle,
  requestingPermission,
  listening,
  processingFinalResult,
  ready,
  permissionDenied,
  onDeviceUnavailable,
  noSpeechDetected,
  timedOut,
  internalFallback,
  cancelled,
}

/// Native / adapter event kinds (wire `type` values).
enum PlayLocalSpeechEventType {
  started,
  partial,
  finalResult,
  noSpeech,
  cancelled,
  failed,
}

/// Typed event from the speech port (never carries audio).
final class PlayLocalSpeechEvent {
  const PlayLocalSpeechEvent({
    required this.sessionId,
    required this.type,
    this.text,
    this.code,
    this.message,
    this.truncated = false,
  });

  final String sessionId;
  final PlayLocalSpeechEventType type;
  final String? text;
  final String? code;
  final String? message;
  final bool truncated;

  bool get isTerminal =>
      type == PlayLocalSpeechEventType.finalResult ||
      type == PlayLocalSpeechEventType.noSpeech ||
      type == PlayLocalSpeechEventType.cancelled ||
      type == PlayLocalSpeechEventType.failed;
}

/// Probe result — must not request TCC.
final class PlayLocalSpeechProbeResult {
  const PlayLocalSpeechProbeResult({
    required this.supported,
    required this.localeId,
    required this.recognizerAvailable,
    required this.supportsOnDeviceRecognition,
    this.speechAuth = 'unknown',
    this.micAuth = 'unknown',
  });

  final bool supported;
  final String localeId;
  final bool recognizerAvailable;
  final bool supportsOnDeviceRecognition;
  final String speechAuth;
  final String micAuth;

  bool get isReadyForListen =>
      supported && recognizerAvailable && supportsOnDeviceRecognition;
}

/// Composer anchor captured by UI on explicit "Falar" tap.
final class PlayLocalSpeechComposerAnchor {
  const PlayLocalSpeechComposerAnchor({
    required this.sessionId,
    required this.textLength,
    required this.textDigest,
    required this.cursorOffset,
    required this.hasExpandedSelection,
    required this.extentOffset,
  });

  final String sessionId;
  final int textLength;
  final String textDigest;
  final int cursorOffset;
  final bool hasExpandedSelection;
  final int extentOffset;

  /// Deterministic digest of composer text (SHA-256 hex).
  static String digestOf(String text) =>
      sha256.convert(utf8.encode(text)).toString();

  static PlayLocalSpeechComposerAnchor capture({
    required String sessionId,
    required String text,
    required int baseOffset,
    required int extentOffset,
  }) {
    final length = text.length;
    final hasExpanded = baseOffset != extentOffset;
    final cursor = hasExpanded
        ? extentOffset.clamp(0, length)
        : baseOffset.clamp(0, length);
    return PlayLocalSpeechComposerAnchor(
      sessionId: sessionId,
      textLength: length,
      textDigest: digestOf(text),
      cursorOffset: cursor,
      hasExpandedSelection: hasExpanded,
      extentOffset: extentOffset.clamp(0, length),
    );
  }
}

/// Typed instruction for the presentation layer (no TextEditingController).
final class PlayLocalSpeechComposerEdit {
  const PlayLocalSpeechComposerEdit({
    required this.sessionId,
    required this.insertText,
    required this.insertionOffset,
    required this.truncated,
  });

  final String sessionId;
  final String insertText;
  final int insertionOffset;
  final bool truncated;
}

/// Sanitize + optionally truncate final/partial transcript text.
({String text, bool truncated}) sanitizeSpeechText(String raw) {
  final buf = StringBuffer();
  for (final rune in raw.runes) {
    if (rune == 0) continue;
    if (rune < 0x20 && rune != 0x09 && rune != 0x0A && rune != 0x0D) continue;
    if (rune == 0x7F) continue;
    buf.writeCharCode(rune);
  }
  var text = buf.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
  var truncated = false;
  if (text.runes.length > PlayLocalSpeechLimits.maxFinalScalars) {
    truncated = true;
    text = String.fromCharCodes(
      text.runes.take(PlayLocalSpeechLimits.maxFinalScalars),
    ).trim();
  }
  return (text: text, truncated: truncated);
}

/// Resolve insertion offset for a final edit given live composer state.
int resolveSpeechInsertionOffset({
  required PlayLocalSpeechComposerAnchor anchor,
  required String currentText,
  required int currentCursor,
}) {
  final length = currentText.length;
  final unchanged =
      currentText.length == anchor.textLength &&
      PlayLocalSpeechComposerAnchor.digestOf(currentText) == anchor.textDigest;
  if (!unchanged) {
    if (currentCursor >= 0 && currentCursor <= length) return currentCursor;
    return length;
  }
  if (anchor.hasExpandedSelection) {
    return anchor.extentOffset.clamp(0, length);
  }
  if (anchor.cursorOffset >= 0 && anchor.cursorOffset <= length) {
    return anchor.cursorOffset;
  }
  return length;
}

/// Insert [insert] at [offset], normalizing space junctions.
///
/// Returns the new text and the caret placed after the inserted content
/// (including any join spaces added on the left).
({String text, int caretOffset}) applySpeechInsertion({
  required String original,
  required int offset,
  required String insert,
}) {
  final o = offset.clamp(0, original.length);
  final left = original.substring(0, o);
  final right = original.substring(o);
  final mid = insert;
  final leftJoin =
      left.isNotEmpty &&
          !left.endsWith(' ') &&
          mid.isNotEmpty &&
          !mid.startsWith(' ')
      ? ' '
      : '';
  final rightJoin =
      right.isNotEmpty &&
          !right.startsWith(' ') &&
          mid.isNotEmpty &&
          !mid.endsWith(' ')
      ? ' '
      : '';
  final text = '$left$leftJoin$mid$rightJoin$right';
  final caretOffset = left.length + leftJoin.length + mid.length;
  return (text: text, caretOffset: caretOffset);
}
