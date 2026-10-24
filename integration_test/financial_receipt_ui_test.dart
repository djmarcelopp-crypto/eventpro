// RECIBOS DO FINANCEIRO — HOMOLOGAÇÃO COM O APP REAL (FASE 1: EMISSÃO).
//
// Roda o app de verdade (widgets + Riverpod + Drift) contra o container
// `com.example.eventpro.homolog118`, semeado com uma CÓPIA do banco ativo.
// O bundle id do Runner é o de homologação: o banco oficial nunca é aberto.
//
// CENÁRIOS
// A) Pagamento PARCIAL de R$ 4.000,00 na receita real "Fatura INV-2026-0007"
//    (R$ 10.000,00): o recibo precisa registrar saldo de R$ 6.000,00 e o
//    lançamento precisa permanecer pago e com o mesmo valor.
// B) Segunda via do MESMO documento: mesmo número, contador de vias = 2.
// C) Pagamento INTEGRAL de R$ 3.000,00 em "Entrada Casamento Maria Vitória e
//    Lucas": quitação do lançamento.
// D) Histórico em /financial/receipts lista os documentos emitidos.
//
// A persistência depois de fechar e reabrir o app é verificada na FASE 2
// (`financial_receipt_persistence_ui_test.dart`), executada num processo novo
// sobre o MESMO container.
//
// Os PDFs reais e as capturas de tela são gravados no container de
// homologação para conferência posterior.
import 'dart:io';

import 'package:eventpro/app/router/app_router.dart';
import 'package:eventpro/features/financial/providers/financial_entries_provider.dart';
import 'package:eventpro/features/financial/providers/financial_receipts_provider.dart';
import 'package:eventpro/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'support/homolog_ui_helpers.dart';

/// Receita real já confirmada no banco (R$ 10.000,00, fatura paga).
const _partialEntryId = '01a0d494-3b10-72a2-80ee-4aa6e6cc268f';
const _partialEntryAmount = 1000000;

/// Receita real já confirmada no banco (R$ 3.000,00, entrada de casamento).
const _integralEntryId = '01a06891-f9ba-7f38-bd3e-b710065362b8';
const _integralEntryAmount = 300000;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('emite recibo parcial, segunda via e recibo integral pelo app '
      'real, sem alterar os lançamentos', (tester) async {
    final support = await assertHomologContainer();
    final evidenceDir = Directory('${support.path}/recibos_evidencia');
    await evidenceDir.create(recursive: true);

    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const ProviderScope(
        child: RepaintBoundary(
          key: homologScreenshotKey,
          child: EventProApp(),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 2));
    if (allText().contains('Entrar')) {
      await tester.tap(find.text('Entrar').last);
      await tester.pump(const Duration(seconds: 1));
    }
    await pumpUntil(
      tester,
      () => allText().contains('Visão Geral'),
      because: 'a tela inicial do app',
    );
    final container = containerOf(tester);

    // --- Estado inicial dos lançamentos reais ------------------------------
    await pumpUntil(
      tester,
      () => container.read(financialEntriesProvider).hasValue,
      because: 'os lançamentos reais',
    );
    final entriesBefore = container.read(financialEntriesProvider).value!;
    final partialBefore = entriesBefore.firstWhere(
      (entry) => entry.id == _partialEntryId,
    );
    final integralBefore = entriesBefore.firstWhere(
      (entry) => entry.id == _integralEntryId,
    );
    expect(partialBefore.amountCents, _partialEntryAmount);
    expect(partialBefore.isPaid, isTrue);
    expect(integralBefore.amountCents, _integralEntryAmount);
    expect(integralBefore.isPaid, isTrue);

    // --- A) recibo PARCIAL pela interface real -----------------------------
    AppRouter.router.go('/financial/$_partialEntryId');
    await waitReceiptButton(tester);
    await tester.tap(find.byKey(const Key('financial_entry_receipt_button')));
    await pumpUntil(
      tester,
      () =>
          find
              .byKey(const Key('financial_receipt_issue_dialog'))
              .evaluate()
              .isNotEmpty,
      because: 'o formulário de emissão',
    );

    await maybeEnterPayer(tester);
    final amountField = find.descendant(
      of: find.byKey(const Key('financial_receipt_amount')),
      matching: find.byType(TextField),
    );
    await tester.tap(amountField);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.enterText(amountField, '4000');
    await tester.pump(const Duration(milliseconds: 200));
    await selectPix(tester);
    await screenshot(tester, evidenceDir, '01_formulario_recibo_parcial.png');

    await waitNoSnackBar(tester);
    await tester.tap(find.byKey(const Key('financial_receipt_confirm_button')));
    await pumpUntil(
      tester,
      () => find
          .byKey(const Key('financial_receipt_preview_screen'))
          .evaluate()
          .isNotEmpty,
      because: 'a pré-visualização do recibo emitido',
    );
    await pumpUntil(
      tester,
      () => find
          .byKey(const Key('financial_receipt_pdf_preview'))
          .evaluate()
          .isNotEmpty,
      because: 'o PDF real renderizado',
    );
    await settle(tester, 3);
    await screenshot(
      tester,
      evidenceDir,
      '02_preview_recibo_parcial_1via.png',
    );
    // ignore: avoid_print
    print('PRÉ-VISUALIZAÇÃO PDF REAL: ok');

    final afterPartial = container.read(financialReceiptsProvider).value!;
    expect(afterPartial, hasLength(1));
    final partialReceipt = afterPartial.single;
    expect(partialReceipt.receivedAmountCents, 400000);
    expect(partialReceipt.entryAmountCents, _partialEntryAmount);
    expect(partialReceipt.remainingAmountCents, 600000);
    expect(partialReceipt.isPartial, isTrue);
    expect(partialReceipt.copyCount, 1);
    // ignore: avoid_print
    print(
      'RECIBO PARCIAL: ${partialReceipt.number} · recebido '
      '${partialReceipt.receivedAmountCents} · saldo '
      '${partialReceipt.remainingAmountCents} · via ${partialReceipt.copyCount}',
    );
    await generatePdf(
      container,
      partialReceipt,
      evidenceDir,
      'recibo_parcial_1via.pdf',
    );

    // --- B) segunda via do MESMO documento --------------------------------
    await waitNoSnackBar(tester);
    await tester.ensureVisible(
      find.byKey(const Key('financial_receipt_second_copy_button')),
    );
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(
      find.byKey(const Key('financial_receipt_second_copy_button')),
    );
    await pumpUntil(
      tester,
      () => container
              .read(financialReceiptsProvider)
              .value
              ?.any(
                (receipt) =>
                    receipt.id == partialReceipt.id && receipt.copyCount == 2,
              ) ??
          false,
      because: 'a segunda via registrada',
    );
    final secondCopy = container
        .read(financialReceiptsProvider)
        .value!
        .firstWhere((receipt) => receipt.id == partialReceipt.id);
    expect(secondCopy.number, partialReceipt.number);
    expect(secondCopy.receivedAmountCents, partialReceipt.receivedAmountCents);
    // ignore: avoid_print
    print('SEGUNDA VIA: ${secondCopy.number} · vias ${secondCopy.copyCount}');
    await settle(tester, 3);
    await screenshot(
      tester,
      evidenceDir,
      '03_preview_recibo_parcial_2via.png',
    );
    await generatePdf(
      container,
      secondCopy,
      evidenceDir,
      'recibo_parcial_2via.pdf',
    );

    // --- C) recibo INTEGRAL pela interface real ----------------------------
    await settle(tester, 3);
    AppRouter.router.go('/financial/$_integralEntryId');
    drainRasterErrors();
    await waitReceiptButton(tester);
    await tester.ensureVisible(
      find.byKey(const Key('financial_entry_receipt_button')),
    );
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.byKey(const Key('financial_entry_receipt_button')));
    await pumpUntil(
      tester,
      () =>
          find
              .byKey(const Key('financial_receipt_issue_dialog'))
              .evaluate()
              .isNotEmpty,
      because: 'o formulário do recibo integral',
    );
    await waitNoSnackBar(tester);
    await maybeEnterPayer(tester);
    await selectPix(tester);
    await screenshot(tester, evidenceDir, '04_formulario_recibo_integral.png');
    await tester.tap(find.byKey(const Key('financial_receipt_confirm_button')));
    await pumpUntil(
      tester,
      () => find
          .byKey(const Key('financial_receipt_pdf_preview'))
          .evaluate()
          .isNotEmpty,
      because: 'o PDF do recibo integral',
    );
    await settle(tester, 3);
    await screenshot(
      tester,
      evidenceDir,
      '05_preview_recibo_integral_1via.png',
    );

    final allReceipts = container.read(financialReceiptsProvider).value!;
    final integralReceipt = allReceipts.firstWhere(
      (receipt) => receipt.entryId == _integralEntryId,
    );
    expect(integralReceipt.entryAmountCents, _integralEntryAmount);
    expect(integralReceipt.receivedAmountCents, _integralEntryAmount);
    expect(integralReceipt.remainingAmountCents, 0);
    expect(integralReceipt.isSettled, isTrue);
    // ignore: avoid_print
    print(
      'RECIBO INTEGRAL: ${integralReceipt.number} · recebido '
      '${integralReceipt.receivedAmountCents} · saldo '
      '${integralReceipt.remainingAmountCents}',
    );
    await generatePdf(
      container,
      integralReceipt,
      evidenceDir,
      'recibo_integral_1via.pdf',
    );

    // --- D) histórico rastreável ------------------------------------------
    AppRouter.router.go('/financial/receipts');
    drainRasterErrors();
    await pumpUntil(
      tester,
      () =>
          find.byKey(const Key('financial_receipts_screen')).evaluate().isNotEmpty,
      because: 'o histórico de recibos',
    );
    await pumpUntil(
      tester,
      () =>
          allText().contains(partialReceipt.number) &&
          allText().contains(integralReceipt.number),
      because: 'os dois recibos no histórico',
    );
    // ignore: avoid_print
    print('HISTÓRICO: ${partialReceipt.number} e ${integralReceipt.number} '
        'listados em /financial/receipts');
    await screenshot(tester, evidenceDir, '06_historico_recibos.png');

    // --- Preservação dos lançamentos --------------------------------------
    await container.read(financialEntriesProvider.notifier).reload();
    final entriesAfter = container.read(financialEntriesProvider).value!;
    final partialAfter = entriesAfter.firstWhere(
      (entry) => entry.id == _partialEntryId,
    );
    final integralAfter = entriesAfter.firstWhere(
      (entry) => entry.id == _integralEntryId,
    );
    expect(partialAfter.amountCents, partialBefore.amountCents);
    expect(partialAfter.status, partialBefore.status);
    expect(partialAfter.paidAt, partialBefore.paidAt);
    expect(integralAfter.amountCents, integralBefore.amountCents);
    expect(integralAfter.status, integralBefore.status);
    expect(integralAfter.paidAt, integralBefore.paidAt);
    // ignore: avoid_print
    print('LANÇAMENTOS PRESERVADOS: valores, status e datas inalterados');
  });
}
