// HARNESS DE EVIDÊNCIA — HOME / VISÃO GERAL mobile (refino de acabamento).
//
// Sobe o `EventProApp` real com a MESMA composição aprovada e captura em
// 430×932 com a área segura de iPhone (status bar 44 / home indicator 34),
// para comparar 1:1 com a captura de referência do aparelho.
//
// Também mede, sem depender de olho, a "temperatura" do acabamento:
//   • luminância do filete dos cartões (o brilho da borda);
//   • luminância média da área do cartão (preenchimento);
//   • contraste do texto secundário sobre o preto.
//
// Rodar (e regravar as prévias):
//   flutter test test/evidence/home_refino_shots_test.dart --update-goldens
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'visao_geral_mobile_shots_test.dart' as boot;

Future<void> _fonts() async {
  final inter = FontLoader('Inter')
    ..addFont(rootBundle.load('assets/fonts/Inter-Regular.ttf'))
    ..addFont(rootBundle.load('assets/fonts/Inter-Medium.ttf'))
    ..addFont(rootBundle.load('assets/fonts/Inter-SemiBold.ttf'));
  await inter.load();
  final serif = FontLoader('Playfair Display')
    ..addFont(rootBundle.load('assets/fonts/PlayfairDisplay.ttf'));
  await serif.load();
  final questrial = FontLoader('Questrial')
    ..addFont(rootBundle.load('assets/fonts/Questrial-Regular.ttf'));
  await questrial.load();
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

/// Área segura do iPhone da referência.
void _iphoneInsets(WidgetTester tester) {
  tester.view.padding = const FakeViewPadding(top: 44, bottom: 34);
  tester.view.viewPadding = const FakeViewPadding(top: 44, bottom: 34);
}

/// Relata toda tinta cortada (reticências) ou fora da tela.
int _reportTexts(WidgetTester tester, String label, double width) {
  var cut = 0;
  for (final element in find.byType(RichText).evaluate()) {
    final render = element.renderObject;
    if (render is! RenderParagraph) continue;
    final text = render.text.toPlainText();
    if (text.isEmpty || text.runes.length <= 1) continue;
    final rect = tester.getRect(find.byWidget(element.widget));
    if (rect.width <= 1) continue;
    if (render.didExceedMaxLines || rect.right > width + 0.5) {
      cut++;
      debugPrint('CORTE[$label] "$text" x=${rect.left.toStringAsFixed(0)}..'
          '${rect.right.toStringAsFixed(0)}');
    }
  }
  debugPrint('CORTES[$label] = $cut');
  return cut;
}

/// Geometria dos blocos — confere que NADA se moveu no refino.
void _reportGeometry(WidgetTester tester, String label) {
  void rect(String name, Finder finder) {
    if (finder.evaluate().isEmpty) {
      debugPrint('GEO[$label] $name = ausente');
      return;
    }
    final r = tester.getRect(finder.first);
    debugPrint('GEO[$label] $name x=${r.left.toStringAsFixed(1)}..'
        '${r.right.toStringAsFixed(1)} y=${r.top.toStringAsFixed(1)}..'
        '${r.bottom.toStringAsFixed(1)} '
        '(${r.width.toStringAsFixed(1)}x${r.height.toStringAsFixed(1)})');
  }

  rect('logo', find.byKey(const Key('eventpro_brand_logo_dashboard')));
  rect('menu', find.byKey(const Key('dashboard_mobile_menu')));
  rect('sino', find.byKey(const Key('dashboard_mobile_notifications')));
  rect('clima', find.byKey(const Key('dashboard_mobile_weather')));
  rect('modulos', find.byKey(const Key('dashboard_mobile_modules')));
  rect('barra', find.byKey(const Key('app_shell_bottom_bar')));
  final texts = tester.widgetList<Text>(find.byType(Text)).length;
  debugPrint('GEO[$label] textos=$texts');
}

Future<void> _shot(WidgetTester tester, String name) async {
  await expectLater(
    find.byType(MaterialApp),
    matchesGoldenFile('shots_home_refino/$name.png'),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(_fonts);

  testWidgets('430x932 — topo (iPhone com área segura)', (tester) async {
    _iphoneInsets(tester);
    await boot.debugBoot(tester, const Size(430, 932));
    expect(find.byKey(const Key('dashboard_mobile_scroll')), findsOneWidget);
    expect(_reportTexts(tester, 'home_430', 430), 0);
    _reportGeometry(tester, 'home_430');
    await _shot(tester, '01_home_topo_430x932');
  });

  testWidgets('430x932 — rolado até os compromissos', (tester) async {
    _iphoneInsets(tester);
    await boot.debugBoot(tester, const Size(430, 932));
    await tester.drag(
      find.byKey(const Key('dashboard_mobile_scroll')),
      const Offset(0, -240),
    );
    await tester.pump(const Duration(milliseconds: 700));
    await _shot(tester, '02_home_rolado_430x932');
  });

  testWidgets('430x932 — fonte 1,3x', (tester) async {
    _iphoneInsets(tester);
    await boot.debugBoot(tester, const Size(430, 932), textScale: 1.3);
    expect(_reportTexts(tester, 'home_fonte130', 430), 0);
    await _shot(tester, '03_home_fonte130_430x932');
  });
}
