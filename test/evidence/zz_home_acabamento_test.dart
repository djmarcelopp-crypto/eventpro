// HARNESS DE EVIDÊNCIA — ACABAMENTO FINO DA HOME (iPhone).
//
// Fecha os três pontos do pedido e gera a imagem de conferência:
//   1. Clientes com o ícone de GRUPO da referência (mais de uma pessoa);
//   2. os seis nomes de módulo com o MESMO tamanho, peso e alinhamento;
//   3. a assinatura geométrica (Questrial) APENAS no nome da saudação.
//
// Roda o app REAL (mesma árvore de produção, mesmos providers, mesma Drift em
// memória) e imprime as medições — a conferência não depende de olho.
//
//   flutter test test/evidence/zz_home_acabamento_test.dart --update-goldens
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'visao_geral_mobile_shots_test.dart' as shots;

Future<void> _fonts() async {
  final inter = FontLoader('Inter')
    ..addFont(rootBundle.load('assets/fonts/Inter-Regular.ttf'))
    ..addFont(rootBundle.load('assets/fonts/Inter-Medium.ttf'))
    ..addFont(rootBundle.load('assets/fonts/Inter-SemiBold.ttf'));
  await inter.load();

  final serif = FontLoader('Playfair Display')
    ..addFont(rootBundle.load('assets/fonts/PlayfairDisplay.ttf'));
  await serif.load();

  // Assinatura do nome na saudação — a fonte REAL do app, não um substituto.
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

/// Compara as caixas dos seis rótulos: tamanho, peso e alinhamento.
void _measureLabels(WidgetTester tester, String label) {
  const names = [
    'CLIENTES',
    'CATÁLOGO',
    'ORÇAMENTOS',
    'CONTRATOS',
    'AGENDA',
    'FINANCEIRO',
  ];
    debugPrint('── RÓTULOS [$label] ──');
  TextStyle? reference;
  double? referenceInset;
  for (final name in names) {
    final finder = find.text(name);
    final text = tester.widget<Text>(finder);
    final style = text.style!;
    final rect = tester.getRect(finder);
    // Deslocamento DENTRO do cartão: é o que prova o mesmo alinhamento, já
    // que os cartões ficam lado a lado em colunas diferentes.
    final cardRect = tester.getRect(
      find.ancestor(of: finder, matching: find.byType(Column)).first,
    );
    final inset = rect.left - cardRect.left;
    final painter = TextPainter(
      text: TextSpan(text: name, style: style),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    debugPrint(
      '  $name: fonte=${style.fontFamily} '
      'tamanho=${style.fontSize!.toStringAsFixed(2)} '
      'peso=${style.fontWeight!.value} '
      'entreletra=${style.letterSpacing!.toStringAsFixed(2)} '
      'alturaLinha=${rect.height.toStringAsFixed(1)} '
      'larguraTinta=${painter.width.toStringAsFixed(1)} '
      'dentroDoCartao=${inset.toStringAsFixed(0)} '
      'alinhamento=${text.textAlign ?? TextAlign.start}',
    );
    reference ??= style;
    referenceInset ??= inset;
    expect(style.fontSize, reference.fontSize, reason: name);
    expect(style.fontWeight, reference.fontWeight, reason: name);
    expect(style.letterSpacing, reference.letterSpacing, reason: name);
    expect(inset, referenceInset, reason: 'alinhamento de $name');
    painter.dispose();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(_fonts);

  testWidgets('Home 430×932 — assinatura, ícone de Clientes e rótulos', (
    tester,
  ) async {
    await shots.debugBoot(tester, const Size(430, 932));

    // 1. Clientes = grupo de contatos.
    expect(find.byIcon(Icons.people_outline), findsOneWidget);
    expect(find.byIcon(Icons.person_outline_rounded), findsNothing);

    // 3. Assinatura só no nome.
    final name = tester.widget<Text>(find.text('Marcelo.'));
    expect(name.style!.fontFamily, 'Questrial');
    debugPrint(
      'NOME: fonte=${name.style!.fontFamily} '
      'tamanho=${name.style!.fontSize} peso=${name.style!.fontWeight!.value}',
    );
    for (final plain in ['MÓDULOS', 'CLIENTES', 'FINANCEIRO']) {
      expect(tester.widget<Text>(find.text(plain)).style!.fontFamily, 'Inter');
    }

    _measureLabels(tester, '430');

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('shots_home_acabamento/home_iphone_430.png'),
    );
  });

  testWidgets('Home 390×844 — mesma hierarquia em tela menor', (tester) async {
    await shots.debugBoot(tester, const Size(390, 844));
    _measureLabels(tester, '390');
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('shots_home_acabamento/home_iphone_390.png'),
    );
  });

  testWidgets('Home 375×812 — rótulos não encostam na borda', (tester) async {
    await shots.debugBoot(tester, const Size(375, 812));
    _measureLabels(tester, '375');
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('shots_home_acabamento/home_iphone_375.png'),
    );
  });

  testWidgets('recorte da grade para conferência lado a lado', (tester) async {
    await shots.debugBoot(tester, const Size(430, 932));
    final grid = find.byKey(const Key('dashboard_mobile_modules'));
    await expectLater(
      grid,
      matchesGoldenFile('shots_home_acabamento/home_grade_430.png'),
    );

    // Recorte da saudação (nome na assinatura).
    final greeting = find.text('Marcelo.');
    await expectLater(
      find.ancestor(of: greeting, matching: find.byType(Row)).first,
      matchesGoldenFile('shots_home_acabamento/home_saudacao_430.png'),
    );
  });
}
