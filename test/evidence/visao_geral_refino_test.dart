// HARNESS DE EVIDÊNCIA — VISÃO GERAL MOBILE (ajuste fino).
//
// Mede, com a tipografia real do app (Inter + Playfair) e nas larguras reais de
// iPhone (375 / 390 / 430), os quatro pontos do pedido de ajuste:
//   1. saudação (o nome dourado corta?);
//   2. cartões de HOJE (altura / alinhamento / hierarquia);
//   3. RESUMO DO DIA (rótulo "Receita prevista" cortado?);
//   4. folgas, filetes e acabamento.
//
// Toda tinta que estoura a própria caixa (reticências) ou a tela é impressa no
// log com a largura que precisava e a que recebeu — a conferência não depende
// de olho.
//
// Rodar (e regravar as prévias):
//   flutter test test/evidence/visao_geral_refino_test.dart --update-goldens
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'visao_geral_mobile_shots_test.dart' as shots;

Future<void> _fonts() async {
  final inter = FontLoader('Inter')
    ..addFont(rootBundle.load('assets/fonts/Inter-Regular.ttf'))
    ..addFont(rootBundle.load('assets/fonts/Inter-SemiBold.ttf'));
  await inter.load();
  final serif = FontLoader('Playfair Display')
    ..addFont(rootBundle.load('assets/fonts/PlayfairDisplay.ttf'));
  await serif.load();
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
    final painter = TextPainter(
      text: render.text,
      textDirection: render.textDirection,
      maxLines: null,
    )..layout();
    final overflowX = rect.right > width + 0.5;
    final clipped = render.didExceedMaxLines;
    if (clipped || overflowX) {
      cut++;
      debugPrint(
        'CORTE[$label] "$text" x=${rect.left.toStringAsFixed(0)}..'
        '${rect.right.toStringAsFixed(0)} caixa=${rect.width.toStringAsFixed(0)}'
        ' precisa=${painter.width.toStringAsFixed(0)} '
        'reticencias=$clipped foraDaTela=$overflowX',
      );
    }
  }
  debugPrint('CORTES[$label] = $cut');
  return cut;
}

Future<void> _shot(WidgetTester tester, String name) async {
  await expectLater(
    find.byType(MaterialApp),
    matchesGoldenFile('shots_visao_geral_refino/$name.png'),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(_fonts);

  for (final entry in const [
    (Size(375, 812), '375'),
    (Size(390, 844), '390'),
    (Size(430, 932), '430'),
  ]) {
    final (size, name) = entry;

    testWidgets('visão geral $name — nada cortado', (tester) async {
      await shots.debugBoot(tester, size);
      expect(_reportTexts(tester, 'visao_geral_$name', size.width), 0);
      await _shot(tester, 'visao_geral_$name');
    });
  }

  testWidgets('visão geral — nome fantasia longo não corta', (tester) async {
    await shots.debugBootLongName(tester);
    expect(_reportTexts(tester, 'nome_longo_430', 430), 0);
    await _shot(tester, 'visao_geral_nome_longo_430');
  });

  testWidgets('visão geral — acessibilidade 1,3× não corta', (tester) async {
    await shots.debugBoot(tester, const Size(430, 932), textScale: 1.3);
    expect(_reportTexts(tester, 'fonte130_430', 430), 0);
    await _shot(tester, 'visao_geral_fonte130_430');
  });
}
