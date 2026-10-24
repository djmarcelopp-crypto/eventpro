import 'package:eventpro/features/financial/models/financial_receipt.dart';
import 'package:eventpro/features/financial/models/financial_receipt_payment_method.dart';
import 'package:eventpro/features/financial/providers/financial_entries_provider.dart';
import 'package:eventpro/features/financial/receipts/financial_receipt_issue_dialog.dart';
import 'package:eventpro/features/quotes/utils/quote_money_display.dart';
import 'package:eventpro/features/settings/models/company_address.dart';
import 'package:eventpro/features/settings/models/company_profile.dart';
import 'package:eventpro/features/settings/providers/company_profile_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fakes/fake_financial_entry_repository.dart';
import '../fakes/fake_financial_receipt_repository.dart';
import '../fakes/financial_repository_test_overrides.dart';
import '../utils/support/financial_receipt_test_data.dart';

CompanyProfile _companyProfile() {
  return CompanyProfile(
    tradeName: 'DJ Marcelo PP Festas e Eventos',
    legalName: 'Marcelo PP Produções LTDA',
    cnpjDigits: '12345678000190',
    phoneDigits: '67999990000',
    email: 'contato@djmarcelopp.com',
    address: const CompanyAddress(
      street: 'Rua das Flores',
      number: '100',
      city: 'Campo Grande',
      state: 'MS',
    ),
    createdAt: DateTime(2026, 1, 1),
    updatedAt: DateTime(2026, 1, 1),
  );
}

void main() {
  late FakeFinancialEntryRepository entryRepository;
  late FakeFinancialReceiptRepository receiptRepository;
  late ProviderContainer container;
  late FinancialReceipt? issued;

  setUp(() {
    entryRepository = FakeFinancialEntryRepository();
    receiptRepository = FakeFinancialReceiptRepository();
    issued = null;
  });

  Future<void> pumpDialog(
    WidgetTester tester, {
    required String entryId,
  }) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    container = ProviderContainer(
      overrides: financialRepositoryOverrides(
        entryRepository: entryRepository,
        receiptRepository: receiptRepository,
        clock: () => DateTime(2026, 10, 23, 22, 31),
      ),
    );
    addTearDown(container.dispose);
    await container.read(financialEntriesProvider.future);
    container.read(companyProfileProvider.notifier).hydrate(_companyProfile());

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                key: const Key('open_dialog'),
                onPressed: () async {
                  issued = await showFinancialReceiptIssueDialog(
                    context,
                    entryId: entryId,
                  );
                },
                child: const Text('abrir'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('open_dialog')));
    await tester.pumpAndSettle();
  }

  testWidgets('pré-preenche o saldo e os dados reais do cadastro', (
    tester,
  ) async {
    final entry = paidIncomeEntry(amountCents: 500000);
    await entryRepository.insert(entry);

    await pumpDialog(tester, entryId: entry.id);

    expect(find.byKey(const Key('financial_receipt_issue_dialog')), findsOne);
    expect(find.byKey(const Key('financial_receipt_amount')), findsOne);

    final amountField = tester.widget<TextField>(
      find.descendant(
        of: find.byKey(const Key('financial_receipt_amount')),
        matching: find.byType(TextField),
      ),
    );
    expect(amountField.controller!.text, QuoteMoneyDisplay.formatForInput(500000));

    final payerField = tester.widget<TextField>(
      find.descendant(
        of: find.byKey(const Key('financial_receipt_payer')),
        matching: find.byType(TextField),
      ),
    );
    expect(
      payerField.controller!.text,
      isEmpty,
      reason: 'sem orçamento vinculado não há pagador — nada é inventado',
    );
    expect(
      find.byKey(const Key('financial_receipt_missing_fields_notice')),
      findsOne,
    );
  });

  testWidgets('bloqueia a emissão de lançamento pendente', (tester) async {
    final entry = pendingIncomeEntry();
    await entryRepository.insert(entry);

    await pumpDialog(tester, entryId: entry.id);

    expect(
      find.byKey(const Key('financial_receipt_blocked_notice')),
      findsOne,
    );
    expect(find.byKey(const Key('financial_receipt_confirm_button')), findsNothing);
  });

  testWidgets('emite recibo integral com forma de pagamento', (tester) async {
    final entry = paidIncomeEntry(amountCents: 500000);
    await entryRepository.insert(entry);

    await pumpDialog(tester, entryId: entry.id);

    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('financial_receipt_payer')),
        matching: find.byType(TextField),
      ),
      'Cliente Teste',
    );
    await tester.tap(find.byKey(const Key('financial_receipt_payment_method')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pix').last);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('financial_receipt_confirm_button')));
    await tester.pumpAndSettle();

    expect(issued, isNotNull);
    expect(issued!.receivedAmountCents, 500000);
    expect(issued!.remainingAmountCents, 0);
    expect(issued!.isSettled, isTrue);
    expect(issued!.paymentMethod, FinancialReceiptPaymentMethod.pix);
    expect(issued!.payerName, 'Cliente Teste');
    expect(issued!.providerName, 'DJ Marcelo PP Festas e Eventos');
    expect(issued!.number, 'REC-2026-0001');

    final stored = await receiptRepository.listAll();
    expect(stored, hasLength(1));
    expect(stored.single.id, issued!.id);
  });

  testWidgets('emite recibo parcial sem quitar o lançamento', (tester) async {
    final entry = paidIncomeEntry(amountCents: 500000);
    await entryRepository.insert(entry);

    await pumpDialog(tester, entryId: entry.id);

    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('financial_receipt_amount')),
        matching: find.byType(TextField),
      ),
      '2000',
    );
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('financial_receipt_payer')),
        matching: find.byType(TextField),
      ),
      'Cliente Parcial',
    );

    await tester.tap(find.byKey(const Key('financial_receipt_confirm_button')));
    await tester.pumpAndSettle();

    expect(issued, isNotNull);
    expect(issued!.receivedAmountCents, 200000);
    expect(issued!.entryAmountCents, 500000);
    expect(issued!.remainingAmountCents, 300000);
    expect(issued!.isPartial, isTrue);

    // O lançamento original permanece intacto.
    final stored = await entryRepository.findById(entry.id);
    expect(stored, equals(entry));
  });

  testWidgets('não emite sem pagador e mantém o formulário aberto', (
    tester,
  ) async {
    final entry = paidIncomeEntry(amountCents: 500000);
    await entryRepository.insert(entry);

    await pumpDialog(tester, entryId: entry.id);

    await tester.tap(find.byKey(const Key('financial_receipt_confirm_button')));
    await tester.pumpAndSettle();

    expect(issued, isNull);
    expect(find.text('Informe o nome do pagador.'), findsOne);
    expect(await receiptRepository.listAll(), isEmpty);
  });

  testWidgets('recusa valor acima do saldo restante', (tester) async {
    final entry = paidIncomeEntry(amountCents: 500000);
    await entryRepository.insert(entry);

    await pumpDialog(tester, entryId: entry.id);

    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('financial_receipt_amount')),
        matching: find.byType(TextField),
      ),
      '7000',
    );
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('financial_receipt_payer')),
        matching: find.byType(TextField),
      ),
      'Cliente Teste',
    );
    await tester.tap(find.byKey(const Key('financial_receipt_confirm_button')));
    await tester.pumpAndSettle();

    expect(issued, isNull);
    expect(
      find.text('O valor não pode ser maior que o saldo restante.'),
      findsOne,
    );
  });
}
