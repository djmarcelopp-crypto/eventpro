import 'play_local_photo_errors.dart';
import 'play_local_photo_id_generator.dart';
import 'play_local_photo_limits.dart';

/// Immutable local photo attachment metadata (no bytes / paths / filenames).
class PlayLocalPhotoAttachment {
  factory PlayLocalPhotoAttachment({
    required String attachmentId,
    String? draftId,
    String? messageId,
    required String mimeType,
    required int byteLength,
    required int widthPx,
    required int heightPx,
    required DateTime createdAt,
  }) {
    playLocalPhotoAttachmentStorageKey(attachmentId);
    final draft = _normalizeBoundId(draftId);
    final message = _normalizeBoundId(messageId);
    if ((draft == null) == (message == null)) {
      throw ArgumentError('exactly one of draftId/messageId required');
    }
    if (mimeType != 'image/jpeg' && mimeType != 'image/png') {
      throw const PlayLocalPhotoValidationException(
        PlayLocalPhotoLimits.genericAttachFailurePt,
      );
    }
    if (byteLength <= 0 || byteLength > PlayLocalPhotoLimits.maxBytes) {
      throw const PlayLocalPhotoValidationException(
        PlayLocalPhotoLimits.genericAttachFailurePt,
      );
    }
    if (widthPx <= 0 ||
        heightPx <= 0 ||
        widthPx > PlayLocalPhotoLimits.maxEdgePx ||
        heightPx > PlayLocalPhotoLimits.maxEdgePx ||
        widthPx * heightPx > PlayLocalPhotoLimits.maxTotalPixels) {
      throw const PlayLocalPhotoValidationException(
        PlayLocalPhotoLimits.dimensionsTooLargePt,
      );
    }
    return PlayLocalPhotoAttachment._(
      attachmentId: attachmentId,
      draftId: draft,
      messageId: message,
      mimeType: mimeType,
      byteLength: byteLength,
      widthPx: widthPx,
      heightPx: heightPx,
      createdAt: createdAt.toUtc(),
    );
  }

  const PlayLocalPhotoAttachment._({
    required this.attachmentId,
    required this.draftId,
    required this.messageId,
    required this.mimeType,
    required this.byteLength,
    required this.widthPx,
    required this.heightPx,
    required this.createdAt,
  });

  final String attachmentId;
  final String? draftId;
  final String? messageId;
  final String mimeType;
  final int byteLength;
  final int widthPx;
  final int heightPx;
  final DateTime createdAt;

  /// Always false in RC-MM-PHOTO-001.
  bool get interpretedByPlay => false;

  PlayLocalPhotoAttachment boundToMessage(String messageId) {
    if (this.messageId != null) {
      throw StateError('already bound to message');
    }
    return PlayLocalPhotoAttachment(
      attachmentId: attachmentId,
      messageId: messageId,
      mimeType: mimeType,
      byteLength: byteLength,
      widthPx: widthPx,
      heightPx: heightPx,
      createdAt: createdAt,
    );
  }

  /// Allowlisted structural map — never bytes/path/filename/EXIF.
  Map<String, Object?> toDeterministicMap() => {
    'attachmentId': attachmentId,
    'hasDraftId': draftId != null,
    'hasMessageId': messageId != null,
    'mimeType': mimeType,
    'byteLength': byteLength,
    'widthPx': widthPx,
    'heightPx': heightPx,
    'interpretedByPlay': false,
    'hasBytes': false,
    'hasPath': false,
    'hasOriginalFilename': false,
    'hasExif': false,
  };

  static String? _normalizeBoundId(String? value) {
    if (value == null) return null;
    final trimmed = value.trim();
    if (trimmed.isEmpty) return null;
    return trimmed;
  }
}
