import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:eventpro/features/assistant/domain/play_local_photo/play_local_photo.dart';
import 'package:flutter_test/flutter_test.dart';

Future<Uint8List> makeTinyPng({int width = 8, int height = 8}) async {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  canvas.drawRect(
    ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
    ui.Paint()..color = const ui.Color(0xFF336699),
  );
  final picture = recorder.endRecording();
  final image = await picture.toImage(width, height);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  picture.dispose();
  if (bytes == null) {
    fail('failed to encode test png');
  }
  return bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes);
}

void main() {
  group('PlayLocalPhotoAttachment', () {
    test('valid factory and deterministic map anti-leak', () {
      final a = PlayLocalPhotoAttachment(
        attachmentId: 'plph|1122334455667788',
        draftId: 'draft-1',
        mimeType: 'image/jpeg',
        byteLength: 1200,
        widthPx: 100,
        heightPx: 80,
        createdAt: DateTime.utc(2026, 7, 30),
      );
      expect(a.interpretedByPlay, isFalse);
      final map = a.toDeterministicMap();
      expect(map['attachmentId'], 'plph|1122334455667788');
      expect(map['hasBytes'], isFalse);
      expect(map['hasPath'], isFalse);
      expect(map['hasOriginalFilename'], isFalse);
      expect(map['hasExif'], isFalse);
      expect(map['mimeType'], 'image/jpeg');
      expect(RegExp(r'[/\\]').hasMatch('${map['attachmentId']}'), isFalse);
    });

    test('rejects both or neither draft/message', () {
      expect(
        () => PlayLocalPhotoAttachment(
          attachmentId: 'plph|1122334455667788',
          mimeType: 'image/png',
          byteLength: 10,
          widthPx: 1,
          heightPx: 1,
          createdAt: DateTime.utc(2026, 7, 30),
        ),
        throwsArgumentError,
      );
    });

    test('rejects empty and whitespace draft/message ids', () {
      expect(
        () => PlayLocalPhotoAttachment(
          attachmentId: 'plph|1122334455667788',
          draftId: '   ',
          mimeType: 'image/png',
          byteLength: 10,
          widthPx: 1,
          heightPx: 1,
          createdAt: DateTime.utc(2026, 7, 30),
        ),
        throwsArgumentError,
      );
      expect(
        () => PlayLocalPhotoAttachment(
          attachmentId: 'plph|1122334455667788',
          draftId: '',
          mimeType: 'image/png',
          byteLength: 10,
          widthPx: 1,
          heightPx: 1,
          createdAt: DateTime.utc(2026, 7, 30),
        ),
        throwsArgumentError,
      );
      expect(
        () => PlayLocalPhotoAttachment(
          attachmentId: 'plph|1122334455667788',
          draftId: 'd1',
          messageId: 'u-1',
          mimeType: 'image/png',
          byteLength: 10,
          widthPx: 1,
          heightPx: 1,
          createdAt: DateTime.utc(2026, 7, 30),
        ),
        throwsArgumentError,
      );
      // Empty draft is treated as absent; message alone is valid.
      final onlyMessage = PlayLocalPhotoAttachment(
        attachmentId: 'plph|1122334455667788',
        draftId: '',
        messageId: 'u-1',
        mimeType: 'image/png',
        byteLength: 10,
        widthPx: 1,
        heightPx: 1,
        createdAt: DateTime.utc(2026, 7, 30),
      );
      expect(onlyMessage.messageId, 'u-1');
      expect(onlyMessage.draftId, isNull);
    });

    test('boundToMessage rejects whitespace via validated factory', () {
      final a = PlayLocalPhotoAttachment(
        attachmentId: 'plph|1122334455667788',
        draftId: 'd1',
        mimeType: 'image/png',
        byteLength: 10,
        widthPx: 1,
        heightPx: 1,
        createdAt: DateTime.utc(2026, 7, 30),
      );
      expect(() => a.boundToMessage('  '), throwsArgumentError);
      expect(() => a.boundToMessage(''), throwsArgumentError);
      final b = a.boundToMessage(' u-2 ');
      expect(b.messageId, 'u-2');
      expect(b.draftId, isNull);
    });

    test('rejects dimensions above 8192 and above 40MP', () {
      expect(
        () => PlayLocalPhotoAttachment(
          attachmentId: 'plph|1122334455667788',
          draftId: 'd1',
          mimeType: 'image/png',
          byteLength: 10,
          widthPx: 8193,
          heightPx: 10,
          createdAt: DateTime.utc(2026, 7, 30),
        ),
        throwsA(isA<PlayLocalPhotoValidationException>()),
      );
      expect(
        () => PlayLocalPhotoAttachment(
          attachmentId: 'plph|1122334455667788',
          draftId: 'd1',
          mimeType: 'image/png',
          byteLength: 10,
          widthPx: 8000,
          heightPx: 5001,
          createdAt: DateTime.utc(2026, 7, 30),
        ),
        throwsA(isA<PlayLocalPhotoValidationException>()),
      );
    });

    test('storage keys reject pipe and traversal', () {
      expect(
        playLocalPhotoAttachmentStorageKey('plph|aabbccddeeff0011'),
        'aabbccddeeff0011',
      );
      expect(
        () => playLocalPhotoAttachmentStorageKey('plph|AABBCCDDEEFF0011'),
        throwsA(isA<PlayLocalPhotoInvalidIdException>()),
      );
      expect(
        () => playLocalPhotoSessionStorageKey('plps|../evil'),
        throwsA(isA<PlayLocalPhotoInvalidIdException>()),
      );
      expect(playLocalPhotoExtensionForMime('image/jpeg'), 'jpg');
      expect(playLocalPhotoExtensionForMime('image/png'), 'png');
    });

    test('secure ids never use bytes and differ across calls', () {
      final gen = SecurePlayLocalPhotoIdGenerator();
      final a = gen.nextAttachmentId();
      final b = gen.nextAttachmentId();
      expect(a, startsWith('plph|'));
      expect(b, startsWith('plph|'));
      expect(a, isNot(b));
      expect(a.contains('|'), isTrue);
      final key = playLocalPhotoAttachmentStorageKey(a);
      expect(key.contains('|'), isFalse);
      expect(key.length, 16);
    });
  });
}
