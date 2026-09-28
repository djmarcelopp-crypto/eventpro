import 'dart:async';

import 'package:eventpro/features/assistant/domain/play_local_speech/play_local_speech.dart';
import 'package:eventpro/features/assistant/presentation/play/play_conversation_controller.dart';
import 'package:eventpro/features/assistant/presentation/play/play_widgets.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Fake port with optional deferred `start` (simulates pending TCC).
class _FakeSpeechPort implements PlayLocalSpeechPort {
  final _controller = StreamController<PlayLocalSpeechEvent>.broadcast();
  final started = <String>[];
  final finished = <String>[];
  final cancelled = <String>[];
  bool failStart = false;
  Exception? startError;
  bool platformSupported = true;
  bool holdStart = false;
  Completer<void>? _heldStart;
  int startCompletions = 0;
  bool engineStarted = false;

  @override
  bool get isPlatformSupported => platformSupported;

  @override
  Stream<PlayLocalSpeechEvent> get events => _controller.stream;

  @override
  Future<PlayLocalSpeechProbeResult> probe() async =>
      PlayLocalSpeechProbeResult(
        supported: platformSupported,
        localeId: PlayLocalSpeechLimits.localeId,
        recognizerAvailable: platformSupported,
        supportsOnDeviceRecognition: platformSupported,
      );

  @override
  Future<void> start({required String sessionId}) async {
    if (holdStart) {
      _heldStart = Completer<void>();
      await _heldStart!.future;
    }
    if (failStart) {
      throw startError ??
          const PlayLocalSpeechPermissionDeniedException(
            PlayLocalSpeechLimits.permissionDeniedPt,
          );
    }
    started.add(sessionId);
    engineStarted = true;
    startCompletions++;
    _controller.add(
      PlayLocalSpeechEvent(
        sessionId: sessionId,
        type: PlayLocalSpeechEventType.started,
      ),
    );
  }

  void releaseHeldStart() {
    final c = _heldStart;
    if (c != null && !c.isCompleted) c.complete();
  }

  void failHeldStart([Exception? error]) {
    final c = _heldStart;
    if (c != null && !c.isCompleted) {
      c.completeError(
        error ??
            const PlayLocalSpeechPermissionDeniedException(
              PlayLocalSpeechLimits.permissionDeniedPt,
            ),
      );
    }
  }

  @override
  Future<void> finish({required String sessionId}) async {
    finished.add(sessionId);
  }

  @override
  Future<void> cancel({required String sessionId}) async {
    cancelled.add(sessionId);
    if (_heldStart != null && !_heldStart!.isCompleted) {
      _heldStart!.completeError(
        const PlayLocalSpeechGenericException('cancelled during permission'),
      );
    }
    _controller.add(
      PlayLocalSpeechEvent(
        sessionId: sessionId,
        type: PlayLocalSpeechEventType.cancelled,
      ),
    );
  }

  @override
  Future<void> disposeSession() async {
    if (_heldStart != null && !_heldStart!.isCompleted) {
      _heldStart!.completeError(
        const PlayLocalSpeechGenericException('disposed during permission'),
      );
    }
    await _controller.close();
  }

  void emit(PlayLocalSpeechEvent event) => _controller.add(event);
}

AssistantCapabilities _caps({bool speech = true, bool photo = true}) =>
    AssistantCapabilities.localPlayUi().copyWith(
      canPlayLocalSpeechInput: speech,
      canPlayLocalPhotoAttach: photo,
    );

PlayConversationController _ctrl(
  _FakeSpeechPort port, {
  DateTime Function()? clock,
}) => PlayConversationController(
  capabilities: _caps(),
  speechPort: port,
  clock: clock,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('controller inserts final once and never auto-sends', () async {
    final port = _FakeSpeechPort();
    final c = _ctrl(port);
    addTearDown(c.dispose);

    await c.startLocalSpeech(
      composerText: 'prefix ',
      selectionBase: 7,
      selectionExtent: 7,
    );
    expect(c.isSpeechBusy, isTrue);
    expect(port.started, hasLength(1));
    final session = c.speechSessionId!;

    port.emit(
      PlayLocalSpeechEvent(
        sessionId: session,
        type: PlayLocalSpeechEventType.partial,
        text: 'ola',
      ),
    );
    await Future<void>.delayed(Duration.zero);
    expect(c.speechPartialText, 'ola');
    expect(c.messages, isEmpty);

    await c.finishLocalSpeech();
    port.emit(
      PlayLocalSpeechEvent(
        sessionId: session,
        type: PlayLocalSpeechEventType.finalResult,
        text: 'ola mundo',
      ),
    );
    await Future<void>.delayed(Duration.zero);

    final edit = c.consumePendingSpeechComposerEdit();
    expect(edit, isNotNull);
    expect(edit!.insertText, 'ola mundo');
    expect(c.consumePendingSpeechComposerEdit(), isNull);
    expect(c.messages, isEmpty);
    expect(c.isSpeechBusy, isFalse);
  });

  test('cancel produces no composer edit', () async {
    final port = _FakeSpeechPort();
    final c = _ctrl(port);
    addTearDown(c.dispose);

    await c.startLocalSpeech(
      composerText: '',
      selectionBase: 0,
      selectionExtent: 0,
    );
    final session = c.speechSessionId!;
    port.emit(
      PlayLocalSpeechEvent(
        sessionId: session,
        type: PlayLocalSpeechEventType.partial,
        text: 'temp',
      ),
    );
    await c.cancelLocalSpeech();
    await Future<void>.delayed(Duration.zero);
    expect(c.pendingSpeechComposerEdit, isNull);
    expect(c.speechStatus, PlayLocalSpeechUiStatus.cancelled);
  });

  test('stale generation discards late final', () async {
    final port = _FakeSpeechPort();
    final c = _ctrl(port);
    addTearDown(c.dispose);

    await c.startLocalSpeech(
      composerText: '',
      selectionBase: 0,
      selectionExtent: 0,
    );
    final stale = c.speechSessionId!;
    await c.cancelLocalSpeech();
    port.emit(
      PlayLocalSpeechEvent(
        sessionId: stale,
        type: PlayLocalSpeechEventType.finalResult,
        text: 'late',
      ),
    );
    await Future<void>.delayed(Duration.zero);
    expect(c.pendingSpeechComposerEdit, isNull);
  });

  test('PHOTO and VOICE are mutually exclusive while busy', () async {
    final port = _FakeSpeechPort();
    final c = _ctrl(port);
    addTearDown(c.dispose);

    await c.startLocalSpeech(
      composerText: '',
      selectionBase: 0,
      selectionExtent: 0,
    );
    expect(c.isSpeechBusy, isTrue);
    expect(c.canAttachLocalPhoto, isFalse);
    expect(c.canStartLocalSpeech, isFalse);
  });

  test('unsupported port keeps CTA gate closed', () {
    final port = _FakeSpeechPort()..platformSupported = false;
    final c = PlayConversationController(
      capabilities: _caps(),
      speechPort: port,
    );
    addTearDown(c.dispose);
    expect(c.canStartLocalSpeech, isFalse);
  });

  test('permission pending + cancel does not start engine', () async {
    final port = _FakeSpeechPort()..holdStart = true;
    final c = _ctrl(port);
    addTearDown(c.dispose);

    final startFuture = c.startLocalSpeech(
      composerText: '',
      selectionBase: 0,
      selectionExtent: 0,
    );
    await Future<void>.delayed(Duration.zero);
    expect(c.speechStatus, PlayLocalSpeechUiStatus.requestingPermission);
    expect(port.engineStarted, isFalse);

    await c.cancelLocalSpeech();
    port.releaseHeldStart();
    await startFuture;
    await Future<void>.delayed(Duration.zero);

    expect(port.engineStarted, isFalse);
    expect(c.pendingSpeechComposerEdit, isNull);
    expect(c.isSpeechBusy, isFalse);
  });

  test('permission pending + clear does not start engine', () async {
    final port = _FakeSpeechPort()..holdStart = true;
    final c = _ctrl(port);
    addTearDown(c.dispose);

    final startFuture = c.startLocalSpeech(
      composerText: '',
      selectionBase: 0,
      selectionExtent: 0,
    );
    await Future<void>.delayed(Duration.zero);
    c.clearConversation();
    port.releaseHeldStart();
    await startFuture;
    await Future<void>.delayed(Duration.zero);
    expect(port.engineStarted, isFalse);
    expect(c.pendingSpeechComposerEdit, isNull);
  });

  test(
    'permission pending + dispose rejects late permission callback',
    () async {
      final port = _FakeSpeechPort()..holdStart = true;
      final c = _ctrl(port);

      final startFuture = c.startLocalSpeech(
        composerText: '',
        selectionBase: 0,
        selectionExtent: 0,
      );
      await Future<void>.delayed(Duration.zero);
      c.dispose();
      port.releaseHeldStart();
      await startFuture;
      expect(port.engineStarted, isFalse);
    },
  );

  test('late permission failure after cancel is ignored', () async {
    final port = _FakeSpeechPort()..holdStart = true;
    final c = _ctrl(port);
    addTearDown(c.dispose);

    final startFuture = c.startLocalSpeech(
      composerText: '',
      selectionBase: 0,
      selectionExtent: 0,
    );
    await Future<void>.delayed(Duration.zero);
    await c.cancelLocalSpeech();
    port.failHeldStart();
    await startFuture;
    expect(c.speechStatus, PlayLocalSpeechUiStatus.cancelled);
    expect(c.speechErrorMessage, isNull);
  });

  testWidgets('empty sanitized partial does not cancel silence timeout', (
    tester,
  ) async {
    final port = _FakeSpeechPort();
    final c = _ctrl(port);
    addTearDown(c.dispose);

    await c.startLocalSpeech(
      composerText: '',
      selectionBase: 0,
      selectionExtent: 0,
    );
    await tester.pump();
    final session = c.speechSessionId!;

    port.emit(
      PlayLocalSpeechEvent(
        sessionId: session,
        type: PlayLocalSpeechEventType.partial,
        text: '\u0000\u0007',
      ),
    );
    await tester.pump();
    expect(c.speechPartialText, isNull);
    expect(c.speechStatus, PlayLocalSpeechUiStatus.listening);

    await tester.pump(PlayLocalSpeechLimits.initialSilence);
    expect(c.speechStatus, PlayLocalSpeechUiStatus.noSpeechDetected);
    expect(c.pendingSpeechComposerEdit, isNull);
  });

  testWidgets('finish wait timeout without final', (tester) async {
    final port = _FakeSpeechPort();
    final c = _ctrl(port);
    addTearDown(c.dispose);

    await c.startLocalSpeech(
      composerText: '',
      selectionBase: 0,
      selectionExtent: 0,
    );
    await tester.pump();
    final session = c.speechSessionId!;
    port.emit(
      PlayLocalSpeechEvent(
        sessionId: session,
        type: PlayLocalSpeechEventType.partial,
        text: 'x',
      ),
    );
    await tester.pump();

    await c.finishLocalSpeech();
    await tester.pump();
    expect(c.speechStatus, PlayLocalSpeechUiStatus.processingFinalResult);

    await tester.pump(PlayLocalSpeechLimits.finishWait);
    expect(c.speechStatus, PlayLocalSpeechUiStatus.timedOut);
    expect(c.pendingSpeechComposerEdit, isNull);
    expect(port.cancelled, isNotEmpty);
  });

  test('engine failure surfaces typed error', () async {
    final port = _FakeSpeechPort()
      ..failStart = true
      ..startError = const PlayLocalSpeechEngineException(
        PlayLocalSpeechLimits.engineFailedPt,
      );
    final c = _ctrl(port);
    addTearDown(c.dispose);

    await c.startLocalSpeech(
      composerText: '',
      selectionBase: 0,
      selectionExtent: 0,
    );
    expect(c.speechStatus, PlayLocalSpeechUiStatus.internalFallback);
    expect(c.speechErrorMessage, PlayLocalSpeechLimits.engineFailedPt);
  });

  test('concurrent start rejected while busy', () async {
    final port = _FakeSpeechPort();
    final c = _ctrl(port);
    addTearDown(c.dispose);

    await c.startLocalSpeech(
      composerText: '',
      selectionBase: 0,
      selectionExtent: 0,
    );
    final first = c.speechSessionId;
    await c.startLocalSpeech(
      composerText: '',
      selectionBase: 0,
      selectionExtent: 0,
    );
    expect(c.speechSessionId, first);
    expect(port.started, hasLength(1));
  });

  test('duplicate terminal ignored; edit at most once', () async {
    final port = _FakeSpeechPort();
    final c = _ctrl(port);
    addTearDown(c.dispose);

    await c.startLocalSpeech(
      composerText: '',
      selectionBase: 0,
      selectionExtent: 0,
    );
    final session = c.speechSessionId!;
    port.emit(
      PlayLocalSpeechEvent(
        sessionId: session,
        type: PlayLocalSpeechEventType.finalResult,
        text: 'one',
      ),
    );
    await Future<void>.delayed(Duration.zero);
    port.emit(
      PlayLocalSpeechEvent(
        sessionId: session,
        type: PlayLocalSpeechEventType.finalResult,
        text: 'two',
      ),
    );
    await Future<void>.delayed(Duration.zero);
    final edit = c.consumePendingSpeechComposerEdit();
    expect(edit!.insertText, 'one');
    expect(c.consumePendingSpeechComposerEdit(), isNull);
  });

  test('two sessions with identical clock remain unique', () async {
    final fixed = DateTime.utc(2026, 7, 30, 12);
    final port = _FakeSpeechPort();
    final c = _ctrl(port, clock: () => fixed);
    addTearDown(c.dispose);

    await c.startLocalSpeech(
      composerText: '',
      selectionBase: 0,
      selectionExtent: 0,
    );
    final a = c.speechSessionId!;
    await c.cancelLocalSpeech();
    await c.startLocalSpeech(
      composerText: '',
      selectionBase: 0,
      selectionExtent: 0,
    );
    final b = c.speechSessionId!;
    expect(a, isNot(b));
    expect(a.contains('|0|'), isTrue);
    expect(b.contains('|1|'), isTrue);
  });

  test('composer changed during flight inserts at live cursor', () async {
    final port = _FakeSpeechPort();
    final c = _ctrl(port);
    addTearDown(c.dispose);

    await c.startLocalSpeech(
      composerText: 'old',
      selectionBase: 1,
      selectionExtent: 1,
    );
    final session = c.speechSessionId!;
    final anchor = c.speechComposerAnchor!;
    port.emit(
      PlayLocalSpeechEvent(
        sessionId: session,
        type: PlayLocalSpeechEventType.finalResult,
        text: 'NEW',
      ),
    );
    await Future<void>.delayed(Duration.zero);
    final edit = c.consumePendingSpeechComposerEdit();
    expect(edit, isNotNull);
    final offset = resolveSpeechInsertionOffset(
      anchor: anchor,
      currentText: 'brand new text',
      currentCursor: 6,
    );
    final applied = applySpeechInsertion(
      original: 'brand new text',
      offset: offset,
      insert: edit!.insertText,
    );
    expect(applied.text, 'brand NEW new text');
    expect(applied.caretOffset, 'brand NEW'.length);
  });

  test('speech flow prints no transcript', () async {
    final lines = <String>[];
    await runZoned(
      () async {
        final port = _FakeSpeechPort();
        final c = _ctrl(port);
        addTearDown(c.dispose);
        await c.startLocalSpeech(
          composerText: 'x',
          selectionBase: 1,
          selectionExtent: 1,
        );
        final session = c.speechSessionId!;
        port.emit(
          PlayLocalSpeechEvent(
            sessionId: session,
            type: PlayLocalSpeechEventType.partial,
            text: 'segredo parcial',
          ),
        );
        await Future<void>.delayed(Duration.zero);
        await c.finishLocalSpeech();
        port.emit(
          PlayLocalSpeechEvent(
            sessionId: session,
            type: PlayLocalSpeechEventType.finalResult,
            text: 'segredo final',
          ),
        );
        await Future<void>.delayed(Duration.zero);
        c.consumePendingSpeechComposerEdit();
      },
      zoneSpecification: ZoneSpecification(
        print: (self, parent, zone, line) => lines.add(line),
      ),
    );
    expect(lines, isEmpty);
  });

  testWidgets('workspace shows Falar CTA and applies final into composer', (
    tester,
  ) async {
    final port = _FakeSpeechPort();
    final controller = PlayConversationController(
      capabilities: _caps(photo: false),
      speechPort: port,
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PlayWorkspacePanel(
            capabilities: _caps(photo: false),
            controller: controller,
            speechPort: port,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byTooltip('Falar com o DJ PRO AI'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Antes ');
    await tester.tap(find.byKey(const Key('play_local_speech_start')));
    await tester.pump();
    // C5.7 — composer único com waveform: sem controles de gravação.
    expect(find.text('Finalizar fala'), findsNothing);
    expect(find.text('Cancelar fala'), findsNothing);
    expect(find.byType(TextField), findsNothing);

    final session = controller.speechSessionId!;
    port.emit(
      PlayLocalSpeechEvent(
        sessionId: session,
        type: PlayLocalSpeechEventType.partial,
        text: 'parcial',
      ),
    );
    await tester.pump();
    // Transcrição parcial não vira painel/texto de gravação.
    expect(find.text('parcial'), findsNothing);

    // Fluxo de espera (sem envio automático): finish + finalResult insere no
    // composer para revisão.
    await controller.finishLocalSpeech();
    await tester.pump();
    port.emit(
      PlayLocalSpeechEvent(
        sessionId: session,
        type: PlayLocalSpeechEventType.finalResult,
        text: 'fala final',
      ),
    );
    await tester.pump();
    await tester.pump();

    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.controller!.text, contains('Antes'));
    expect(field.controller!.text, contains('fala final'));
    expect(controller.messages, isEmpty);
  });

  testWidgets('tap outside Falar CTA does not start mic/TCC', (tester) async {
    final port = _FakeSpeechPort();
    final controller = PlayConversationController(
      capabilities: _caps(photo: false),
      speechPort: port,
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PlayWorkspacePanel(
            capabilities: _caps(photo: false),
            controller: controller,
            speechPort: port,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(TextField));
    await tester.pump();
    await tester.tapAt(const Offset(8, 8));
    await tester.pump();
    expect(controller.isSpeechBusy, isFalse);
    expect(controller.speechSessionId, isNull);
    expect(find.text('Finalizar fala'), findsNothing);
  });

  testWidgets('clear conversation cancels active speech safely', (
    tester,
  ) async {
    final port = _FakeSpeechPort();
    final controller = PlayConversationController(
      capabilities: _caps(photo: false),
      speechPort: port,
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PlayWorkspacePanel(
            capabilities: _caps(photo: false),
            controller: controller,
            speechPort: port,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('play_local_speech_start')));
    await tester.pump();
    expect(controller.isSpeechBusy, isTrue);
    await tester.tap(find.byTooltip('Limpar conversa'));
    await tester.pump();
    expect(controller.isSpeechBusy, isFalse);
    expect(port.cancelled, isNotEmpty);
  });

  testWidgets('app inactive cancels speech safely', (tester) async {
    final port = _FakeSpeechPort();
    final controller = PlayConversationController(
      capabilities: _caps(photo: false),
      speechPort: port,
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PlayWorkspacePanel(
            capabilities: _caps(photo: false),
            controller: controller,
            speechPort: port,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('play_local_speech_start')));
    await tester.pump();
    expect(controller.isSpeechBusy, isTrue);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump();
    expect(controller.isSpeechBusy, isFalse);
    expect(port.cancelled, isNotEmpty);
    expect(controller.pendingSpeechComposerEdit, isNull);
  });

  testWidgets('composer join spaces place caret after inserted text', (
    tester,
  ) async {
    final port = _FakeSpeechPort();
    final controller = PlayConversationController(
      capabilities: _caps(photo: false),
      speechPort: port,
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PlayWorkspacePanel(
            capabilities: _caps(photo: false),
            controller: controller,
            speechPort: port,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'ab cd');
    final textField = tester.widget<TextField>(find.byType(TextField));
    textField.controller!.selection = const TextSelection.collapsed(offset: 2);
    await tester.tap(find.byKey(const Key('play_local_speech_start')));
    await tester.pump();
    final session = controller.speechSessionId!;
    port.emit(
      PlayLocalSpeechEvent(
        sessionId: session,
        type: PlayLocalSpeechEventType.finalResult,
        text: 'XY',
      ),
    );
    await tester.pump();
    await tester.pump();
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.controller!.text, 'ab XY cd');
    expect(field.controller!.selection.baseOffset, 'ab XY'.length);
  });
}
