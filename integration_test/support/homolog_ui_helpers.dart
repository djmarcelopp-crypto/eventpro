// Helpers compartilhados dos testes de interface em container de HOMOLOGAÇÃO.
//
// Nada aqui acessa o banco oficial: os testes que usam estes helpers só rodam
// com o Runner compilado para um bundle id `com.example.eventpro.homologNNN`.
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:eventpro/features/financial/models/financial_receipt.dart';
import 'package:eventpro/features/financial/receipts/pdf/models/financial_receipt_pdf_data.dart';
import 'package:eventpro/features/financial/receipts/pdf/providers/financial_receipt_pdf_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider/path_provider.dart';

/// Chave do `RepaintBoundary` que envolve o app nos testes de homologação.
const homologScreenshotKey = Key('homolog_screenshot_boundary');

/// Garante que o processo está rodando no container isolado e devolve o
/// diretório de apoio da aplicação.
Future<Directory> assertHomologContainer() async {
  final support = await getApplicationSupportDirectory();
  expect(
    support.path.contains('.homolog'),
    isTrue,
    reason: 'o teste só pode rodar em container de homologação; '
        'este processo está em "${support.path}"',
  );
  // ignore: avoid_print
  print('CONTAINER DO TESTE: ${support.path}');
  return support;
}

String allText() {
  final root = WidgetsBinding.instance.rootElement;
  if (root == null) return '';
  final buffer = StringBuffer();
  void visit(Element element) {
    final widget = element.widget;
    if (widget is Text) buffer.writeln(widget.data ?? '');
    element.visitChildren(visit);
  }

  visit(root);
  return buffer.toString();
}

Future<void> pumpUntil(
  WidgetTester tester,
  bool Function() condition, {
  Duration budget = const Duration(seconds: 90),
  String? because,
}) async {
  final end = DateTime.now().add(budget);
  while (DateTime.now().isBefore(end)) {
    await tester.pump(const Duration(milliseconds: 250));
    if (condition()) return;
  }
  // ignore: avoid_print
  print('TEXTO NA TELA NO TIMEOUT:\n${allText()}');
  fail('tempo esgotado esperando ${because ?? 'a condição'}');
}

/// Aguarda o raster assíncrono do `PdfPreview` concluir.
Future<void> settle(WidgetTester tester, [int seconds = 3]) async {
  for (var i = 0; i < seconds * 4; i++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
}

/// Descarta o erro de raster do pacote `printing` disparado ao desmontar a
/// pré-visualização. Qualquer outro erro volta para o framework de testes.
void drainRasterErrors() {
  for (var i = 0; i < 5; i++) {
    final error = TestWidgetsFlutterBinding.instance.takeException();
    if (error == null) return;
    final isRaster = error is RangeError &&
        '${error.stackTrace ?? ''}'.contains('printing');
    if (!isRaster) {
      // ignore: only_throw_errors
      throw error;
    }
  }
}

ProviderContainer containerOf(WidgetTester tester) {
  return ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));
}

Future<void> waitNoSnackBar(WidgetTester tester) async {
  await pumpUntil(
    tester,
    () => find.byType(SnackBar).evaluate().isEmpty,
    budget: const Duration(seconds: 20),
    because: 'o aviso flutuante sair da frente dos botões',
  );
}

Future<void> waitReceiptButton(WidgetTester tester) async {
  final finder = find.byKey(const Key('financial_entry_receipt_button'));
  await pumpUntil(
    tester,
    () =>
        finder.evaluate().isNotEmpty &&
        tester.widget<IconButton>(finder).onPressed != null,
    because: 'o botão de emitir recibo habilitado',
  );
  await settle(tester, 1);
}

Future<void> maybeEnterPayer(WidgetTester tester) async {
  final payer = find.byKey(const Key('financial_receipt_payer'));
  final field = find.descendant(of: payer, matching: find.byType(TextField));
  final controller = tester.widget<TextField>(field).controller!;
  if (controller.text.trim().isEmpty) {
    await tester.tap(field);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.enterText(field, 'Cliente Homologação');
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> selectPix(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('financial_receipt_payment_method')));
  await tester.pump(const Duration(milliseconds: 400));
  await tester.tap(find.text('Pix').last);
  await tester.pump(const Duration(milliseconds: 300));
}

/// Captura a tela real do app (widgets + overlay) em PNG para evidência.
Future<void> screenshot(
  WidgetTester tester,
  Directory dir,
  String fileName,
) async {
  try {
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(homologScreenshotKey),
    );
    final image = await boundary.toImage(pixelRatio: 2);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    if (data == null) return;
    final file = File('${dir.path}/$fileName');
    await file.writeAsBytes(data.buffer.asUint8List(), flush: true);
    // ignore: avoid_print
    print('TELA CAPTURADA: ${file.path}');
  } catch (error) {
    // ignore: avoid_print
    print('AVISO: não foi possível capturar $fileName: $error');
  }
}

/// Grava o PDF do recibo no diretório de evidências usando o MESMO gerador do
/// app (não é um PDF sintético).
Future<Uint8List> generatePdf(
  ProviderContainer container,
  FinancialReceipt receipt,
  Directory evidenceDir,
  String fileName,
) async {
  final fonts = await container.read(financialReceiptPdfFontsProvider.future);
  final logo = await container.read(financialReceiptLogoProvider.future);
  final bytes = await container
      .read(financialReceiptPdfGeneratorProvider)
      .generate(
        data: FinancialReceiptPdfData(
          receipt: receipt,
          copyNumber: receipt.copyCount,
          issuedAt: receipt.lastIssuedAt,
          logoBytes: logo,
        ),
        fonts: fonts,
      );
  final file = File('${evidenceDir.path}/$fileName');
  await file.writeAsBytes(bytes, flush: true);
  // ignore: avoid_print
  print('PDF GERADO: ${file.path} (${bytes.length} bytes)');
  return bytes;
}
