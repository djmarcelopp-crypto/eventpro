import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:eventpro/features/assistant/domain/play_local_photo/play_local_photo.dart';
import 'package:eventpro/features/assistant/services/temp_play_local_photo_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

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
  const sessionId = 'plps|aaaaaaaaaaaaaaaa';
  const otherSession = 'plps|bbbbbbbbbbbbbbbb';
  const attachId = 'plph|1122334455667788';
  late Uint8List png;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('ep_photo_store_');
    store = TempPlayLocalPhotoStore(rootOverride: root);
    await store.createSession(sessionId: sessionId);
    png = await _png();
  });

  tearDown(() async {
    if (await root.exists()) {
      await root.delete(recursive: true);
    }
  });

  test('stage uses hex keys without pipe and mime extension', () async {
    await store.stageAttachment(
      sessionId: sessionId,
      attachmentId: attachId,
      mimeType: 'image/png',
      originalBytes: png,
      thumbnailPngBytes: png,
    );
    final walk = <String>[];
    await for (final e in root.list(recursive: true)) {
      walk.add(e.path);
    }
    expect(walk.any((path) => path.contains('|')), isFalse);
    expect(
      walk.any((path) => path.endsWith('${p.separator}original.png')),
      isTrue,
    );
    expect(
      walk.any((path) => path.endsWith('${p.separator}thumb.png')),
      isTrue,
    );
  });

  test('jpeg mime writes original.jpg', () async {
    await store.stageAttachment(
      sessionId: sessionId,
      attachmentId: 'plph|99aa88bb77cc66dd',
      mimeType: 'image/jpeg',
      originalBytes: png,
      thumbnailPngBytes: png,
    );
    final sessionDir = Directory(p.join(root.path, 'aaaaaaaaaaaaaaaa'));
    final attachDir = Directory(p.join(sessionDir.path, '99aa88bb77cc66dd'));
    expect(File(p.join(attachDir.path, 'original.jpg')).existsSync(), isTrue);
  });

  test('rejects invalid keys and traversal before IO', () async {
    expect(
      () => store.stageAttachment(
        sessionId: 'plps|../notvalid00000',
        attachmentId: attachId,
        mimeType: 'image/png',
        originalBytes: png,
        thumbnailPngBytes: png,
      ),
      throwsA(isA<PlayLocalPhotoInvalidIdException>()),
    );
    expect(
      () => store.stageAttachment(
        sessionId: sessionId,
        attachmentId: 'plph|AABBCCDDEEFF0011',
        mimeType: 'image/png',
        originalBytes: png,
        thumbnailPngBytes: png,
      ),
      throwsA(isA<PlayLocalPhotoInvalidIdException>()),
    );
  });

  test('delete attachment removes only copy', () async {
    await store.stageAttachment(
      sessionId: sessionId,
      attachmentId: attachId,
      mimeType: 'image/png',
      originalBytes: png,
      thumbnailPngBytes: png,
    );
    await store.deleteAttachment(sessionId: sessionId, attachmentId: attachId);
    expect(
      await store.attachmentExists(
        sessionId: sessionId,
        attachmentId: attachId,
      ),
      isFalse,
    );
  });

  test(
    'session collision retries limited without touching other session',
    () async {
      final gen = ScriptedPlayLocalPhotoIdGenerator(
        attachmentIds: const [],
        sessionIds: const [
          'plps|cccccccccccccccc',
          'plps|cccccccccccccccc',
          'plps|cccccccccccccccc',
          'plps|dddddddddddddddd',
        ],
      );
      final colliding = TempPlayLocalPhotoStore(
        rootOverride: root,
        idGenerator: gen,
      );
      await colliding.createSession(sessionId: 'plps|cccccccccccccccc');
      await Directory(p.join(root.path, 'dddddddddddddddd')).create();
      expect(
        () => colliding.createSession(sessionId: 'plps|cccccccccccccccc'),
        throwsA(isA<PlayLocalPhotoIdCollisionException>()),
      );
      expect(
        await Directory(p.join(root.path, 'aaaaaaaaaaaaaaaa')).exists(),
        isTrue,
      );
    },
  );

  test(
    'purge keeps current and recent; deletes expired and stale partial',
    () async {
      final now = DateTime.utc(2026, 7, 30, 12);
      await store.createSession(sessionId: otherSession);
      final recentDir = Directory(p.join(root.path, 'bbbbbbbbbbbbbbbb'));
      Process.runSync('touch', ['-t', '202607301000', recentDir.path]);

      final expiredId = 'plps|eeeeeeeeeeeeeeee';
      await store.createSession(sessionId: expiredId);
      final expiredDir = Directory(p.join(root.path, 'eeeeeeeeeeeeeeee'));
      Process.runSync('touch', ['-t', '202607290000', expiredDir.path]);

      final partial = File(
        p.join(root.path, 'aaaaaaaaaaaaaaaa', 'orphan.partial'),
      );
      await partial.writeAsBytes([1, 2, 3]);
      await partial.setLastModified(now.subtract(const Duration(hours: 2)));

      final report = await store.purgeOrphans(
        currentSessionId: sessionId,
        now: now,
      );
      expect(report.sessionsDeleted, greaterThanOrEqualTo(1));
      expect(
        await Directory(p.join(root.path, 'aaaaaaaaaaaaaaaa')).exists(),
        isTrue,
      );
      expect(await recentDir.exists(), isTrue);
      expect(await expiredDir.exists(), isFalse);
      expect(await partial.exists(), isFalse);
    },
  );

  test('attachment collision throws', () async {
    await store.stageAttachment(
      sessionId: sessionId,
      attachmentId: attachId,
      mimeType: 'image/png',
      originalBytes: png,
      thumbnailPngBytes: png,
    );
    expect(
      () => store.stageAttachment(
        sessionId: sessionId,
        attachmentId: attachId,
        mimeType: 'image/png',
        originalBytes: png,
        thumbnailPngBytes: png,
      ),
      throwsA(isA<PlayLocalPhotoIdCollisionException>()),
    );
  });

  test(
    'original bytes inspectable on disk without public readOriginal API',
    () async {
      await store.stageAttachment(
        sessionId: sessionId,
        attachmentId: attachId,
        mimeType: 'image/png',
        originalBytes: png,
        thumbnailPngBytes: png,
      );
      final original = File(
        p.join(
          root.path,
          'aaaaaaaaaaaaaaaa',
          '1122334455667788',
          'original.png',
        ),
      );
      expect(await original.exists(), isTrue);
      expect(await original.readAsBytes(), png);
      final thumb = await store.readThumbnailBytes(
        sessionId: sessionId,
        attachmentId: attachId,
      );
      expect(thumb, isNotEmpty);
    },
  );

  test(
    'symlink into external dir is not followed by read/delete/purge',
    () async {
      final external = await Directory.systemTemp.createTemp('ep_photo_ext_');
      final canary = File(p.join(external.path, 'canary.bin'));
      await canary.writeAsBytes(const [9, 9, 9], flush: true);
      final before = await canary.readAsBytes();
      final beforeMtime = (await canary.stat()).modified;

      final sessionDir = Directory(p.join(root.path, 'aaaaaaaaaaaaaaaa'));
      final link = Link(p.join(sessionDir.path, '1122334455667788'));
      await link.create(external.path);

      expect(
        () => store.readThumbnailBytes(
          sessionId: sessionId,
          attachmentId: attachId,
        ),
        throwsA(isA<PlayLocalPhotoStoreException>()),
      );

      await store.deleteAttachment(
        sessionId: sessionId,
        attachmentId: attachId,
      );
      expect(await canary.exists(), isTrue);
      expect(await canary.readAsBytes(), before);
      expect((await canary.stat()).modified, beforeMtime);

      // Recreate link and purge whole session.
      if (!await link.exists()) {
        await link.create(external.path);
      }
      await store.purgeSession(sessionId);
      expect(await canary.exists(), isTrue);
      expect(await canary.readAsBytes(), before);
      expect((await canary.stat()).modified, beforeMtime);

      await external.delete(recursive: true);
    },
  );
}
