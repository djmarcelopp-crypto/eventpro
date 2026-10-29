import 'dart:async';
import 'dart:io';

import 'package:eventpro/features/assistant/domain/play_local_speech/play_local_speech.dart';
import 'package:eventpro/features/assistant/presentation/play/play_conversation_controller.dart';
import 'package:eventpro/features/assistant/presentation/play/play_widgets.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakePort implements PlayLocalSpeechPort {
  final _c = StreamController<PlayLocalSpeechEvent>.broadcast();

  @override
  bool get isPlatformSupported => true;

  @override
  Stream<PlayLocalSpeechEvent> get events => _c.stream;

  @override
  Future<PlayLocalSpeechProbeResult> probe() async =>
      const PlayLocalSpeechProbeResult(
        supported: true,
        localeId: PlayLocalSpeechLimits.localeId,
        recognizerAvailable: true,
        supportsOnDeviceRecognition: true,
      );

  @override
  Future<void> start({required String sessionId}) async {
    _c.add(
      PlayLocalSpeechEvent(
        sessionId: sessionId,
        type: PlayLocalSpeechEventType.started,
      ),
    );
  }

  @override
  Future<void> finish({required String sessionId}) async {}

  @override
  Future<void> cancel({required String sessionId}) async {
    _c.add(
      PlayLocalSpeechEvent(
        sessionId: sessionId,
        type: PlayLocalSpeechEventType.cancelled,
      ),
    );
  }

  @override
  Future<void> disposeSession() async {}
}

Future<void> _fonts() async {
  final inter = FontLoader('Inter')
    ..addFont(rootBundle.load('assets/fonts/Inter-Regular.ttf'))
    ..addFont(rootBundle.load('assets/fonts/Inter-SemiBold.ttf'))
    ..addFont(rootBundle.load('assets/fonts/Inter-Medium.ttf'));
  await inter.load();
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root != null) {
    final file = File(
      '$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    );
    if (file.existsSync()) {
      final icons = FontLoader('MaterialIcons')
        ..addFont(Future.value(ByteData.sublistView(file.readAsBytesSync())));
      await icons.load();
    }
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(_fonts);

  testWidgets('SHOT composer com microfone', (tester) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final port = _FakePort();
    final controller = PlayConversationController(
      capabilities: AssistantCapabilities.localPlayLocalPhotoAttach().copyWith(
        canPlayLocalSpeechInput: true,
        canPlayLocalPhotoAttach: true,
      ),
      speechPort: port,
      clock: () => DateTime.utc(2026, 10, 28, 20, 30),
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: Scaffold(
          backgroundColor: Colors.black,
          body: PlayWorkspacePanel(
            capabilities: controller.capabilities,
            controller: controller,
            speechPort: port,
            now: DateTime(2026, 10, 28, 15, 30),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await precacheImage(
        const AssetImage('assets/agenda/dj_pro_ai.png'),
        tester.element(find.byType(MaterialApp)),
      );
    });
    await tester.pumpAndSettle();

    final mic = find.byKey(const Key('play_local_speech_start'));
    stdout.writeln('SHOT mic encontrado=${mic.evaluate().length}');
    if (mic.evaluate().isNotEmpty) {
      final r = tester.getRect(mic);
      stdout.writeln(
        'SHOT mic rect ${r.left.toStringAsFixed(0)}..'
        '${r.right.toStringAsFixed(0)} | ${r.top.toStringAsFixed(0)}..'
        '${r.bottom.toStringAsFixed(0)}',
      );
    }
    final send = find.byIcon(Icons.arrow_upward_rounded);
    if (send.evaluate().isNotEmpty) {
      final r = tester.getRect(send.first);
      stdout.writeln(
        'SHOT send x=${r.left.toStringAsFixed(0)}..'
        '${r.right.toStringAsFixed(0)}',
      );
    }

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('shots_check/dj_composer_mic.png'),
    );
  });
}
