import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:eventpro/features/assistant/domain/play_ai_disclosure_consent/play_ai_disclosure_consent.dart';
import 'package:eventpro/features/assistant/domain/play_local_photo/play_local_photo.dart';
import 'package:eventpro/features/assistant/presentation/play/play_conversation_controller.dart';
import 'package:eventpro/features/assistant/presentation/play/play_conversation_types.dart';
import 'package:eventpro/features/assistant/presentation/play/play_widgets.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:eventpro/features/assistant/services/play_local_photo_ingest_service.dart';
import 'package:eventpro/features/assistant/services/temp_play_local_photo_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

class _FakePicker implements PlayLocalPhotoPickerPort {
  _FakePicker(this._results);
  final List<PlayLocalPhotoPickResult?> _results;
  int calls = 0;
  @override
  Future<PlayLocalPhotoPickResult?> pick() async {
    if (calls >= _results.length) return null;
    return _results[calls++];
  }
}

class _DeferredPicker implements PlayLocalPhotoPickerPort {
  final Completer<PlayLocalPhotoPickResult?> completer =
      Completer<PlayLocalPhotoPickResult?>();
  @override
  Future<PlayLocalPhotoPickResult?> pick() => completer.future;
}

/// In-memory store for widget tests — avoids dart:io hangs under fake async.
class _MemoryPhotoStore implements PlayLocalPhotoStorePort {
  final Map<String, Map<String, ({Uint8List original, Uint8List thumb})>>
  _sessions = {};
  int thumbReads = 0;
  bool failThumbAfterIntegrityRead = false;

  @override
  Future<String> createSession({required String sessionId}) async {
    playLocalPhotoSessionStorageKey(sessionId);
    _sessions.putIfAbsent(sessionId, () => {});
    return sessionId;
  }

  @override
  Future<void> stageAttachment({
    required String sessionId,
    required String attachmentId,
    required String mimeType,
    required Uint8List originalBytes,
    required Uint8List thumbnailPngBytes,
  }) async {
    playLocalPhotoAttachmentStorageKey(attachmentId);
    final session = _sessions[sessionId];
    if (session == null) {
      throw const PlayLocalPhotoStoreException(
        PlayLocalPhotoLimits.genericAttachFailurePt,
      );
    }
    if (session.containsKey(attachmentId)) {
      throw const PlayLocalPhotoIdCollisionException();
    }
    session[attachmentId] = (original: originalBytes, thumb: thumbnailPngBytes);
  }

  @override
  Future<Uint8List> readThumbnailBytes({
    required String sessionId,
    required String attachmentId,
  }) async {
    thumbReads++;
    if (failThumbAfterIntegrityRead && thumbReads > 1) {
      throw const PlayLocalPhotoStoreException(
        PlayLocalPhotoLimits.corruptImagePt,
      );
    }
    final bytes = _sessions[sessionId]?[attachmentId]?.thumb;
    if (bytes == null || bytes.isEmpty) {
      throw const PlayLocalPhotoStoreException(
        PlayLocalPhotoLimits.corruptImagePt,
      );
    }
    return bytes;
  }

  @override
  Future<bool> attachmentExists({
    required String sessionId,
    required String attachmentId,
  }) async => _sessions[sessionId]?.containsKey(attachmentId) ?? false;

  @override
  Future<void> deleteAttachment({
    required String sessionId,
    required String attachmentId,
  }) async {
    _sessions[sessionId]?.remove(attachmentId);
  }

  @override
  Future<void> purgeSession(String sessionId) async {
    _sessions.remove(sessionId);
  }

  @override
  Future<PlayLocalPhotoPurgeReport> purgeOrphans({
    required String currentSessionId,
    required DateTime now,
  }) async =>
      const PlayLocalPhotoPurgeReport(sessionsDeleted: 0, partialsDeleted: 0);
}

class _CountingStore implements PlayLocalPhotoStorePort {
  _CountingStore(this._inner);
  final PlayLocalPhotoStorePort _inner;
  int thumbReads = 0;
  int stageCalls = 0;
  bool failNextStage = false;

  @override
  Future<String> createSession({required String sessionId}) =>
      _inner.createSession(sessionId: sessionId);

  @override
  Future<void> stageAttachment({
    required String sessionId,
    required String attachmentId,
    required String mimeType,
    required Uint8List originalBytes,
    required Uint8List thumbnailPngBytes,
  }) async {
    stageCalls++;
    if (failNextStage) {
      failNextStage = false;
      throw const PlayLocalPhotoStoreException(
        PlayLocalPhotoLimits.genericAttachFailurePt,
      );
    }
    return _inner.stageAttachment(
      sessionId: sessionId,
      attachmentId: attachmentId,
      mimeType: mimeType,
      originalBytes: originalBytes,
      thumbnailPngBytes: thumbnailPngBytes,
    );
  }

  @override
  Future<Uint8List> readThumbnailBytes({
    required String sessionId,
    required String attachmentId,
  }) async {
    thumbReads++;
    return _inner.readThumbnailBytes(
      sessionId: sessionId,
      attachmentId: attachmentId,
    );
  }

  @override
  Future<bool> attachmentExists({
    required String sessionId,
    required String attachmentId,
  }) =>
      _inner.attachmentExists(sessionId: sessionId, attachmentId: attachmentId);

  @override
  Future<void> deleteAttachment({
    required String sessionId,
    required String attachmentId,
  }) =>
      _inner.deleteAttachment(sessionId: sessionId, attachmentId: attachmentId);

  @override
  Future<void> purgeSession(String sessionId) => _inner.purgeSession(sessionId);

  @override
  Future<PlayLocalPhotoPurgeReport> purgeOrphans({
    required String currentSessionId,
    required DateTime now,
  }) => _inner.purgeOrphans(currentSessionId: currentSessionId, now: now);
}

Future<Uint8List> _png({int width = 8, int height = 8}) async {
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
  return bytes!.buffer.asUint8List();
}

void _assertNoPipelineMarker(String? text) {
  expect(text ?? '', isNot(contains(PlayLocalPhotoLimits.pipelineMarker)));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory root;
  late TempPlayLocalPhotoStore rawStore;
  late _CountingStore store;
  late PlayLocalPhotoIngestService ingest;
  late Uint8List png;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('ep_photo_attach_');
    rawStore = TempPlayLocalPhotoStore(rootOverride: root);
    store = _CountingStore(rawStore);
    ingest = PlayLocalPhotoIngestService(
      store: store,
      idGenerator: SecurePlayLocalPhotoIdGenerator(),
      clock: () => DateTime.utc(2026, 7, 30, 16),
    );
    png = await _png();
  });

  tearDown(() async {
    if (await root.exists()) await root.delete(recursive: true);
  });

  Future<PlayConversationController> controllerWith(
    PlayLocalPhotoPickerPort picker, {
    AssistantCapabilities? caps,
    bool requireSession = true,
    PlayLocalPhotoIngestService? ingestOverride,
    PlayLocalPhotoStorePort? storeOverride,
  }) async {
    final c = PlayConversationController(
      capabilities: caps ?? AssistantCapabilities.localPlayUi(),
      photoPicker: picker,
      photoStore: storeOverride ?? store,
      photoIngest: ingestOverride ?? ingest,
      photoIdGenerator: SecurePlayLocalPhotoIdGenerator(),
      aiConsentDestination: PlayAiConsentDestination.localMock(),
      clock: () => DateTime.utc(2026, 7, 30, 16),
    );
    if (requireSession) {
      for (var i = 0; i < 40 && c.photoSessionId == null; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 25));
      }
      expect(
        c.photoSessionId,
        isNotNull,
        reason: 'bootstrap error=${c.photoAttachError}',
      );
    }
    return c;
  }

  test('picker cancel leaves draft empty', () async {
    final c = await controllerWith(_FakePicker([null]));
    await c.attachLocalPhoto();
    expect(c.draftPhotoAttachment, isNull);
    c.dispose();
    await c.photoCleanupFuture;
  });

  test('original preserved: pick bytes read from fixture file', () async {
    final originalFile = File(p.join(root.path, 'user_original.png'));
    await originalFile.writeAsBytes(png, flush: true);
    final beforeBytes = await originalFile.readAsBytes();
    final beforeMtime = (await originalFile.stat()).modified;

    final pickBytes = Uint8List.fromList(await originalFile.readAsBytes());
    final c = await controllerWith(
      _FakePicker([
        PlayLocalPhotoPickResult(bytes: pickBytes, suggestedExtension: 'png'),
        PlayLocalPhotoPickResult(
          bytes: Uint8List.fromList(await originalFile.readAsBytes()),
          suggestedExtension: 'png',
        ),
      ]),
    );
    await c.attachLocalPhoto();
    expect(c.draftPhotoAttachment, isNotNull);
    await c.attachLocalPhoto();
    await c.removeDraftPhoto();

    expect(await originalFile.readAsBytes(), beforeBytes);
    expect((await originalFile.stat()).modified, beforeMtime);
    c.dispose();
    await c.photoCleanupFuture;
  });

  test(
    'replace success deletes previous; validation failure keeps previous',
    () async {
      final c = await controllerWith(
        _FakePicker([
          PlayLocalPhotoPickResult(bytes: png, suggestedExtension: 'png'),
          PlayLocalPhotoPickResult(
            bytes: Uint8List.fromList([1, 2, 3, 4, 5, 6, 7, 8]),
            suggestedExtension: 'png',
          ),
          PlayLocalPhotoPickResult(bytes: png, suggestedExtension: 'png'),
        ]),
      );
      await c.attachLocalPhoto();
      final firstId = c.draftPhotoAttachment!.attachmentId;
      await c.attachLocalPhoto();
      expect(c.draftPhotoAttachment!.attachmentId, firstId);
      expect(c.photoAttachError, isNotNull);
      await c.attachLocalPhoto();
      expect(c.draftPhotoAttachment!.attachmentId, isNot(firstId));
      c.dispose();
      await c.photoCleanupFuture;
    },
  );

  test('stage failure preserves previous draft', () async {
    final c = await controllerWith(
      _FakePicker([
        PlayLocalPhotoPickResult(bytes: png, suggestedExtension: 'png'),
        PlayLocalPhotoPickResult(bytes: png, suggestedExtension: 'png'),
      ]),
    );
    await c.attachLocalPhoto();
    final firstId = c.draftPhotoAttachment!.attachmentId;
    store.failNextStage = true;
    await c.attachLocalPhoto();
    expect(c.draftPhotoAttachment!.attachmentId, firstId);
    expect(c.photoAttachError, isNotNull);
    c.dispose();
    await c.photoCleanupFuture;
  });

  test('thumbnail generation failure preserves previous draft', () async {
    var encodeCount = 0;
    final thumbIngest = PlayLocalPhotoIngestService(
      store: store,
      idGenerator: SecurePlayLocalPhotoIdGenerator(),
      clock: () => DateTime.utc(2026, 7, 30, 16),
      thumbnailEncoder: (bytes) async {
        encodeCount++;
        if (encodeCount >= 2) {
          throw const PlayLocalPhotoDecodeException(
            PlayLocalPhotoLimits.corruptImagePt,
          );
        }
        final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
        final descriptor = await ui.ImageDescriptor.encoded(buffer);
        final codec = await descriptor.instantiateCodec(
          targetWidth: 8,
          targetHeight: 8,
        );
        final frame = await codec.getNextFrame();
        final data = await frame.image.toByteData(
          format: ui.ImageByteFormat.png,
        );
        frame.image.dispose();
        codec.dispose();
        descriptor.dispose();
        buffer.dispose();
        return data!.buffer.asUint8List();
      },
    );
    final ctrl = await controllerWith(
      _FakePicker([
        PlayLocalPhotoPickResult(bytes: png, suggestedExtension: 'png'),
        PlayLocalPhotoPickResult(bytes: png, suggestedExtension: 'png'),
      ]),
      ingestOverride: thumbIngest,
    );
    await ctrl.attachLocalPhoto();
    final id = ctrl.draftPhotoAttachment!.attachmentId;
    await ctrl.attachLocalPhoto();
    expect(ctrl.draftPhotoAttachment!.attachmentId, id);
    expect(ctrl.photoAttachError, PlayLocalPhotoLimits.corruptImagePt);
    ctrl.dispose();
    await ctrl.photoCleanupFuture;
  });

  test('remove / clear / dispose cleanup temps', () async {
    final c = await controllerWith(
      _FakePicker([
        PlayLocalPhotoPickResult(bytes: png, suggestedExtension: 'png'),
        PlayLocalPhotoPickResult(bytes: png, suggestedExtension: 'png'),
      ]),
    );
    await c.attachLocalPhoto();
    final id = c.draftPhotoAttachment!.attachmentId;
    final session = c.photoSessionId!;
    await c.removeDraftPhoto();
    expect(c.draftPhotoAttachment, isNull);
    expect(
      await store.attachmentExists(sessionId: session, attachmentId: id),
      isFalse,
    );

    await c.attachLocalPhoto();
    c.clearConversation();
    await c.photoCleanupFuture;
    c.dispose();
    await c.photoCleanupFuture;
  });

  test('send with and without description; marker anti-leak', () async {
    final c = await controllerWith(
      _FakePicker([
        PlayLocalPhotoPickResult(bytes: png, suggestedExtension: 'png'),
        PlayLocalPhotoPickResult(bytes: png, suggestedExtension: 'png'),
      ]),
    );

    await c.attachLocalPhoto();
    await c.send('Foto do palco');
    final withDesc = c.messages.where((m) => m.isUser).last;
    expect(withDesc.text, 'Foto do palco');
    _assertNoPipelineMarker(withDesc.text);
    expect(withDesc.localPhotoAttachment, isNotNull);
    final play1 = c.messages.where((m) => m.role == PlayMessageRole.play).last;
    _assertNoPipelineMarker(play1.text);
    expect(play1.text.toLowerCase(), isNot(contains('ocr')));
    expect(play1.text.toLowerCase(), isNot(contains('interpretação visual')));
    expect(play1.text.toLowerCase(), isNot(contains('vi na foto')));

    await c.attachLocalPhoto();
    await c.send('   ');
    final noDesc = c.messages.where((m) => m.isUser).last;
    expect(noDesc.text, isEmpty);
    _assertNoPipelineMarker(noDesc.text);
    expect(noDesc.localPhotoAttachment, isNotNull);
    final play2 = c.messages.where((m) => m.role == PlayMessageRole.play).last;
    expect(play2.text, PlayLocalPhotoLimits.uninterpretedReplyPt);
    _assertNoPipelineMarker(play2.text);

    await c.readMessageThumbnailBytes(noDesc.id);
    expect(store.thumbReads, greaterThan(0));

    void assertMapClean(Object? value) {
      final s = '$value';
      _assertNoPipelineMarker(s);
      expect(s.contains('base64'), isFalse);
      expect(RegExp(r'/Users/').hasMatch(s), isFalse);
    }

    for (final m in c.messages) {
      _assertNoPipelineMarker(m.text);
      if (m.evidenceExplorer != null) {
        assertMapClean(m.evidenceExplorer);
      }
      if (m.decisionBrief != null) assertMapClean(m.decisionBrief);
      if (m.groundedContextPack != null) {
        assertMapClean(m.groundedContextPack!.pack?.toDeterministicMap());
      }
      if (m.aiConsent?.disclosure != null) {
        assertMapClean(m.aiConsent!.disclosure!.transparencyLinesPt.join('\n'));
      }
      if (m.localPhotoAttachment != null) {
        assertMapClean(m.localPhotoAttachment!.toDeterministicMap());
      }
    }
    if (c.orchestrator != null) assertMapClean(c.orchestrator);
    if (c.playResponseBuilder != null) assertMapClean(c.playResponseBuilder);

    c.dispose();
    await c.photoCleanupFuture;
  });

  test('capability off blocks attach', () async {
    final c = await controllerWith(
      _FakePicker([
        PlayLocalPhotoPickResult(bytes: png, suggestedExtension: 'png'),
      ]),
      caps: AssistantCapabilities.localPlayUi().copyWith(
        canPlayLocalPhotoAttach: false,
      ),
      requireSession: false,
    );
    await c.attachLocalPhoto();
    expect(c.draftPhotoAttachment, isNull);
    c.dispose();
  });

  test('messages isolated attachments', () async {
    final c = await controllerWith(
      _FakePicker([
        PlayLocalPhotoPickResult(bytes: png, suggestedExtension: 'png'),
        PlayLocalPhotoPickResult(bytes: png, suggestedExtension: 'png'),
      ]),
    );
    await c.attachLocalPhoto();
    await c.send('um');
    final first = c.messages.firstWhere((m) => m.isUser).localPhotoAttachment!;
    await c.attachLocalPhoto();
    await c.send('dois');
    final users = c.messages.where((m) => m.isUser).toList();
    expect(users[0].localPhotoAttachment!.attachmentId, first.attachmentId);
    expect(
      users[1].localPhotoAttachment!.attachmentId,
      isNot(first.attachmentId),
    );
    c.dispose();
    await c.photoCleanupFuture;
  });

  test('clear while picker open drops late success', () async {
    final deferred = _DeferredPicker();
    final c = await controllerWith(deferred);
    final sessionA = c.photoSessionId!;
    final attachFuture = c.attachLocalPhoto();
    expect(c.isPhotoBusy, isTrue);
    c.clearConversation();
    expect(c.photoSessionId, isNull);
    expect(c.isPhotoBusy, isFalse);
    expect(c.canAttachLocalPhoto, isFalse);
    deferred.completer.complete(
      PlayLocalPhotoPickResult(bytes: png, suggestedExtension: 'png'),
    );
    await attachFuture;
    expect(c.draftPhotoAttachment, isNull);
    expect(c.photoAttachError, isNull);
    await c.photoCleanupFuture;
    for (var i = 0; i < 40 && c.photoSessionId == null; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 25));
    }
    final sessionB = c.photoSessionId;
    expect(sessionB, isNotNull);
    expect(sessionB, isNot(sessionA));
    c.dispose();
    await c.photoCleanupFuture;
  });

  test('dispose while picker open: late return no notify', () async {
    final deferred = _DeferredPicker();
    final c = await controllerWith(deferred);
    var notifies = 0;
    c.addListener(() => notifies++);
    final attachFuture = c.attachLocalPhoto();
    final notifiesAfterBusy = notifies;
    c.dispose();
    final afterDispose = notifies;
    deferred.completer.complete(
      PlayLocalPhotoPickResult(bytes: png, suggestedExtension: 'png'),
    );
    await attachFuture;
    await c.photoCleanupFuture;
    expect(notifies, afterDispose);
    expect(notifies, notifiesAfterBusy); // dispose itself may not notify
  });

  test('late error after clear does not surface', () async {
    final deferred = _DeferredPicker();
    final c = await controllerWith(deferred);
    final attachFuture = c.attachLocalPhoto();
    c.clearConversation();
    deferred.completer.complete(
      PlayLocalPhotoPickResult(
        bytes: Uint8List.fromList([1, 2, 3, 4, 5, 6, 7, 8]),
        suggestedExtension: 'png',
      ),
    );
    await attachFuture;
    expect(c.photoAttachError, isNull);
    expect(c.draftPhotoAttachment, isNull);
    c.dispose();
    await c.photoCleanupFuture;
  });

  test('session B preserved after late return from session A', () async {
    final deferred = _DeferredPicker();
    final c = await controllerWith(deferred);
    final attachA = c.attachLocalPhoto();
    c.clearConversation();
    await c.photoCleanupFuture;
    for (var i = 0; i < 40 && c.photoSessionId == null; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 25));
    }
    final sessionB = c.photoSessionId!;
    deferred.completer.complete(
      PlayLocalPhotoPickResult(bytes: png, suggestedExtension: 'png'),
    );
    await attachA;
    expect(c.photoSessionId, sessionB);
    expect(c.draftPhotoAttachment, isNull);
    c.dispose();
    await c.photoCleanupFuture;
  });

  test(
    'send blocked while photo busy; late attach still ok if no send',
    () async {
      final deferred = _DeferredPicker();
      final c = await controllerWith(deferred);
      final attachFuture = c.attachLocalPhoto();
      expect(c.isPhotoBusy, isTrue);
      await c.send('não deve enviar');
      expect(c.messages, isEmpty);
      deferred.completer.complete(
        PlayLocalPhotoPickResult(bytes: png, suggestedExtension: 'png'),
      );
      await attachFuture;
      expect(c.draftPhotoAttachment, isNotNull);
      expect(c.isPhotoBusy, isFalse);
      await c.send('agora sim');
      expect(c.messages.where((m) => m.isUser), isNotEmpty);
      c.dispose();
      await c.photoCleanupFuture;
    },
  );

  test('preview fail-closed discards draft association', () async {
    final c = await controllerWith(
      _FakePicker([
        PlayLocalPhotoPickResult(bytes: png, suggestedExtension: 'png'),
      ]),
    );
    await c.attachLocalPhoto();
    final id = c.draftPhotoAttachment!.attachmentId;
    final session = c.photoSessionId!;
    await c.discardBrokenDraftPhoto();
    expect(c.draftPhotoAttachment, isNull);
    expect(c.photoAttachError, PlayLocalPhotoLimits.corruptImagePt);
    expect(
      await store.attachmentExists(sessionId: session, attachmentId: id),
      isFalse,
    );
    c.dispose();
    await c.photoCleanupFuture;
  });

  test('preview fail-closed clears sent message attachment', () async {
    final c = await controllerWith(
      _FakePicker([
        PlayLocalPhotoPickResult(bytes: png, suggestedExtension: 'png'),
      ]),
    );
    await c.attachLocalPhoto();
    await c.send('com foto');
    final user = c.messages.firstWhere((m) => m.isUser);
    final id = user.localPhotoAttachment!.attachmentId;
    final session = c.photoSessionId!;
    await c.discardBrokenMessagePhoto(user.id);
    expect(
      c.messages.firstWhere((m) => m.id == user.id).localPhotoAttachment,
      isNull,
    );
    expect(
      await store.attachmentExists(sessionId: session, attachmentId: id),
      isFalse,
    );
    c.dispose();
    await c.photoCleanupFuture;
  });

  Future<void> pumpWorkspace(
    WidgetTester tester, {
    required PlayConversationController controller,
    required AssistantCapabilities caps,
    PlayLocalPhotoPickerPort? picker,
    PlayLocalPhotoStorePort? photoStore,
    PlayLocalPhotoIngestService? photoIngest,
    double width = 900,
    double height = 1200,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: width,
            height: height,
            child: PlayWorkspacePanel(
              capabilities: caps,
              controller: controller,
              photoPicker: picker,
              photoStore: photoStore,
              photoIngest: photoIngest,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  Future<void> waitUntil(
    WidgetTester tester,
    bool Function() predicate, {
    int maxPumps = 100,
  }) async {
    for (var i = 0; i < maxPumps && !predicate(); i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
    if (!predicate()) {
      await tester.runAsync(() async {
        for (var i = 0; i < 40 && !predicate(); i++) {
          await Future<void>.delayed(const Duration(milliseconds: 25));
        }
      });
      await tester.pump();
    }
    expect(predicate(), isTrue);
  }

  Future<void> tapAttachAndWait(
    WidgetTester tester,
    PlayConversationController c,
  ) async {
    // Avoid ensureVisible — it can hang forever on constrained viewports.
    await tester.tap(find.byTooltip('Anexar foto'));
    await tester.pump();
    await waitUntil(tester, () => c.draftPhotoAttachment != null);
    await tester.pump();
  }

  testWidgets('PHOTO workspace: capability off hides Anexar foto', (
    tester,
  ) async {
    final caps = AssistantCapabilities.localPlayUi().copyWith(
      canPlayLocalPhotoAttach: false,
    );
    final c = PlayConversationController(
      capabilities: caps,
      photoPicker: _FakePicker([]),
      photoStore: store,
      photoIngest: ingest,
      aiConsentDestination: PlayAiConsentDestination.localMock(),
      clock: () => DateTime.utc(2026, 7, 30, 16),
    );
    await pumpWorkspace(tester, controller: c, caps: caps);
    expect(find.byTooltip('Anexar foto'), findsNothing);
    expect(find.byTooltip('Substituir foto'), findsNothing);
    c.dispose();
  });

  testWidgets('PHOTO workspace: attach/replace/remove + busy + send + narrow', (
    tester,
  ) async {
    final mem = _MemoryPhotoStore();
    final picker = _FakePicker([
      PlayLocalPhotoPickResult(bytes: png, suggestedExtension: 'png'),
      PlayLocalPhotoPickResult(bytes: png, suggestedExtension: 'png'),
    ]);
    final memIngest = PlayLocalPhotoIngestService(
      store: mem,
      idGenerator: SecurePlayLocalPhotoIdGenerator(),
      clock: () => DateTime.utc(2026, 7, 30, 16),
    );
    final caps = AssistantCapabilities.localPlayUi();
    final c = PlayConversationController(
      capabilities: caps,
      photoPicker: picker,
      photoStore: mem,
      photoIngest: memIngest,
      photoIdGenerator: SecurePlayLocalPhotoIdGenerator(),
      aiConsentDestination: PlayAiConsentDestination.localMock(),
      clock: () => DateTime.utc(2026, 7, 30, 16),
    );
    await pumpWorkspace(
      tester,
      controller: c,
      caps: caps,
      picker: picker,
      photoStore: mem,
      photoIngest: memIngest,
    );
    await waitUntil(tester, () => c.photoSessionId != null);
    expect(find.byTooltip('Anexar foto'), findsOneWidget);

    await tapAttachAndWait(tester, c);
    expect(find.byTooltip('Substituir foto'), findsOneWidget);
    expect(find.text('Remover foto'), findsOneWidget);
    expect(find.byType(PlayLocalPhotoThumbnail), findsWidgets);

    await tester.tap(find.text('Remover foto'));
    await waitUntil(tester, () => c.draftPhotoAttachment == null);
    await tester.pump();
    expect(find.byTooltip('Anexar foto'), findsOneWidget);
    expect(c.photoAttachError, isNull);

    // Re-attach for send path.
    await tapAttachAndWait(tester, c);
    await tester.enterText(find.byType(TextField), 'Palco principal');
    await tester.tap(find.byIcon(Icons.arrow_upward_rounded));
    await waitUntil(tester, () => c.messages.any((m) => m.isUser));
    await tester.pump();
    final user = c.messages.firstWhere((m) => m.isUser);
    expect(user.text, 'Palco principal');
    expect(user.text.contains(PlayLocalPhotoLimits.pipelineMarker), isFalse);
    expect(user.localPhotoAttachment, isNotNull);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump();
    expect(find.text(PlayLocalPhotoLimits.pipelineMarker), findsNothing);
    expect(find.byType(PlayLocalPhotoThumbnail), findsWidgets);

    c.dispose();
  });

  testWidgets('PHOTO workspace: busy disables composer and CTAs', (
    tester,
  ) async {
    final mem = _MemoryPhotoStore();
    final deferred = _DeferredPicker();
    final memIngest = PlayLocalPhotoIngestService(
      store: mem,
      idGenerator: SecurePlayLocalPhotoIdGenerator(),
      clock: () => DateTime.utc(2026, 7, 30, 16),
    );
    final caps = AssistantCapabilities.localPlayUi();
    final c = PlayConversationController(
      capabilities: caps,
      photoPicker: deferred,
      photoStore: mem,
      photoIngest: memIngest,
      photoIdGenerator: SecurePlayLocalPhotoIdGenerator(),
      aiConsentDestination: PlayAiConsentDestination.localMock(),
      clock: () => DateTime.utc(2026, 7, 30, 16),
    );
    await pumpWorkspace(
      tester,
      controller: c,
      caps: caps,
      picker: deferred,
      photoStore: mem,
      photoIngest: memIngest,
    );
    await waitUntil(tester, () => c.photoSessionId != null);

    await tester.tap(find.byTooltip('Anexar foto'));
    await tester.pump();
    expect(c.isPhotoBusy, isTrue);

    final attachBtn = tester.widget<IconButton>(
      find.widgetWithIcon(IconButton, Icons.attach_file_rounded),
    );
    expect(attachBtn.onPressed, isNull);

    // O envio é o disco da referência (InkResponse com a seta), não um
    // IconButton: desabilitado significa `onTap` nulo.
    final sendTap = tester
        .widget<InkResponse>(
          find
              .ancestor(
                of: find.byIcon(Icons.arrow_upward_rounded),
                matching: find.byType(InkResponse),
              )
              .first,
        )
        .onTap;
    expect(sendTap, isNull);

    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.enabled, isFalse);

    deferred.completer.complete(
      PlayLocalPhotoPickResult(bytes: png, suggestedExtension: 'png'),
    );
    await waitUntil(tester, () => !c.isPhotoBusy);
    await tester.pump();
    expect(c.draftPhotoAttachment, isNotNull);
    c.dispose();
  });

  testWidgets('PHOTO workspace: thumbnail failure fail-closed removes draft', (
    tester,
  ) async {
    final mem = _MemoryPhotoStore();
    final picker = _FakePicker([
      PlayLocalPhotoPickResult(bytes: png, suggestedExtension: 'png'),
    ]);
    final memIngest = PlayLocalPhotoIngestService(
      store: mem,
      idGenerator: SecurePlayLocalPhotoIdGenerator(),
      clock: () => DateTime.utc(2026, 7, 30, 16),
    );
    final caps = AssistantCapabilities.localPlayUi();
    final c = PlayConversationController(
      capabilities: caps,
      photoPicker: picker,
      photoStore: mem,
      photoIngest: memIngest,
      photoIdGenerator: SecurePlayLocalPhotoIdGenerator(),
      aiConsentDestination: PlayAiConsentDestination.localMock(),
      clock: () => DateTime.utc(2026, 7, 30, 16),
    );
    await pumpWorkspace(
      tester,
      controller: c,
      caps: caps,
      picker: picker,
      photoStore: mem,
      photoIngest: memIngest,
    );
    await waitUntil(tester, () => c.photoSessionId != null);

    // Fail UI thumbnail reads after ingest integrity read succeeds.
    mem.failThumbAfterIntegrityRead = true;
    await tester.tap(find.byTooltip('Anexar foto'));
    await waitUntil(tester, () => c.draftPhotoAttachment != null);
    final stagedId = c.draftPhotoAttachment!.attachmentId;
    final session = c.photoSessionId!;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await waitUntil(tester, () => c.draftPhotoAttachment == null);
    await tester.pump();
    expect(c.photoAttachError, PlayLocalPhotoLimits.corruptImagePt);
    expect(find.text(PlayLocalPhotoLimits.corruptImagePt), findsWidgets);
    expect(
      await mem.attachmentExists(sessionId: session, attachmentId: stagedId),
      isFalse,
    );
    expect(find.byTooltip('Anexar foto'), findsOneWidget);
    c.dispose();
  });

  testWidgets('PHOTO workspace: narrow layout without overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final mem = _MemoryPhotoStore();
    final picker = _FakePicker([
      PlayLocalPhotoPickResult(bytes: png, suggestedExtension: 'png'),
    ]);
    final memIngest = PlayLocalPhotoIngestService(
      store: mem,
      idGenerator: SecurePlayLocalPhotoIdGenerator(),
      clock: () => DateTime.utc(2026, 7, 30, 16),
    );
    final caps = AssistantCapabilities.localPlayUi();
    final c = PlayConversationController(
      capabilities: caps,
      photoPicker: picker,
      photoStore: mem,
      photoIngest: memIngest,
      photoIdGenerator: SecurePlayLocalPhotoIdGenerator(),
      aiConsentDestination: PlayAiConsentDestination.localMock(),
      clock: () => DateTime.utc(2026, 7, 30, 16),
    );
    await pumpWorkspace(
      tester,
      controller: c,
      caps: caps,
      picker: picker,
      photoStore: mem,
      photoIngest: memIngest,
      width: 320,
      height: 1400,
    );
    await waitUntil(tester, () => c.photoSessionId != null);
    expect(find.byTooltip('Anexar foto'), findsOneWidget);

    await tapAttachAndWait(tester, c);
    expect(tester.takeException(), isNull);
    expect(find.byTooltip('Substituir foto'), findsOneWidget);
    expect(find.byType(PlayLocalPhotoThumbnail), findsOneWidget);
    c.dispose();
  });

  testWidgets('PHOTO: tap outside Anexar foto does not open picker', (
    tester,
  ) async {
    final mem = _MemoryPhotoStore();
    final picker = _FakePicker([
      PlayLocalPhotoPickResult(bytes: png, suggestedExtension: 'png'),
    ]);
    final memIngest = PlayLocalPhotoIngestService(
      store: mem,
      idGenerator: SecurePlayLocalPhotoIdGenerator(),
      clock: () => DateTime.utc(2026, 7, 30, 16),
    );
    final caps = AssistantCapabilities.localPlayUi();
    final c = PlayConversationController(
      capabilities: caps,
      photoPicker: picker,
      photoStore: mem,
      photoIngest: memIngest,
      photoIdGenerator: SecurePlayLocalPhotoIdGenerator(),
      aiConsentDestination: PlayAiConsentDestination.localMock(),
      clock: () => DateTime.utc(2026, 7, 30, 16),
    );
    await pumpWorkspace(
      tester,
      controller: c,
      caps: caps,
      picker: picker,
      photoStore: mem,
      photoIngest: memIngest,
    );
    await waitUntil(tester, () => c.photoSessionId != null);
    expect(find.byTooltip('Anexar foto'), findsOneWidget);
    await tester.tap(find.byType(TextField));
    await tester.pump();
    await tester.tapAt(const Offset(8, 8));
    await tester.pump();
    expect(picker.calls, 0);
    expect(c.draftPhotoAttachment, isNull);
    c.dispose();
  });

  testWidgets(
    'PHOTO thumbnail unit: load failure notifies once (complementary)',
    (tester) async {
      var failureCalls = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 320,
              child: PlayLocalPhotoThumbnail(
                cacheKey: 'broken',
                loader: () async => null,
                onLoadFailure: () {
                  failureCalls++;
                },
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(failureCalls, 1);
      expect(find.text(PlayLocalPhotoLimits.corruptImagePt), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
