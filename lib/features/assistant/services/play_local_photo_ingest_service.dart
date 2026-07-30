import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:eventpro/core/media/utils/app_image_validator.dart';

import '../domain/play_local_photo/play_local_photo.dart';

/// Validates, decodes descriptors, builds thumbnail, stages via store.
class PlayLocalPhotoIngestService {
  PlayLocalPhotoIngestService({
    required this._store,
    required this._idGenerator,
    DateTime Function()? clock,
    this.geometryReader,
    this.thumbnailEncoder,
  }) : _clock = clock ?? DateTime.now;

  final PlayLocalPhotoStorePort _store;
  final PlayLocalPhotoIdGenerator _idGenerator;
  final DateTime Function() _clock;

  /// Optional override for tests (oversized geometry without huge buffers).
  final Future<({int width, int height})> Function(Uint8List bytes)?
  geometryReader;

  /// Optional override for tests (thumbnail encode failure paths).
  final Future<Uint8List> Function(Uint8List bytes)? thumbnailEncoder;

  /// Full ingest for a pick. Does not mutate an existing draft.
  Future<PlayLocalPhotoAttachment> ingest({
    required String sessionId,
    required String draftId,
    required PlayLocalPhotoPickResult pick,
  }) async {
    final bytes = pick.bytes;
    final validation = await AppImageValidator.validate(bytes);
    if (!validation.isValid) {
      throw PlayLocalPhotoValidationException(
        validation.errorMessage ?? PlayLocalPhotoLimits.genericAttachFailurePt,
      );
    }

    final mime = _mimeFromSignature(bytes);
    final geometryReader = this.geometryReader ?? _readGeometry;
    final geometry = await geometryReader(bytes);
    if (geometry.width > PlayLocalPhotoLimits.maxEdgePx ||
        geometry.height > PlayLocalPhotoLimits.maxEdgePx ||
        geometry.width * geometry.height >
            PlayLocalPhotoLimits.maxTotalPixels) {
      throw const PlayLocalPhotoValidationException(
        PlayLocalPhotoLimits.dimensionsTooLargePt,
      );
    }

    final encodeThumb = thumbnailEncoder ?? _encodeThumbnailPng;
    final thumbBytes = await encodeThumb(bytes);

    String? attachmentId;
    Object? lastError;
    for (var i = 0; i < PlayLocalPhotoLimits.maxIdCollisionRetries; i++) {
      attachmentId = _idGenerator.nextAttachmentId();
      try {
        await _store.stageAttachment(
          sessionId: sessionId,
          attachmentId: attachmentId,
          mimeType: mime,
          originalBytes: bytes,
          thumbnailPngBytes: thumbBytes,
        );
        lastError = null;
        break;
      } on PlayLocalPhotoIdCollisionException catch (e) {
        lastError = e;
        attachmentId = null;
      }
    }
    if (attachmentId == null) {
      throw lastError ?? const PlayLocalPhotoIdCollisionException();
    }

    final exists = await _store.attachmentExists(
      sessionId: sessionId,
      attachmentId: attachmentId,
    );
    if (!exists) {
      throw const PlayLocalPhotoStoreException(
        PlayLocalPhotoLimits.genericAttachFailurePt,
      );
    }

    // Integrity: thumbnail must be readable.
    final thumbCheck = await _store.readThumbnailBytes(
      sessionId: sessionId,
      attachmentId: attachmentId,
    );
    if (thumbCheck.isEmpty) {
      await _store.deleteAttachment(
        sessionId: sessionId,
        attachmentId: attachmentId,
      );
      throw const PlayLocalPhotoStoreException(
        PlayLocalPhotoLimits.corruptImagePt,
      );
    }

    return PlayLocalPhotoAttachment(
      attachmentId: attachmentId,
      draftId: draftId,
      mimeType: mime,
      byteLength: bytes.length,
      widthPx: geometry.width,
      heightPx: geometry.height,
      createdAt: _clock().toUtc(),
    );
  }

  String _mimeFromSignature(Uint8List bytes) {
    if (bytes.length >= 3 &&
        bytes[0] == 0xFF &&
        bytes[1] == 0xD8 &&
        bytes[2] == 0xFF) {
      return 'image/jpeg';
    }
    if (bytes.length >= 4 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47) {
      return 'image/png';
    }
    throw const PlayLocalPhotoValidationException(
      AppImageValidator.unsupportedFormatMessage,
    );
  }

  Future<({int width, int height})> _readGeometry(Uint8List bytes) async {
    ui.ImmutableBuffer? buffer;
    ui.ImageDescriptor? descriptor;
    try {
      buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
      descriptor = await ui.ImageDescriptor.encoded(buffer);
      final width = descriptor.width;
      final height = descriptor.height;
      if (width <= 0 || height <= 0) {
        throw const PlayLocalPhotoDecodeException(
          PlayLocalPhotoLimits.corruptImagePt,
        );
      }
      return (width: width, height: height);
    } on PlayLocalPhotoException {
      rethrow;
    } catch (_) {
      throw const PlayLocalPhotoDecodeException(
        PlayLocalPhotoLimits.corruptImagePt,
      );
    } finally {
      descriptor?.dispose();
      buffer?.dispose();
    }
  }

  Future<Uint8List> _encodeThumbnailPng(Uint8List bytes) async {
    ui.ImmutableBuffer? buffer;
    ui.ImageDescriptor? descriptor;
    ui.Codec? codec;
    ui.Image? image;
    try {
      buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
      descriptor = await ui.ImageDescriptor.encoded(buffer);
      final w = descriptor.width;
      final h = descriptor.height;
      var targetW = w;
      var targetH = h;
      final maxEdge = PlayLocalPhotoLimits.thumbnailMaxEdgePx;
      if (w >= h && w > maxEdge) {
        targetW = maxEdge;
        targetH = ((h * maxEdge) / w).round().clamp(1, maxEdge);
      } else if (h > w && h > maxEdge) {
        targetH = maxEdge;
        targetW = ((w * maxEdge) / h).round().clamp(1, maxEdge);
      }
      codec = await descriptor.instantiateCodec(
        targetWidth: targetW,
        targetHeight: targetH,
      );
      final frame = await codec.getNextFrame();
      image = frame.image;
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) {
        throw const PlayLocalPhotoDecodeException(
          PlayLocalPhotoLimits.corruptImagePt,
        );
      }
      return byteData.buffer.asUint8List(
        byteData.offsetInBytes,
        byteData.lengthInBytes,
      );
    } on PlayLocalPhotoException {
      rethrow;
    } catch (_) {
      throw const PlayLocalPhotoDecodeException(
        PlayLocalPhotoLimits.corruptImagePt,
      );
    } finally {
      image?.dispose();
      codec?.dispose();
      descriptor?.dispose();
      buffer?.dispose();
    }
  }
}
