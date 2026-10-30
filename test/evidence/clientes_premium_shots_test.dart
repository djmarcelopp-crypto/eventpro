// HARNESS DE EVIDÊNCIA — TELA DE CLIENTES (estado vazio premium).
//
// Sobe o `EventProApp` REAL (mesmo shell, mesma barra inferior aprovada da
// Home) com o repositório de clientes vazio e navega para `/clients`. Captura
// em 430×932 (iPhone de projeto da referência), 390×844 e 375×812, com a área
// segura de iPhone (barra de status 44 / home indicator 34).
//
// Também confere, sem depender de olho, que nenhum texto da tela é cortado e
// que o cabeçalho com a ação "Novo cliente" (lista com clientes) continua
// íntegro.
//
// Rodar (e regravar as prévias):
//   flutter test test/evidence/clientes_premium_shots_test.dart --update-goldens
import 'dart:io';

import 'package:eventpro/app/router/app_router.dart';
import 'package:eventpro/features/clients/widgets/clients_page_header.dart';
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
    final clipped = render.didExceedMaxLines;
    final overflowX = rect.right > width + 0.5 || rect.left < -0.5;
    if (clipped || overflowX) {
      cut++;
      debugPrint(
        'CORTE[$label] "$text" x=${rect.left.toStringAsFixed(0)}..'
        '${rect.right.toStringAsFixed(0)} caixa=${rect.width.toStringAsFixed(0)} '
        'reticencias=$clipped foraDaTela=$overflowX',
      );
    }
  }
  debugPrint('CORTES[$label] = $cut');
  return cut;
}

/// Imprime a geometria real da composição (para comparar com a referência,
/// medida em px/pt na prancha).
void _reportLayout(WidgetTester tester, String label) {
  void rect(String name, Finder finder) {
    if (finder.evaluate().isEmpty) {
      debugPrint('GEO[$label] $name = ausente');
      return;
    }
    final r = tester.getRect(finder.first);
    debugPrint(
      'GEO[$label] $name x=${r.left.toStringAsFixed(1)}..'
      '${r.right.toStringAsFixed(1)} y=${r.top.toStringAsFixed(1)}..'
      '${r.bottom.toStringAsFixed(1)} (${r.width.toStringAsFixed(1)} x '
      '${r.height.toStringAsFixed(1)})',
    );
  }

  rect('appBar', find.byType(AppBar));
  rect('back', find.byKey(const Key('client_back_button')));
  rect('comercial', find.text('COMERCIAL'));
  rect('titulo', find.descendant(
    of: find.byType(AppBar),
    matching: find.text('Clientes'),
  ));
  rect('icone', find.byIcon(Icons.people_outline));
  rect('tituloVazio', find.text('Nenhum cliente cadastrado'));
  rect('apoio', find.text('Cadastre seu primeiro cliente para começar.'));
  rect('acao', find.text('Novo cliente'));
  rect('barra', find.byKey(const Key('app_shell_bottom_bar')));
}

/// Abre a tela de Clientes no app real, com a área segura de iPhone.
Future<void> _openClients(
  WidgetTester tester,
  Size size, {
  double textScale = 1,
  bool withInsets = true,
}) async {
  if (withInsets) {
    tester.view.padding = const FakeViewPadding(top: 44, bottom: 34);
    tester.view.viewPadding = const FakeViewPadding(top: 44, bottom: 34);
  }
  await boot.debugBoot(tester, size, textScale: textScale);
  AppRouter.router.go(AppRoutes.clients);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 700));
}

Future<void> _shot(WidgetTester tester, String name) async {
  await expectLater(
    find.byType(MaterialApp),
    matchesGoldenFile('shots_clientes/$name.png'),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(_fonts);

  for (final entry in const [
    (Size(430, 932), '430x932'),
    (Size(390, 844), '390x844'),
    (Size(375, 812), '375x812'),
  ]) {
    final (size, name) = entry;

    testWidgets('clientes vazio $name', (tester) async {
      await _openClients(tester, size);
      expect(find.text('Nenhum cliente cadastrado'), findsOneWidget);
      expect(
        find.text('Cadastre seu primeiro cliente para começar.'),
        findsOneWidget,
      );
      expect(find.text('Novo cliente'), findsOneWidget);
      expect(find.text('COMERCIAL'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(AppBar),
          matching: find.text('Clientes'),
        ),
        findsOneWidget,
      );
      expect(find.text('OPPER PRO'), findsNothing);
      expect(_reportTexts(tester, 'clientes_$name', size.width), 0);
      _reportLayout(tester, name);
      await _shot(tester, 'clientes_vazio_$name');
    });
  }

  testWidgets('clientes vazio — fonte 1,3x', (tester) async {
    await _openClients(tester, const Size(430, 932), textScale: 1.3);
    expect(_reportTexts(tester, 'clientes_fonte130', 430), 0);
    await _shot(tester, 'clientes_vazio_fonte130_430x932');
  });

  testWidgets('cabeçalho com lista preenchida (ação Novo cliente)', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1.0;
    tester.view.padding = const FakeViewPadding(top: 44, bottom: 34);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(useMaterial3: true, brightness: Brightness.dark),
        home: Scaffold(
          backgroundColor: Colors.black,
          appBar: ClientsPageHeader(
            title: 'Clientes',
            onNewClient: () {},
            showNewClientButton: true,
          ),
          body: const ColoredBox(color: Colors.black),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Novo cliente'), findsOneWidget);
    expect(find.byKey(const Key('client_back_button')), findsOneWidget);
    expect(_reportTexts(tester, 'clientes_header_acao', 430), 0);
    await _shot(tester, 'clientes_header_com_acao_430x932');
  });
}
