import 'dart:math';

import 'play_local_photo_errors.dart';
import 'play_local_photo_limits.dart';

/// Generates opaque public ids (`plph|hex16` / `plps|hex16`).
///
/// Never derives material from image bytes, path, filename, EXIF, or timestamp.
abstract class PlayLocalPhotoIdGenerator {
  String nextAttachmentId();
  String nextSessionId();
}

final class SecurePlayLocalPhotoIdGenerator
    implements PlayLocalPhotoIdGenerator {
  SecurePlayLocalPhotoIdGenerator({Random? secureRandom})
    : _random = secureRandom ?? Random.secure();

  final Random _random;

  @override
  String nextAttachmentId() => 'plph|${_hex16()}';

  @override
  String nextSessionId() => 'plps|${_hex16()}';

  String _hex16() {
    final bytes = List<int>.generate(8, (_) => _random.nextInt(256));
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }
}

/// Test double with scripted ids (collision control).
final class ScriptedPlayLocalPhotoIdGenerator
    implements PlayLocalPhotoIdGenerator {
  ScriptedPlayLocalPhotoIdGenerator({
    required List<String> attachmentIds,
    required List<String> sessionIds,
  }) : _attachments = List<String>.of(attachmentIds),
       _sessions = List<String>.of(sessionIds);

  final List<String> _attachments;
  final List<String> _sessions;
  int _a = 0;
  int _s = 0;

  @override
  String nextAttachmentId() {
    if (_a >= _attachments.length) {
      throw const PlayLocalPhotoIdCollisionException();
    }
    return _attachments[_a++];
  }

  @override
  String nextSessionId() {
    if (_s >= _sessions.length) {
      throw const PlayLocalPhotoIdCollisionException();
    }
    return _sessions[_s++];
  }
}

final RegExp playLocalPhotoHex16 = RegExp(r'^[0-9a-f]{16}$');

bool isPlayLocalPhotoHex16(String value) => playLocalPhotoHex16.hasMatch(value);

/// Public id → filesystem storage key (hex16 only). Never use `|` on disk.
String playLocalPhotoAttachmentStorageKey(String attachmentId) {
  final match = RegExp(r'^plph\|([0-9a-f]{16})$').firstMatch(attachmentId);
  if (match == null) {
    throw const PlayLocalPhotoInvalidIdException();
  }
  return match.group(1)!;
}

String playLocalPhotoSessionStorageKey(String sessionId) {
  final match = RegExp(r'^plps\|([0-9a-f]{16})$').firstMatch(sessionId);
  if (match == null) {
    throw const PlayLocalPhotoInvalidIdException();
  }
  return match.group(1)!;
}

String playLocalPhotoExtensionForMime(String mimeType) {
  switch (mimeType) {
    case 'image/jpeg':
      return 'jpg';
    case 'image/png':
      return 'png';
    default:
      throw const PlayLocalPhotoValidationException(
        PlayLocalPhotoLimits.genericAttachFailurePt,
      );
  }
}

void assertPlayLocalPhotoStorageKey(String key) {
  if (!isPlayLocalPhotoHex16(key)) {
    throw const PlayLocalPhotoInvalidIdException();
  }
}
