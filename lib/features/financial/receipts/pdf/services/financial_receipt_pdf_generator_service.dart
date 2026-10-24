import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../utils/financial_receipt_date_formatter.dart';
import '../../../utils/money_in_words.dart';
import '../../../models/financial_receipt_payment_method.dart';
import '../../../../quotes/utils/quote_money_display.dart';
import '../models/financial_receipt_pdf_data.dart';
import '../theme/financial_receipt_pdf_fonts.dart';
import '../utils/financial_receipt_pdf_wording.dart';

/// Gera o PDF real do recibo de pagamento.
///
/// O documento é desenhado a partir do snapshot gravado no recibo — nenhuma
/// informação é buscada "ao vivo" no cadastro. Isso garante que reimprimir um
/// recibo de dois anos atrás devolva exatamente o documento que foi entregue.
abstract class FinancialReceiptPdfGenerator {
  Future<Uint8List> generate({
    required FinancialReceiptPdfData data,
    required FinancialReceiptPdfFonts fonts,
  });
}

class FinancialReceiptPdfGeneratorService
    implements FinancialReceiptPdfGenerator {
  const FinancialReceiptPdfGeneratorService();

  static final _pageFormat = PdfPageFormat.a4;
  static const _margin = 34.0;

  @override
  Future<Uint8List> generate({
    required FinancialReceiptPdfData data,
    required FinancialReceiptPdfFonts fonts,
  }) async {
    final document = pw.Document(
      title: 'Recibo ${data.receipt.number}',
      author: data.receipt.providerName,
      subject: 'Recibo de pagamento ${data.receipt.number}',
      creator: 'OPPER PRO',
    );

    final theme = _theme(fonts);

    document.addPage(
      pw.MultiPage(
        pageFormat: _pageFormat,
        margin: const pw.EdgeInsets.fromLTRB(
          _margin,
          _margin,
          _margin,
          _margin + 12,
        ),
        theme: theme,
        build: (context) => [
          _header(data, fonts),
          pw.SizedBox(height: 12),
          if (data.isCancelled) ...[
            _cancelledBanner(data, fonts),
            pw.SizedBox(height: 14),
          ],
          _statusStrip(data, fonts),
          pw.SizedBox(height: 10),
          _partyBlock(
            label: 'RECEBEDOR',
            name: data.receipt.providerName,
            legalName: data.receipt.providerLegalName,
            document: data.receipt.providerDocument,
            address: data.receipt.providerAddress,
            contact: _joinContact(
              data.receipt.providerPhone,
              data.receipt.providerEmail,
            ),
            fonts: fonts,
          ),
          pw.SizedBox(height: 10),
          _partyBlock(
            label: 'PAGADOR',
            name: data.receipt.payerName,
            document: data.receipt.payerDocument,
            fonts: fonts,
          ),
          pw.SizedBox(height: 12),
          _amountBlock(data, fonts),
          pw.SizedBox(height: 12),
          _detailsBlock(data, fonts),
          if (data.isPartial) ...[
            pw.SizedBox(height: 16),
            _partialBlock(data, fonts),
          ],
          pw.SizedBox(height: 14),
          _declaration(data, fonts),
          pw.SizedBox(height: 10),
          _closing(data, fonts),
          pw.SizedBox(height: 10),
          _signature(data, fonts),
        ],
        footer: (context) => _footer(context, data, fonts),
      ),
    );

    return document.save();
  }

  pw.ThemeData _theme(FinancialReceiptPdfFonts fonts) {
    return pw.ThemeData.withFont(
      base: fonts.body.regular,
      bold: fonts.body.semiBold,
    );
  }

  // --- Cabeçalho -----------------------------------------------------------

  pw.Widget _header(
    FinancialReceiptPdfData data,
    FinancialReceiptPdfFonts fonts,
  ) {
    final receipt = data.receipt;
    return pw.Container(
      width: double.infinity,
      decoration: pw.BoxDecoration(
        color: FinancialReceiptPdfPalette.dark,
        borderRadius: pw.BorderRadius.circular(3),
      ),
      child: pw.Column(
        children: [
          pw.Padding(
            padding: const pw.EdgeInsets.fromLTRB(20, 13, 20, 13),
            child: pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      if (data.logoBytes != null) ...[
                        pw.SizedBox(
                          height: 34,
                          child: pw.Image(
                            pw.MemoryImage(data.logoBytes!),
                            fit: pw.BoxFit.contain,
                            alignment: pw.Alignment.centerLeft,
                          ),
                        ),
                        pw.SizedBox(height: 6),
                      ],
                      pw.Text(
                        receipt.providerName,
                        style: pw.TextStyle(
                          font: fonts.body.semiBold,
                          fontSize: 12.5,
                          color: FinancialReceiptPdfPalette.textOnDark,
                          letterSpacing: 0.4,
                        ),
                      ),
                      if (_present(receipt.providerDocument)) ...[
                        pw.SizedBox(height: 3),
                        pw.Text(
                          '${_documentLabel(receipt.providerDocument)} '
                          '${receipt.providerDocument}',
                          style: pw.TextStyle(
                            font: fonts.body.regular,
                            fontSize: 7.8,
                            color: FinancialReceiptPdfPalette.goldSoft,
                          ),
                        ),
                      ],
                      if (_present(receipt.providerAddress)) ...[
                        pw.SizedBox(height: 3),
                        pw.SizedBox(
                          width: 250,
                          child: pw.Text(
                            receipt.providerAddress!,
                            style: pw.TextStyle(
                              font: fonts.body.regular,
                              fontSize: 7.4,
                              color: FinancialReceiptPdfPalette.textOnDark,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                pw.SizedBox(width: 16),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text(
                      'RECIBO',
                      style: pw.TextStyle(
                        font: fonts.display,
                        fontSize: 27,
                        color: FinancialReceiptPdfPalette.gold,
                        letterSpacing: 1.2,
                      ),
                    ),
                    pw.SizedBox(height: 2),
                    pw.Text(
                      receipt.number,
                      style: pw.TextStyle(
                        font: fonts.body.semiBold,
                        fontSize: 10,
                        color: FinancialReceiptPdfPalette.textOnDark,
                        letterSpacing: 0.8,
                      ),
                    ),
                    pw.SizedBox(height: 8),
                    _badge(
                      data.copyLabel.toUpperCase(),
                      color: FinancialReceiptPdfPalette.gold,
                      textColor: FinancialReceiptPdfPalette.dark,
                      fonts: fonts,
                    ),
                  ],
                ),
              ],
            ),
          ),
          pw.Container(height: 2.2, color: FinancialReceiptPdfPalette.gold),
        ],
      ),
    );
  }

  pw.Widget _cancelledBanner(
    FinancialReceiptPdfData data,
    FinancialReceiptPdfFonts fonts,
  ) {
    final reason = data.receipt.cancelReason?.trim();
    final cancelledAt = data.receipt.cancelledAt;
    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: pw.BoxDecoration(
        color: PdfColor.fromInt(0xFFFBEAEA),
        border: pw.Border.all(color: FinancialReceiptPdfPalette.danger),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            'DOCUMENTO CANCELADO',
            style: pw.TextStyle(
              font: fonts.body.semiBold,
              fontSize: 10.5,
              color: FinancialReceiptPdfPalette.danger,
              letterSpacing: 1.1,
            ),
          ),
          if (cancelledAt != null || (reason != null && reason.isNotEmpty)) ...[
            pw.SizedBox(height: 3),
            pw.Text(
              [
                if (cancelledAt != null)
                  'Cancelado em '
                      '${FinancialReceiptDateFormatter.dateTime(cancelledAt)}',
                if (reason != null && reason.isNotEmpty) 'Motivo: $reason',
              ].join(' · '),
              style: pw.TextStyle(
                fontSize: 8,
                color: FinancialReceiptPdfPalette.danger,
              ),
            ),
          ],
        ],
      ),
    );
  }

  pw.Widget _statusStrip(
    FinancialReceiptPdfData data,
    FinancialReceiptPdfFonts fonts,
  ) {
    final label = FinancialReceiptPdfWording.statusLabel(
      isCancelled: data.isCancelled,
      isPartial: data.isPartial,
    );
    final color = data.isCancelled
        ? FinancialReceiptPdfPalette.danger
        : FinancialReceiptPdfPalette.gold;

    return pw.Row(
      children: [
        pw.Text(
          'RECIBO DE PAGAMENTO',
          style: pw.TextStyle(
            font: fonts.body.semiBold,
            fontSize: 8.2,
            letterSpacing: 2,
            color: FinancialReceiptPdfPalette.textSecondary,
          ),
        ),
        pw.SizedBox(width: 10),
        pw.Expanded(
          child: pw.Container(
            height: 0.8,
            color: FinancialReceiptPdfPalette.border,
          ),
        ),
        pw.SizedBox(width: 10),
        _badge(label, color: color, textColor: PdfColors.white, fonts: fonts),
      ],
    );
  }

  // --- Blocos --------------------------------------------------------------

  pw.Widget _partyBlock({
    required String label,
    required String name,
    required FinancialReceiptPdfFonts fonts,
    String? legalName,
    String? document,
    String? address,
    String? contact,
  }) {
    final lines = <String>[
      if (_present(legalName)) legalName!,
      if (_present(document)) 'Documento: $document',
      if (_present(address)) address!,
      if (_present(contact)) contact!,
    ];

    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.fromLTRB(14, 9, 14, 10),
      decoration: pw.BoxDecoration(
        color: FinancialReceiptPdfPalette.paper,
        border: pw.Border.all(color: FinancialReceiptPdfPalette.border),
        borderRadius: pw.BorderRadius.circular(3),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            label,
            style: pw.TextStyle(
              font: fonts.body.semiBold,
              fontSize: 7.4,
              letterSpacing: 1.6,
              color: FinancialReceiptPdfPalette.gold,
            ),
          ),
          pw.SizedBox(height: 4),
          pw.Text(
            name,
            style: pw.TextStyle(
              font: fonts.body.semiBold,
              fontSize: 11,
              color: FinancialReceiptPdfPalette.textPrimary,
            ),
          ),
          for (final line in lines) ...[
            pw.SizedBox(height: 3),
            pw.Text(
              line,
              style: pw.TextStyle(
                fontSize: 8.2,
                color: FinancialReceiptPdfPalette.textSecondary,
              ),
            ),
          ],
        ],
      ),
    );
  }

  pw.Widget _amountBlock(
    FinancialReceiptPdfData data,
    FinancialReceiptPdfFonts fonts,
  ) {
    final receipt = data.receipt;
    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.fromLTRB(18, 11, 18, 13),
      decoration: pw.BoxDecoration(
        color: FinancialReceiptPdfPalette.dark,
        borderRadius: pw.BorderRadius.circular(4),
        border: pw.Border.all(
          color: FinancialReceiptPdfPalette.gold,
          width: 1.2,
        ),
      ),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Expanded(
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'VALOR RECEBIDO',
                  style: pw.TextStyle(
                    font: fonts.body.semiBold,
                    fontSize: 7.2,
                    letterSpacing: 1.8,
                    color: FinancialReceiptPdfPalette.gold,
                  ),
                ),
                pw.SizedBox(height: 6),
                pw.Text(
                  QuoteMoneyDisplay.format(receipt.receivedAmountCents),
                  style: pw.TextStyle(
                    font: fonts.display,
                    fontSize: 22,
                    color: FinancialReceiptPdfPalette.textOnDark,
                  ),
                ),
                pw.SizedBox(height: 5),
                pw.Text(
                  MoneyInWords.fromCents(receipt.receivedAmountCents),
                  style: pw.TextStyle(
                    fontSize: 8.4,
                    color: FinancialReceiptPdfPalette.goldSoft,
                  ),
                ),
              ],
            ),
          ),
          pw.SizedBox(width: 14),
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              pw.Text(
                'RECEBIDO EM',
                style: pw.TextStyle(
                  font: fonts.body.semiBold,
                  fontSize: 7.2,
                  letterSpacing: 1.6,
                  color: FinancialReceiptPdfPalette.gold,
                ),
              ),
              pw.SizedBox(height: 5),
              pw.Text(
                FinancialReceiptDateFormatter.shortDate(receipt.issuedDate),
                style: pw.TextStyle(
                  font: fonts.body.semiBold,
                  fontSize: 10.5,
                  color: FinancialReceiptPdfPalette.textOnDark,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  pw.Widget _detailsBlock(
    FinancialReceiptPdfData data,
    FinancialReceiptPdfFonts fonts,
  ) {
    final receipt = data.receipt;
    final rows = <(String, String)>[
      ('Serviço', receipt.serviceDescription),
      if (_present(receipt.quoteNumber))
        ('Referência', 'Orçamento ${receipt.quoteNumber}'),
      if (_present(receipt.eventName) || receipt.eventDate != null)
        (
          'Evento',
          [
            if (_present(receipt.eventName)) receipt.eventName!,
            if (receipt.eventDate != null)
              FinancialReceiptDateFormatter.shortDate(receipt.eventDate!),
          ].join(' · '),
        ),
      if (receipt.paymentMethod != null)
        ('Forma de pagamento', receipt.paymentMethod!.label),
      (
        'Emissão',
        '${FinancialReceiptDateFormatter.dateTime(data.issuedAt)}'
            ' · ${data.copyLabel}',
      ),
    ];

    return pw.Container(
      width: double.infinity,
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: FinancialReceiptPdfPalette.border),
        borderRadius: pw.BorderRadius.circular(3),
      ),
      child: pw.Column(
        children: [
          for (var index = 0; index < rows.length; index++)
            pw.Container(
              padding: const pw.EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 4,
              ),
              decoration: pw.BoxDecoration(
                color: index.isEven
                    ? FinancialReceiptPdfPalette.paper
                    : PdfColors.white,
                border: index == 0
                    ? null
                    : pw.Border(
                        top: pw.BorderSide(
                          color: FinancialReceiptPdfPalette.border,
                          width: 0.6,
                        ),
                      ),
              ),
              child: pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.SizedBox(
                    width: 120,
                    child: pw.Text(
                      rows[index].$1.toUpperCase(),
                      style: pw.TextStyle(
                        font: fonts.body.semiBold,
                        fontSize: 7,
                        letterSpacing: 1.1,
                        color: FinancialReceiptPdfPalette.textSecondary,
                      ),
                    ),
                  ),
                  pw.Expanded(
                    child: pw.Text(
                      rows[index].$2,
                      style: pw.TextStyle(
                        fontSize: 8.6,
                        color: FinancialReceiptPdfPalette.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  pw.Widget _partialBlock(
    FinancialReceiptPdfData data,
    FinancialReceiptPdfFonts fonts,
  ) {
    final receipt = data.receipt;
    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.fromLTRB(14, 9, 14, 10),
      decoration: pw.BoxDecoration(
        color: FinancialReceiptPdfPalette.paper,
        border: pw.Border.all(
          color: FinancialReceiptPdfPalette.gold,
          width: 0.9,
        ),
        borderRadius: pw.BorderRadius.circular(3),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            'DISCRIMINAÇÃO DO PAGAMENTO PARCIAL',
            style: pw.TextStyle(
              font: fonts.body.semiBold,
              fontSize: 7.2,
              letterSpacing: 1.5,
              color: FinancialReceiptPdfPalette.gold,
            ),
          ),
          pw.SizedBox(height: 8),
          pw.Row(
            children: [
              _amountCell(
                'VALOR RECEBIDO',
                receipt.receivedAmountCents,
                fonts,
                FinancialReceiptPdfPalette.textPrimary,
              ),
              _amountCell(
                'VALOR TOTAL DO LANÇAMENTO',
                receipt.entryAmountCents,
                fonts,
                FinancialReceiptPdfPalette.textSecondary,
              ),
              _amountCell(
                'SALDO RESTANTE',
                receipt.remainingAmountCents,
                fonts,
                FinancialReceiptPdfPalette.gold,
              ),
            ],
          ),
          pw.SizedBox(height: 8),
          pw.Text(
            FinancialReceiptPdfWording.partialDisclaimer,
            style: pw.TextStyle(
              fontSize: 7.8,
              color: FinancialReceiptPdfPalette.danger,
            ),
          ),
        ],
      ),
    );
  }

  pw.Widget _amountCell(
    String label,
    int cents,
    FinancialReceiptPdfFonts fonts,
    PdfColor color,
  ) {
    return pw.Expanded(
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            label,
            style: pw.TextStyle(
              fontSize: 6.6,
              letterSpacing: 0.8,
              color: FinancialReceiptPdfPalette.textSecondary,
            ),
          ),
          pw.SizedBox(height: 2),
          pw.Text(
            QuoteMoneyDisplay.format(cents),
            style: pw.TextStyle(
              font: fonts.body.semiBold,
              fontSize: 10,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  pw.Widget _declaration(
    FinancialReceiptPdfData data,
    FinancialReceiptPdfFonts fonts,
  ) {
    final receipt = data.receipt;
    final statement = FinancialReceiptPdfWording.declaration(
      receivedAmountCents: receipt.receivedAmountCents,
      remainingAmountCents: receipt.remainingAmountCents,
    );

    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.fromLTRB(14, 9, 14, 9),
      decoration: pw.BoxDecoration(
        color: PdfColors.white,
        border: pw.Border(
          left: pw.BorderSide(
            color: FinancialReceiptPdfPalette.gold,
            width: 2.4,
          ),
          top: pw.BorderSide(
            color: FinancialReceiptPdfPalette.border,
            width: 0.6,
          ),
          right: pw.BorderSide(
            color: FinancialReceiptPdfPalette.border,
            width: 0.6,
          ),
          bottom: pw.BorderSide(
            color: FinancialReceiptPdfPalette.border,
            width: 0.6,
          ),
        ),
      ),
      child: pw.Text(
        statement,
        style: pw.TextStyle(
          fontSize: 8.8,
          lineSpacing: 2.6,
          color: FinancialReceiptPdfPalette.textPrimary,
        ),
      ),
    );
  }

  pw.Widget _closing(
    FinancialReceiptPdfData data,
    FinancialReceiptPdfFonts fonts,
  ) {
    final place = data.receipt.issuedPlace?.trim();
    final date = FinancialReceiptDateFormatter.longDate(data.issuedAt);
    final text = _present(place) ? '$place, $date.' : '$date.';
    return pw.Align(
      alignment: pw.Alignment.centerRight,
      child: pw.Text(
        text,
        style: pw.TextStyle(
          fontSize: 9,
          color: FinancialReceiptPdfPalette.textSecondary,
        ),
      ),
    );
  }

  pw.Widget _signature(
    FinancialReceiptPdfData data,
    FinancialReceiptPdfFonts fonts,
  ) {
    return pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.center,
      children: [
        pw.SizedBox(
          width: 250,
          child: pw.Column(
            children: [
              pw.Container(
                width: 250,
                height: 0.9,
                color: FinancialReceiptPdfPalette.textSecondary,
              ),
              pw.SizedBox(height: 5),
              pw.Text(
                data.receipt.providerName,
                style: pw.TextStyle(
                  font: fonts.body.semiBold,
                  fontSize: 8.6,
                  color: FinancialReceiptPdfPalette.textPrimary,
                ),
              ),
              pw.Text(
                'Recebedor',
                style: pw.TextStyle(
                  fontSize: 7.4,
                  color: FinancialReceiptPdfPalette.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  pw.Widget _footer(
    pw.Context context,
    FinancialReceiptPdfData data,
    FinancialReceiptPdfFonts fonts,
  ) {
    final receipt = data.receipt;
    return pw.Container(
      margin: const pw.EdgeInsets.only(top: 6),
      padding: const pw.EdgeInsets.only(top: 5),
      decoration: pw.BoxDecoration(
        border: pw.Border(
          top: pw.BorderSide(
            color: FinancialReceiptPdfPalette.border,
            width: 0.6,
          ),
        ),
      ),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Expanded(
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  FinancialReceiptPdfWording.nonFiscalNotice,
                  style: pw.TextStyle(
                    fontSize: 6.6,
                    color: FinancialReceiptPdfPalette.textSecondary,
                  ),
                ),
                pw.SizedBox(height: 2),
                pw.Text(
                  '${receipt.number} · ${data.copyLabel} · emitido em '
                  '${FinancialReceiptDateFormatter.dateTime(data.issuedAt)}',
                  style: pw.TextStyle(
                    fontSize: 6.6,
                    color: FinancialReceiptPdfPalette.gold,
                  ),
                ),
              ],
            ),
          ),
          pw.SizedBox(width: 12),
          pw.Text(
            'OPPER PRO',
            style: pw.TextStyle(
              font: fonts.body.semiBold,
              fontSize: 6.8,
              letterSpacing: 1.4,
              color: FinancialReceiptPdfPalette.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  // --- Utilitários ---------------------------------------------------------

  pw.Widget _badge(
    String label, {
    required PdfColor color,
    required PdfColor textColor,
    required FinancialReceiptPdfFonts fonts,
  }) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: pw.BoxDecoration(
        color: color,
        borderRadius: pw.BorderRadius.circular(2),
      ),
      child: pw.Text(
        label,
        style: pw.TextStyle(
          font: fonts.body.semiBold,
          fontSize: 6.6,
          letterSpacing: 1.1,
          color: textColor,
        ),
      ),
    );
  }

  static String? _joinContact(String? phone, String? email) {
    final parts = <String>[
      if (_present(phone)) phone!,
      if (_present(email)) email!,
    ];
    return parts.isEmpty ? null : parts.join(' · ');
  }

  /// Rótulo honesto do documento do prestador: nunca chamar de CNPJ um CPF.
  static String _documentLabel(String? document) {
    final digits = (document ?? '').replaceAll(RegExp(r'\D'), '');
    if (digits.length == 14) {
      return 'CNPJ';
    }
    if (digits.length == 11) {
      return 'CPF';
    }
    return 'Documento';
  }

  static bool _present(String? value) =>
      value != null && value.trim().isNotEmpty;
}
