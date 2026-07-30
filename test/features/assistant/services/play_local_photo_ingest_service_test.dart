import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:eventpro/core/media/utils/app_image_validator.dart';
import 'package:eventpro/features/assistant/domain/play_local_photo/play_local_photo.dart';
import 'package:eventpro/features/assistant/services/play_local_photo_ingest_service.dart';
import 'package:eventpro/features/assistant/services/temp_play_local_photo_store.dart';
import 'package:flutter_test/flutter_test.dart';

Future<Uint8List> _png() async {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  canvas.drawRect(
    const ui.Rect.fromLTWH(0, 0, 8, 8),
    ui.Paint()..color = const ui.Color(0xFF336699),
  );
  final picture = recorder.endRecording();
  final image = await picture.toImage(8, 8);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return bytes!.buffer.asUint8List();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory root;
  late TempPlayLocalPhotoStore store;
  late PlayLocalPhotoIngestService ingest;
  const sessionId = 'plps|aaaaaaaaaaaaaaaa';
  late Uint8List png;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('ep_photo_ingest_');
    store = TempPlayLocalPhotoStore(rootOverride: root);
    await store.createSession(sessionId: sessionId);
    ingest = PlayLocalPhotoIngestService(
      store: store,
      idGenerator: SecurePlayLocalPhotoIdGenerator(),
      clock: () => DateTime.utc(2026, 7, 30, 15),
    );
    png = await _png();
  });

  tearDown(() async {
    if (await root.exists()) await root.delete(recursive: true);
  });

  test('ingests valid PNG and stages thumb without EXIF path leaks', () async {
    final att = await ingest.ingest(
      sessionId: sessionId,
      draftId: 'draft-1',
      pick: PlayLocalPhotoPickResult(bytes: png, suggestedExtension: 'png'),
    );
    expect(att.mimeType, 'image/png');
    expect(att.attachmentId, startsWith('plph|'));
    final map = att.toDeterministicMap();
    expect(map['hasPath'], isFalse);
    final thumb = await store.readThumbnailBytes(
      sessionId: sessionId,
      attachmentId: att.attachmentId,
    );
    expect(thumb.length, greaterThan(8));
    expect(thumb[0], 0x89);
    expect(thumb[1], 0x50);
  });

  test('false extension still validates by signature', () async {
    final att = await ingest.ingest(
      sessionId: sessionId,
      draftId: 'draft-2',
      pick: PlayLocalPhotoPickResult(bytes: png, suggestedExtension: 'jpg'),
    );
    expect(att.mimeType, 'image/png');
  });

  test('invalid signature rejected', () async {
    expect(
      () => ingest.ingest(
        sessionId: sessionId,
        draftId: 'draft-3',
        pick: PlayLocalPhotoPickResult(
          bytes: Uint8List.fromList([1, 2, 3, 4, 5, 6, 7, 8]),
          suggestedExtension: 'png',
        ),
      ),
      throwsA(isA<PlayLocalPhotoValidationException>()),
    );
  });

  test('oversize rejected', () async {
    final huge = Uint8List(AppImageValidator.maxBytes + 1);
    huge[0] = 0x89;
    huge[1] = 0x50;
    huge[2] = 0x4E;
    huge[3] = 0x47;
    expect(
      () => ingest.ingest(
        sessionId: sessionId,
        draftId: 'draft-4',
        pick: PlayLocalPhotoPickResult(bytes: huge, suggestedExtension: 'png'),
      ),
      throwsA(isA<PlayLocalPhotoValidationException>()),
    );
  });

  test('corrupt decode rejected', () async {
    final bad = Uint8List.fromList([
      0x89,
      0x50,
      0x4E,
      0x47,
      0x0D,
      0x0A,
      0x1A,
      0x0A,
      0x00,
      0x00,
      0x00,
      0x0D,
      0x49,
      0x48,
      0x44,
      0x52,
    ]);
    expect(
      () => ingest.ingest(
        sessionId: sessionId,
        draftId: 'draft-5',
        pick: PlayLocalPhotoPickResult(bytes: bad, suggestedExtension: 'png'),
      ),
      throwsA(isA<PlayLocalPhotoException>()),
    );
  });

  test('id independent of bytes and differs on retry', () async {
    final a = await ingest.ingest(
      sessionId: sessionId,
      draftId: 'd1',
      pick: PlayLocalPhotoPickResult(bytes: png, suggestedExtension: 'png'),
    );
    final b = await ingest.ingest(
      sessionId: sessionId,
      draftId: 'd2',
      pick: PlayLocalPhotoPickResult(bytes: png, suggestedExtension: 'png'),
    );
    expect(a.attachmentId, isNot(b.attachmentId));
  });

  test('controlled collision retries then succeeds', () async {
    final gen = ScriptedPlayLocalPhotoIdGenerator(
      attachmentIds: const ['plph|1111111111111111', 'plph|2222222222222222'],
      sessionIds: const [],
    );
    await store.stageAttachment(
      sessionId: sessionId,
      attachmentId: 'plph|1111111111111111',
      mimeType: 'image/png',
      originalBytes: png,
      thumbnailPngBytes: png,
    );
    final service = PlayLocalPhotoIngestService(
      store: store,
      idGenerator: gen,
      clock: () => DateTime.utc(2026, 7, 30),
    );
    final att = await service.ingest(
      sessionId: sessionId,
      draftId: 'd',
      pick: PlayLocalPhotoPickResult(bytes: png, suggestedExtension: 'png'),
    );
    expect(att.attachmentId, 'plph|2222222222222222');
  });

  test('exhausted collision fails without wiping session', () async {
    final gen = ScriptedPlayLocalPhotoIdGenerator(
      attachmentIds: const [
        'plph|3333333333333333',
        'plph|3333333333333333',
        'plph|3333333333333333',
      ],
      sessionIds: const [],
    );
    await store.stageAttachment(
      sessionId: sessionId,
      attachmentId: 'plph|3333333333333333',
      mimeType: 'image/png',
      originalBytes: png,
      thumbnailPngBytes: png,
    );
    final service = PlayLocalPhotoIngestService(
      store: store,
      idGenerator: gen,
      clock: () => DateTime.utc(2026, 7, 30),
    );
    expect(
      () => service.ingest(
        sessionId: sessionId,
        draftId: 'd',
        pick: PlayLocalPhotoPickResult(bytes: png, suggestedExtension: 'png'),
      ),
      throwsA(isA<PlayLocalPhotoIdCollisionException>()),
    );
    expect(
      await store.attachmentExists(
        sessionId: sessionId,
        attachmentId: 'plph|3333333333333333',
      ),
      isTrue,
    );
  });

  test('dimensions above 8192 rejected via geometry', () async {
    final service = PlayLocalPhotoIngestService(
      store: store,
      idGenerator: SecurePlayLocalPhotoIdGenerator(),
      clock: () => DateTime.utc(2026, 7, 30),
      geometryReader: (_) async => (width: 8193, height: 10),
    );
    expect(
      () => service.ingest(
        sessionId: sessionId,
        draftId: 'd-edge',
        pick: PlayLocalPhotoPickResult(bytes: png, suggestedExtension: 'png'),
      ),
      throwsA(isA<PlayLocalPhotoValidationException>()),
    );
  });

  test('pixels above 40MP rejected via geometry', () async {
    final service = PlayLocalPhotoIngestService(
      store: store,
      idGenerator: SecurePlayLocalPhotoIdGenerator(),
      clock: () => DateTime.utc(2026, 7, 30),
      geometryReader: (_) async => (width: 8000, height: 5001),
    );
    expect(
      () => service.ingest(
        sessionId: sessionId,
        draftId: 'd-mp',
        pick: PlayLocalPhotoPickResult(bytes: png, suggestedExtension: 'png'),
      ),
      throwsA(isA<PlayLocalPhotoValidationException>()),
    );
  });

  test('thumbnail re-encoded as PNG without EXIF markers', () async {
    final att = await ingest.ingest(
      sessionId: sessionId,
      draftId: 'd-exif',
      pick: PlayLocalPhotoPickResult(bytes: png, suggestedExtension: 'png'),
    );
    final thumb = await store.readThumbnailBytes(
      sessionId: sessionId,
      attachmentId: att.attachmentId,
    );
    expect(thumb[0], 0x89);
    expect(thumb[1], 0x50);
    // JPEG APP1/EXIF marker must not appear in re-encoded PNG thumb.
    for (var i = 0; i < thumb.length - 1; i++) {
      expect(thumb[i] == 0xFF && thumb[i + 1] == 0xE1, isFalse);
    }
    final asString = String.fromCharCodes(thumb);
    expect(asString.contains('Exif'), isFalse);
  });
}
