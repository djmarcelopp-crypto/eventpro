import 'dart:typed_data';

/// App-owned temporary photo store (original + sanitized thumbnail).
///
/// Public ports accept domain ids only — never arbitrary filesystem paths.
/// Original bytes are never exposed through this port.
abstract class PlayLocalPhotoStorePort {
  /// Ensures session directory exists; retries on directory collision.
  Future<String> createSession({required String sessionId});

  /// Atomically writes original + thumb under the session.
  ///
  /// Fails if [attachmentId] already exists (collision).
  Future<void> stageAttachment({
    required String sessionId,
    required String attachmentId,
    required String mimeType,
    required Uint8List originalBytes,
    required Uint8List thumbnailPngBytes,
  });

  Future<Uint8List> readThumbnailBytes({
    required String sessionId,
    required String attachmentId,
  });

  Future<bool> attachmentExists({
    required String sessionId,
    required String attachmentId,
  });

  Future<void> deleteAttachment({
    required String sessionId,
    required String attachmentId,
  });

  Future<void> purgeSession(String sessionId);

  /// Removes expired foreign sessions and stale `.partial` files.
  Future<PlayLocalPhotoPurgeReport> purgeOrphans({
    required String currentSessionId,
    required DateTime now,
  });
}

class PlayLocalPhotoPurgeReport {
  const PlayLocalPhotoPurgeReport({
    required this.sessionsDeleted,
    required this.partialsDeleted,
  });

  final int sessionsDeleted;
  final int partialsDeleted;
}
