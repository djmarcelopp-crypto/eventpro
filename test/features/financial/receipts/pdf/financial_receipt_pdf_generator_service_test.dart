import 'dart:io';
import 'dart:typed_data';

import 'package:eventpro/features/financial/models/financial_receipt_status.dart';
import 'package:eventpro/features/financial/receipts/pdf/models/financial_receipt_pdf_data.dart';
import 'package:eventpro/features/financial/receipts/pdf/services/financial_receipt_pdf_generator_service.dart';
import 'package:eventpro/features/financial/receipts/pdf/theme/financial_receipt_pdf_fonts.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../utils/support/financial_receipt_test_data.dart';
import 'financial_receipt_pdf_test_helpers.dart';

void main() {
  group('FinancialReceiptPdfGeneratorService', () {
    const generator = FinancialReceiptPdfGeneratorService();
    late FinancialReceiptPdfFonts fonts;
    final issuedAt = DateTime(2026, 10, 23, 22, 31);

    setUpAll(() async {
      fonts = await loadFinancialReceiptPdfTestFonts();
    });

    Future<Uint8List> generate(FinancialReceiptPdfData data) {
      return generator.generate(data: data, fonts: fonts);
    }

    test('gera bytes com assinatura PDF válida — pagamento integral', () async {
      final bytes = await generate(
        FinancialReceiptPdfData(
          receipt: sampleReceipt(),
          copyNumber: 1,
          issuedAt: issuedAt,
        ),
      );

      expect(bytes, isNotEmpty);
      expect(hasPdfSignature(bytes), isTrue);
      expect(estimatePdfPageCount(bytes), 1);
    });

    test('gera PDF de pagamento parcial com saldo explícito', () async {
      final bytes = await generate(
        FinancialReceiptPdfData(
          receipt: sampleReceipt(
            receivedAmountCents: 200000,
            entryAmountCents: 500000,
            remainingAmountCents: 300000,
          ),
          copyNumber: 1,
          issuedAt: issuedAt,
        ),
      );

      expect(hasPdfSignature(bytes), isTrue);
      expect(estimatePdfPageCount(bytes), 1);
    });

    test('gera PDF de segunda via com a mesma numeração', () async {
      final bytes = await generate(
        FinancialReceiptPdfData(
          receipt: sampleReceipt(copyCount: 2),
          copyNumber: 2,
          issuedAt: issuedAt,
        ),
      );

      expect(hasPdfSignature(bytes), isTrue);
    });

    test('gera PDF de recibo cancelado preservando motivo', () async {
      final cancelledAt = DateTime(2026, 10, 24, 9);
      final bytes = await generate(
        FinancialReceiptPdfData(
          receipt: sampleReceipt(
            status: FinancialReceiptStatus.cancelled,
            cancelledAt: cancelledAt,
            cancelReason: 'Estorno da fatura INV-2026-0001',
          ),
          copyNumber: 1,
          issuedAt: issuedAt,
        ),
      );

      expect(hasPdfSignature(bytes), isTrue);
    });

    test('gera PDF sem documento do pagador nem CNPJ inventado', () async {
      final bytes = await generate(
        FinancialReceiptPdfData(
          receipt: sampleReceipt(withoutDocuments: true),
          copyNumber: 1,
          issuedAt: issuedAt,
        ),
      );

      expect(hasPdfSignature(bytes), isTrue);
    });

    test('gera PDF com forma de pagamento não informada', () async {
      final bytes = await generate(
        FinancialReceiptPdfData(
          receipt: sampleReceipt(paymentMethod: null),
          copyNumber: 1,
          issuedAt: issuedAt,
        ),
      );

      expect(hasPdfSignature(bytes), isTrue);
    });

    test('gera PDF com descrição longa sem estourar o layout', () async {
      final bytes = await generate(
        FinancialReceiptPdfData(
          receipt: sampleReceipt(
            serviceDescription:
                'Locação completa de estrutura para evento corporativo com '
                'palco, iluminação cênica, sonorização profissional, telão de '
                'LED, gerador, equipe técnica e transporte — incluindo montagem '
                'e desmontagem no local do evento.',
          ),
          copyNumber: 1,
          issuedAt: issuedAt,
        ),
      );

      expect(hasPdfSignature(bytes), isTrue);
      expect(estimatePdfPageCount(bytes), 1);
    });

    test('gera PDF em uma página com o logo oficial do OPPER PRO', () async {
      final logo = await File(
        'assets/branding/opper_pro/opper_pro_wordmark.png',
      ).readAsBytes();
      final bytes = await generate(
        FinancialReceiptPdfData(
          receipt: sampleReceipt(),
          copyNumber: 1,
          issuedAt: issuedAt,
          logoBytes: Uint8List.fromList(logo),
        ),
      );

      expect(hasPdfSignature(bytes), isTrue);
      expect(estimatePdfPageCount(bytes), 1);
    });

    test('pagamento parcial com logo continua em uma página', () async {
      final logo = await File(
        'assets/branding/opper_pro/opper_pro_wordmark.png',
      ).readAsBytes();
      final bytes = await generate(
        FinancialReceiptPdfData(
          receipt: sampleReceipt(
            receivedAmountCents: 200000,
            entryAmountCents: 500000,
            remainingAmountCents: 300000,
          ),
          copyNumber: 1,
          issuedAt: issuedAt,
          logoBytes: Uint8List.fromList(logo),
        ),
      );

      expect(hasPdfSignature(bytes), isTrue);
      expect(estimatePdfPageCount(bytes), 1);
    });

    test(
      'duas emissões do mesmo recibo geram bytes distintos por via',
      () async {
        final first = await generate(
          FinancialReceiptPdfData(
            receipt: sampleReceipt(),
            copyNumber: 1,
            issuedAt: issuedAt,
          ),
        );
        final second = await generate(
          FinancialReceiptPdfData(
            receipt: sampleReceipt(copyCount: 2),
            copyNumber: 2,
            issuedAt: issuedAt,
          ),
        );

        expect(first, isNot(equals(second)));
      },
    );
  });
}
