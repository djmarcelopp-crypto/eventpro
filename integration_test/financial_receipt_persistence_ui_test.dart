// RECIBOS DO FINANCEIRO — HOMOLOGAÇÃO COM O APP REAL (FASE 2: PERSISTÊNCIA).
//
// Executado num PROCESSO NOVO sobre o MESMO container de homologação usado na
// FASE 1. Nada é semeado aqui: o app reabre o banco que a FASE 1 deixou gravado.
// É esta separação de processos que prova a persistência depois de fechar e
// reabrir o aplicativo.
//
// CENÁRIOS
// E) O histórico em /financial/receipts mostra os recibos da FASE 1 com os
//    mesmos números, valores, saldo e contagem de vias.
// F) O histórico de emissões (1ª via + 2ª via) continua no banco.
// G) A numeração continua de onde parou: um novo recibo recebe o PRÓXIMO
//    número da sequência (nunca reaproveita REC-2026-0001/0002).
// H) Reemitir a 2ª via de um recibo já reaberto continua sendo o mesmo número.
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

/// Recibo emitido na FASE 1 (parcial, com 2ª via).
const _expectedFirstNumber = 'REC-2026-0001';

/// Recibo integral emitido na FASE 1.
const _expectedSecondNumber = 'REC-2026-0002';

/// Receita real ainda sem recibo (R$ 5.000,00, paga) — usada para provar que
/// a sequência continua no próximo número depois do reinício.
const _thirdEntryId = '01a0d495-190e-7e39-8c5b-c0888166d4ec';
const _thirdEntryAmount = 500000;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('recibos emitidos continuam no histórico após fechar e reabrir '
      'o app, e a numeração segue de onde parou', (tester) async {
    final support = await assertHomologContainer();
    final evidenceDir = Directory('${support.path}/recibos_evidencia');
    await evidenceDir.create(recursive: true);

    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    // Processo novo: nada é hidratado à mão, tudo vem do banco em disco.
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
      because: 'a tela inicial do app reaberto',
    );
    final container = containerOf(tester);

    await pumpUntil(
      tester,
      () => container.read(financialReceiptsProvider).hasValue,
      because: 'os recibos lidos do banco em disco',
    );
    final persisted = container.read(financialReceiptsProvider).value!;
    expect(persisted, hasLength(2));

    final partial = persisted.firstWhere(
      (receipt) => receipt.number == _expectedFirstNumber,
    );
    final integral = persisted.firstWhere(
      (receipt) => receipt.number == _expectedSecondNumber,
    );

    // E) mesmo documento, mesmos valores e mesmas vias.
    expect(partial.receivedAmountCents, 400000);
    expect(partial.entryAmountCents, 1000000);
    expect(partial.remainingAmountCents, 600000);
    expect(partial.copyCount, 2);
    expect(partial.isPartial, isTrue);
    expect(integral.receivedAmountCents, 300000);
    expect(integral.remainingAmountCents, 0);
    expect(integral.isSettled, isTrue);
    // ignore: avoid_print
    print(
      'PERSISTIDO: ${partial.number} (${partial.copyCount} vias, saldo '
      '${partial.remainingAmountCents}) · ${integral.number} (saldo 0)',
    );

    // F) histórico de vias preservado.
    final partialIssues = await container
        .read(financialReceiptsProvider.notifier)
        .issues(partial.id);
    expect(partialIssues.map((issue) => issue.copyNumber), <int>[1, 2]);
    // ignore: avoid_print
    print('HISTÓRICO DE VIAS: ${partial.number} → '
        '${partialIssues.map((issue) => issue.label).join(', ')}');

    // A tela de histórico precisa refletir o banco em disco.
    AppRouter.router.go('/financial/receipts');
    await pumpUntil(
      tester,
      () =>
          find.byKey(const Key('financial_receipts_screen')).evaluate().isNotEmpty,
      because: 'o histórico após reabrir o app',
    );
    await pumpUntil(
      tester,
      () =>
          allText().contains(_expectedFirstNumber) &&
          allText().contains(_expectedSecondNumber),
      because: 'os recibos persistidos na tela de histórico',
    );
    expect(allText().contains('2ª via'), isTrue);
    expect(allText().contains(r'R$ 4.000,00'), isTrue);
    expect(allText().contains(r'R$ 3.000,00'), isTrue);
    await screenshot(tester, evidenceDir, '07_historico_apos_reabrir.png');
    // ignore: avoid_print
    print('HISTÓRICO APÓS REABRIR: $_expectedFirstNumber (2ª via) e '
        '$_expectedSecondNumber conferidos na tela');

    // G) numeração continua: próximo recibo é REC-2026-0003.
    AppRouter.router.go('/financial/$_thirdEntryId');
    await waitReceiptButton(tester);
    await tester.tap(find.byKey(const Key('financial_entry_receipt_button')));
    await pumpUntil(
      tester,
      () =>
          find
              .byKey(const Key('financial_receipt_issue_dialog'))
              .evaluate()
              .isNotEmpty,
      because: 'o formulário do recibo após reinício',
    );
    await maybeEnterPayer(tester);
    await selectPix(tester);
    await waitNoSnackBar(tester);
    await tester.tap(find.byKey(const Key('financial_receipt_confirm_button')));
    await pumpUntil(
      tester,
      () => container.read(financialReceiptsProvider).value?.length == 3,
      because: 'o terceiro recibo emitido',
    );
    await pumpUntil(
      tester,
      () => find
          .byKey(const Key('financial_receipt_pdf_preview'))
          .evaluate()
          .isNotEmpty,
      because: 'o PDF do terceiro recibo',
    );
    await settle(tester, 3);

    final third = container
        .read(financialReceiptsProvider)
        .value!
        .firstWhere((receipt) => receipt.entryId == _thirdEntryId);
    expect(third.number, 'REC-2026-0003');
    expect(third.sequence, 3);
    expect(third.entryAmountCents, _thirdEntryAmount);
    expect(third.remainingAmountCents, 0);
    final numbers = container
        .read(financialReceiptsProvider)
        .value!
        .map((receipt) => receipt.number)
        .toList();
    expect(numbers.toSet(), hasLength(numbers.length), reason: 'sem repetição');
    // ignore: avoid_print
    print('NUMERAÇÃO PÓS-REINÍCIO: ${third.number} (sequência '
        '${third.sequence}) · números únicos: $numbers');
    await generatePdf(
      container,
      third,
      evidenceDir,
      'recibo_apos_reabrir_3.pdf',
    );

    // H) a 2ª via de um recibo reaberto mantém o número original.
    final copy = await container
        .read(financialReceiptsProvider.notifier)
        .issueCopy(third.id);
    expect(copy.isSuccess, isTrue);
    expect(copy.receipt!.number, third.number);
    expect(copy.receipt!.copyCount, 2);
    // ignore: avoid_print
    print('2ª VIA APÓS REABRIR: ${copy.receipt!.number} · vias '
        '${copy.receipt!.copyCount}');

    // Nenhum lançamento foi alterado pelas emissões.
    await container.read(financialEntriesProvider.notifier).reload();
    final entries = container.read(financialEntriesProvider).value!;
    for (final id in <String>[_thirdEntryId]) {
      final entry = entries.firstWhere((item) => item.id == id);
      expect(entry.amountCents, _thirdEntryAmount);
      expect(entry.isPaid, isTrue);
    }
    // ignore: avoid_print
    print('LANÇAMENTO PRESERVADO APÓS REABRIR: valor, status e pagamento ok');
  });
}
