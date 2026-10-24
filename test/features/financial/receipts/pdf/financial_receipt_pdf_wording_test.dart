import 'package:eventpro/features/financial/receipts/pdf/utils/financial_receipt_pdf_wording.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('FinancialReceiptPdfWording', () {
    test('rótulo de situação distingue parcial, integral e cancelado', () {
      expect(
        FinancialReceiptPdfWording.statusLabel(
          isCancelled: false,
          isPartial: false,
        ),
        'QUITAÇÃO INTEGRAL',
      );
      expect(
        FinancialReceiptPdfWording.statusLabel(
          isCancelled: false,
          isPartial: true,
        ),
        'PAGAMENTO PARCIAL',
      );
      expect(
        FinancialReceiptPdfWording.statusLabel(
          isCancelled: true,
          isPartial: true,
        ),
        'CANCELADO',
        reason: 'cancelamento tem precedência sobre a situação do pagamento',
      );
    });

    test('declaração integral afirma quitação apenas do lançamento', () {
      final text = FinancialReceiptPdfWording.declaration(
        receivedAmountCents: 500000,
        remainingAmountCents: 0,
      );

      expect(text, contains('R\$ 5.000,00'));
      expect(text, contains('cinco mil reais'));
      expect(text, contains('quitação do lançamento identificado acima'));
      expect(text, isNot(contains('saldo')));
    });

    test('declaração parcial nunca afirma quitação integral', () {
      final text = FinancialReceiptPdfWording.declaration(
        receivedAmountCents: 200000,
        remainingAmountCents: 300000,
      );

      expect(text, contains('pagamento parcial'));
      expect(text, contains('R\$ 2.000,00'));
      expect(text, contains('dois mil reais'));
      expect(text, contains('saldo de R\$ 3.000,00'));
      expect(text, isNot(contains('quitação')));
    });

    test('aviso de documento não fiscal está sempre presente', () {
      expect(
        FinancialReceiptPdfWording.nonFiscalNotice,
        contains('Documento não fiscal'),
      );
      expect(
        FinancialReceiptPdfWording.nonFiscalNotice,
        contains('não substitui nota fiscal'),
      );
    });

    test('aviso de parcial é explícito sobre a não quitação', () {
      expect(
        FinancialReceiptPdfWording.partialDisclaimer,
        contains('NÃO representa quitação integral'),
      );
    });
  });
}
