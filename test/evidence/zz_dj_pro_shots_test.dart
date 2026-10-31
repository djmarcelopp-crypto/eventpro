import 'dart:async';
import 'dart:io';

import 'package:eventpro/app/router/app_router.dart';
import 'package:eventpro/core/theme/app_theme.dart';
import 'package:eventpro/features/assistant/domain/play_voice_output/play_voice_output.dart';
import 'package:eventpro/features/assistant/domain/play_local_speech/play_local_speech.dart';
import 'package:eventpro/features/assistant/presentation/play/play_page.dart';
import 'package:eventpro/features/assistant/presentation/play/play_widgets.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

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
  Future<void> start({required String sessionId}) async {}

  @override
  Future<void> finish({required String sessionId}) async {}

  @override
  Future<void> cancel({required String sessionId}) async {}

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
    final dir = '$root/bin/cache/artifacts/material_fonts';
    final roboto = FontLoader('Roboto')
      ..addFont(
        Future.value(
          ByteData.sublistView(File('$dir/Roboto-Regular.ttf').readAsBytesSync()),
        ),
      );
    await roboto.load();
    final icons = FontLoader('MaterialIcons')
      ..addFont(
        Future.value(
          ByteData.sublistView(
            File('$dir/MaterialIcons-Regular.otf').readAsBytesSync(),
          ),
        ),
      );
    await icons.load();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(_fonts);

  Future<void> boot(
    WidgetTester tester, {
    Size size = const Size(430, 932),
    PlayVoiceOutput? voice,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    tester.view.padding = const FakeViewPadding(top: 59, bottom: 34);
    tester.view.viewPadding = const FakeViewPadding(top: 59, bottom: 34);
    addTearDown(tester.view.reset);

    final router = GoRouter(
      initialLocation: AppRoutes.assistant,
      routes: [
        GoRoute(
          path: AppRoutes.dashboard,
          builder: (_, _) => const Scaffold(body: Text('painel')),
        ),
        GoRoute(
          path: AppRoutes.assistant,
          builder: (_, _) => PlayPage(
            capabilities: AssistantCapabilities.localPlayLocalPhotoAttach()
                .copyWith(
                  canPlayLocalSpeechInput: true,
                  canPlayLocalPhotoAttach: true,
                ),
            speechPort: _FakePort(),
            voiceOutput: voice,
            userName: 'Marcelo PP Festas & Eventos',
            // Relógio fixo: a saudação segue a faixa horária, então sem isto a
            // captura mudaria de "Bom dia" para "Boa noite" conforme a hora em
            // que a suíte roda. 15h30 replica a prancha ("Boa tarde").
            now: DateTime(2026, 10, 28, 15, 30),
          ),
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp.router(
          theme: AppTheme.darkTheme,
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      final context = tester.element(find.byType(MaterialApp));
      for (final asset in const [
        'assets/branding/opper_pro/opper_pro_lockup_metal.png',
        'assets/agenda/dj_pro_ai.png',
      ]) {
        await precacheImage(AssetImage(asset), context);
      }
    });
    await tester.pump(const Duration(milliseconds: 900));
    await tester.pumpAndSettle();
  }

  testWidgets('SHOT dj pro ai', (tester) async {
    await boot(tester);

    // Medições de conferência contra a referência (tela 576×1024).
    for (final entry in {
      'identidade': find.byType(DjProOnlineIndicator),
      'back': find.byKey(const Key('dj_pro_header_back')),
      'mic': find.byKey(const Key('play_local_speech_start')),
      'campo': find.byType(TextField),
    }.entries) {
      if (entry.value.evaluate().isEmpty) {
        stdout.writeln('MED ${entry.key} AUSENTE');
        continue;
      }
      final r = tester.getRect(entry.value.first);
      stdout.writeln(
        'MED ${entry.key} x ${r.left.toStringAsFixed(1)}..'
        '${r.right.toStringAsFixed(1)} (w ${r.width.toStringAsFixed(1)}) '
        'y ${r.top.toStringAsFixed(1)}..${r.bottom.toStringAsFixed(1)} '
        '(h ${r.height.toStringAsFixed(1)})',
      );
    }
    final greeting = find.textContaining('Boa');
    if (greeting.evaluate().isNotEmpty) {
      final r = tester.getRect(greeting.first);
      stdout.writeln(
        'MED saudacao y ${r.top.toStringAsFixed(1)}..'
        '${r.bottom.toStringAsFixed(1)} x ${r.left.toStringAsFixed(1)}..'
        '${r.right.toStringAsFixed(1)}',
      );
    }
    stdout.writeln('CARDS agenda=${find.text('AGENDA').evaluate().length} '
        'orcamentos=${find.text('ORÇAMENTOS').evaluate().length}');
    stdout.writeln('IDENT online=${find.text('Online').evaluate().length} '
        'djpro=${find.text('DJ PRO AI').evaluate().length}');
    final robo = find.image(const AssetImage('assets/agenda/dj_pro_ai.png'));
    if (robo.evaluate().isNotEmpty) {
      final r = tester.getRect(robo.first);
      stdout.writeln('MED robo x ${r.left}..${r.right} y ${r.top}..${r.bottom}');
    }
    final sub = find.textContaining('preparar');
    if (sub.evaluate().isNotEmpty) {
      final r = tester.getRect(sub.first);
      stdout.writeln('MED subtitulo y ${r.top}..${r.bottom}');
    }
    if (find.text('Online').evaluate().isNotEmpty) {
      final r = tester.getRect(find.text('Online').first);
      stdout.writeln('MED online x ${r.left}..${r.right} y ${r.top}..${r.bottom}');
    }

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('shots_dj/dj_pro_ai_430.png'),
    );
  });

  testWidgets('SHOT dj pro ai com voz', (tester) async {
    // Estado de CONVERSA com sintetizador: o alto-falante do cabeçalho só
    // aparece depois do primeiro turno — é o que mantém a abertura idêntica à
    // referência oficial.
    await boot(tester, voice: _FakeVoiceOutput());
    expect(find.byKey(const Key('dj_pro_voice_toggle')), findsNothing);

    await tester.enterText(
      find.byType(TextField),
      'Vai chover amanhã?',
    );
    await tester.tap(find.byIcon(Icons.arrow_upward_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('dj_pro_voice_toggle')), findsOneWidget);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('shots_dj/dj_pro_ai_voz_430.png'),
    );
  });
}

/// Sintetizador falso: a captura precisa do controle visível, não de áudio.
class _FakeVoiceOutput implements PlayVoiceOutput {
  @override
  bool get isSupported => true;

  @override
  Future<void> speak(String text) async {}

  @override
  Future<void> stop() async {}

  @override
  Future<void> dispose() async {}
}
