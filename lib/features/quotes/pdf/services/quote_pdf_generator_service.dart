import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../models/quote_pdf_acceptance_section.dart';
import '../models/quote_pdf_background_type.dart';
import '../models/quote_pdf_document_data.dart';
import '../models/quote_pdf_event_section.dart';
import '../models/quote_pdf_financial_summary.dart';
import '../models/quote_pdf_line_row.dart';
import '../models/quote_pdf_payment_section.dart';
import '../models/quote_pdf_signature_block.dart';
import '../theme/quote_pdf_fonts.dart';
import '../theme/quote_pdf_theme.dart';
import '../utils/quote_pdf_formatter.dart';

abstract class QuotePdfGenerator {
  Future<Uint8List> generate({
    required QuotePdfDocumentData data,
    required QuotePdfFonts fonts,
    Uint8List? logoBytes,
    QuotePdfBackgroundType backgroundType = QuotePdfBackgroundType.white,
    Uint8List? paperBackgroundBytes,
  });
}

class QuotePdfGeneratorService implements QuotePdfGenerator {
  const QuotePdfGeneratorService();

  @override
  Future<Uint8List> generate({
    required QuotePdfDocumentData data,
    required QuotePdfFonts fonts,
    Uint8List? logoBytes,
    QuotePdfBackgroundType backgroundType = QuotePdfBackgroundType.white,
    Uint8List? paperBackgroundBytes,
  }) async {
    final theme = QuotePdfTheme.create(fonts, backgroundType: backgroundType);
    final doc = pw.Document(theme: theme.themeData);

    doc.addPage(
      pw.MultiPage(
        maxPages: 100,
        pageTheme: pw.PageTheme(
          pageFormat: QuotePdfTheme.pageFormat,
          margin: QuotePdfTheme.pageMargin,
          theme: theme.themeData,
          buildBackground: (context) =>
              _buildPaper(data, theme, backgroundType, paperBackgroundBytes),
        ),
        header: (context) => context.pageNumber <= 1
            ? pw.SizedBox.shrink()
            : _buildCompactPageHeader(data, theme),
        footer: (context) => _buildFooter(context, data, theme),
        build: (context) => [
          _buildFullCompanyHeader(data, theme, logoBytes),
          pw.SizedBox(height: QuotePdfTheme.sectionSpacing),
          _buildProposalIdentification(data, theme),
          pw.SizedBox(height: QuotePdfTheme.sectionSpacing),
          _buildClientEventSection(data, theme),
          pw.SizedBox(height: QuotePdfTheme.sectionSpacing),
          _sectionTitle('Itens da proposta', theme),
          _buildItemsTable(context, data.lines, theme),
          pw.SizedBox(height: QuotePdfTheme.sectionSpacing),
          _buildFinancialSection(data.financial, data, theme),
          if (data.payment != null) ...[
            pw.SizedBox(height: QuotePdfTheme.sectionSpacing),
            pw.Inseparable(
              child: _buildLightSection(
                title: 'Pagamento',
                lines: _paymentLines(data.payment!),
                theme: theme,
              ),
            ),
          ],
          if (data.proposalNotes != null) ...[
            pw.SizedBox(height: QuotePdfTheme.sectionSpacing),
            pw.Inseparable(
              child: _buildLightSection(
                title: QuotePdfFormatter.proposalNotesLabel,
                lines: [data.proposalNotes!],
                theme: theme,
              ),
            ),
          ],
          if (data.acceptanceSection != null &&
              !theme.finish.usesDarkBody &&
              !theme.finish.isClassic) ...[
            pw.SizedBox(height: QuotePdfTheme.sectionSpacing),
            pw.Inseparable(
              child: _buildAcceptanceSection(data.acceptanceSection!, theme),
            ),
          ],
          if (theme.finish.isClassic) ...[
            pw.SizedBox(height: QuotePdfTheme.sectionSpacing),
            _buildValidationNotice(data, theme),
            pw.SizedBox(height: QuotePdfTheme.sectionSpacing),
            _buildClassicFooterNotes(data, theme),
          ],
        ],
      ),
    );

    return doc.save();
  }

  /// Classic "Branco" validation notice replacing the signature block: it
  /// invites the client to confirm the quote through the WhatsApp link.
  pw.Widget _buildValidationNotice(
    QuotePdfDocumentData data,
    QuotePdfTheme theme,
  ) {
    final finish = theme.finish;
    final destination =
        QuotePdfFormatter.buildApprovalWhatsAppLink(data.company.whatsAppDigits);

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          'Para validar este orçamento, clique no link a seguir:',
          style: theme.body,
        ),
        if (destination != null) ...[
          pw.SizedBox(height: 4),
          pw.UrlLink(
            destination: destination,
            child: pw.Text(
              'Validar orçamento via WhatsApp',
              style: theme.bodySemiBold.copyWith(color: finish.gold),
            ),
          ),
        ],
        pw.SizedBox(height: 4),
        pw.Text(
          'Após a validação, você receberá uma confirmação por e-mail.',
          style: theme.body.copyWith(color: finish.textSecondary),
        ),
      ],
    );
  }

  /// Classic "Branco" closing notes inspired by the reference proposal:
  /// review period, payment methods and copyright line.
  pw.Widget _buildClassicFooterNotes(
    QuotePdfDocumentData data,
    QuotePdfTheme theme,
  ) {
    final finish = theme.finish;
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          'INFORMAÇÕES GERAIS',
          style: theme.sectionTitle.copyWith(color: finish.gold),
        ),
        pw.SizedBox(height: 4),
        pw.Text(
          '• Prazo de Revisões: 5 dias.',
          style: theme.body,
        ),
        pw.SizedBox(height: 2),
        pw.Text(
          '• Formas de Pagamento: ${_paymentSummary(data)}',
          style: theme.body,
        ),
        pw.SizedBox(height: 2),
        pw.Text(
          '• Direitos Autorais: Todos os direitos reservados ao EventPro.',
          style: theme.body,
        ),
      ],
    );
  }

  /// Builds the page paper/finish according to [QuotePdfBackgroundType].
  ///
  /// - [QuotePdfBackgroundType.white]: kept neutral (no full-page paint), so
  ///   the default output remains byte-identical to the original.
  /// - [QuotePdfBackgroundType.darkPremium]: frames the page with an elegant
  ///   dark sidebar and a thin gold top/bottom line, keeping the content body
  ///   on a legible light background.
  /// - [QuotePdfBackgroundType.letterhead]: renders a premium paper — a warm
  ///   champagne base with double gold filigree lines around the whole page.
  pw.Widget _buildPaper(
    QuotePdfDocumentData data,
    QuotePdfTheme theme,
    QuotePdfBackgroundType backgroundType,
    Uint8List? paperBackgroundBytes,
  ) {
    final finish = theme.finish;
    final watermark = data.statusOverlay.watermarkText;

    // User-provided letterhead image always wins for that finish.
    if (backgroundType == QuotePdfBackgroundType.letterhead) {
      final paper = paperBackgroundBytes;
      if (paper != null && _isSupportedImage(paper)) {
        return pw.FullPage(
          ignoreMargins: true,
          child: pw.Stack(
            children: [
              pw.Container(
                width: double.infinity,
                height: double.infinity,
                child: pw.Image(pw.MemoryImage(paper), fit: pw.BoxFit.cover),
              ),
              if (_watermarkLayer(watermark, theme) != null)
                _watermarkLayer(watermark, theme)!,
            ],
          ),
        );
      }
    }

    final List<pw.Widget> children = [];

    if (backgroundType == QuotePdfBackgroundType.darkPremium) {
      children.addAll([
        // Non-positioned base so the Stack keeps the full page size.
        pw.Container(
          width: double.infinity,
          height: double.infinity,
          color: finish.pageBackground,
        ),
        // Thin cyan inner filigree framing the dark VIP page.
        pw.Positioned.fill(
          left: 8,
          top: 8,
          right: 8,
          bottom: 8,
          child: pw.Container(
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: finish.gold, width: 1),
            ),
          ),
        ),
      ]);
    } else if (backgroundType == QuotePdfBackgroundType.letterhead) {
      children.addAll([
        // Warm champagne paper base (clearly warmer than white).
        pw.Container(
          width: double.infinity,
          height: double.infinity,
          color: finish.pageBackground,
        ),
        // Bold gold filigree border.
        pw.Positioned.fill(
          left: 10,
          top: 10,
          right: 10,
          bottom: 10,
          child: pw.Container(
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: finish.goldLight, width: 4),
            ),
          ),
        ),
        pw.Positioned.fill(
          left: 18,
          top: 18,
          right: 18,
          bottom: 18,
          child: pw.Container(
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: finish.gold, width: 1.4),
            ),
          ),
        ),
      ]);
    }

    if (children.isEmpty && (watermark == null || watermark.isEmpty)) {
      return pw.SizedBox.shrink();
    }

    final watermarkLayer = _watermarkLayer(watermark, theme);
    if (watermarkLayer != null) {
      children.add(watermarkLayer);
    }

    return pw.FullPage(
      ignoreMargins: true,
      child: pw.Stack(children: children),
    );
  }

  pw.Widget? _watermarkLayer(String? watermark, QuotePdfTheme theme) {
    if (watermark == null || watermark.isEmpty) {
      return null;
    }
    return pw.Center(
      child: pw.Transform.rotate(
        angle: -0.55,
        child: pw.Text(
          watermark,
          style: theme.watermarkTextStyle,
          textAlign: pw.TextAlign.center,
        ),
      ),
    );
  }

  pw.Widget _buildFullCompanyHeader(
    QuotePdfDocumentData data,
    QuotePdfTheme theme,
    Uint8List? logoBytes,
  ) {
    final finish = theme.finish;
    final company = data.company;
    final legalLine = QuotePdfFormatter.formatCompanyLegalLine(
      tradeName: company.tradeName,
      legalName: company.legalName,
      cnpj: company.cnpj,
      stateRegistration: company.stateRegistration,
    );

    // In the premium VIP finish, the whole header sits on a dark panel so the
    // brand block stands out immediately as "dark premium". The brand title is
    // drawn with the cyan accent and a VIP badge on the right.
    final isDarkHeader = finish.usesDarkHeader;

    if (finish.isExecutive) {
      return pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  if (logoBytes != null && _isSupportedImage(logoBytes))
                    pw.Container(
                      height: QuotePdfTheme.logoHeaderHeight,
                      constraints: const pw.BoxConstraints(
                        maxWidth: 210,
                      ),
                      alignment: pw.Alignment.centerLeft,
                      child: pw.Image(
                        pw.MemoryImage(logoBytes),
                        fit: pw.BoxFit.contain,
                      ),
                    )
                  else
                    pw.Text(
                      company.tradeName,
                      style: theme.tradeName.copyWith(
                        color: finish.textPrimary,
                        letterSpacing: 3.0,
                      ),
                    ),
                  if (logoBytes == null || !_isSupportedImage(logoBytes))
                    pw.Padding(
                      padding: const pw.EdgeInsets.only(top: 4),
                      child: pw.Text(
                        'SOLUÇÕES EM ÁUDIO E ILUMINAÇÃO',
                        style: theme.caption.copyWith(
                          color: finish.gold,
                          letterSpacing: 2.0,
                        ),
                      ),
                    ),
                ],
              ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text(
                    'PROPOSTA COMERCIAL EXCLUSIVA',
                    style: theme.bodySemiBold.copyWith(
                      fontSize: 8,
                      letterSpacing: 1.5,
                      color: finish.textPrimary,
                    ),
                  ),
                  pw.SizedBox(height: 4),
                  pw.Text(
                    'DOCUMENTO Nº: '
                    '${QuotePdfFormatter.formatClientFacingQuoteNumber(data.quoteNumber)}',
                    style: theme.caption.copyWith(
                      color: finish.textSecondary,
                      fontSize: 7,
                    ),
                  ),
                  pw.SizedBox(height: 2),
                  pw.Text(
                    'EMISSÃO: ${data.proposalDateLabel}',
                    style: theme.caption.copyWith(
                      color: finish.textSecondary,
                      fontSize: 7,
                    ),
                  ),
                ],
              ),
            ],
          ),
          pw.SizedBox(height: 20),
          pw.Container(width: double.infinity, height: 1.5, color: finish.gold),
          pw.SizedBox(height: 2),
          pw.Container(
            width: double.infinity,
            height: 0.5,
            color: finish.border,
          ),
          pw.SizedBox(height: 20),
        ],
      );
    }

    if (isDarkHeader) {
      // VIP header returns to its dark panel (#131318). The multicolor logo is
      // left out here — it would disappear on the dark surface — so the brand is
      // rendered as text (cyan name + yellow subtitle) and a VIP badge.
      return pw.Container(
        width: double.infinity,
        padding: const pw.EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: pw.BoxDecoration(
          color: finish.darkPanel,
          borderRadius: pw.BorderRadius.circular(4),
          border: pw.Border.all(color: finish.gold, width: 0.8),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.center,
          children: [
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.center,
              children: [
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        company.tradeName,
                        style: theme.tradeName.copyWith(
                          color: finish.gold,
                          fontSize: 16,
                        ),
                        textAlign: pw.TextAlign.left,
                      ),
                      pw.SizedBox(height: 2),
                      pw.Text(
                        'FESTAS & EVENTOS',
                        style: theme.caption.copyWith(
                          color: finish.goldLight,
                          fontSize: 7,
                          letterSpacing: 1.2,
                        ),
                        textAlign: pw.TextAlign.left,
                      ),
                    ],
                  ),
                ),
                pw.Container(
                  padding: const pw.EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: pw.BoxDecoration(
                    border: pw.Border.all(color: finish.gold, width: 0.9),
                    borderRadius: pw.BorderRadius.circular(6),
                  ),
                  child: pw.Text(
                    'PROPOSTA COMERCIAL VIP',
                    style: theme.proposalTitle.copyWith(
                      fontSize: 8,
                      color: finish.onDark,
                    ),
                    textAlign: pw.TextAlign.center,
                  ),
                ),
              ],
            ),
            pw.SizedBox(height: 12),
            pw.Container(
              width: double.infinity,
              height: 1.2,
              color: finish.gold,
            ),
          ],
        ),
      );
    }

    // Classic "Branco": logo on the left + centred "ORÇAMENTO" title (mirrors
    // the simple letterhead reference), without the extra company block.
    if (finish.isClassic) {
      return pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              if (logoBytes != null && _isSupportedImage(logoBytes))
                pw.SizedBox(
                  width: 180,
                  height: QuotePdfTheme.logoMaxHeight,
                  child: pw.Image(
                    pw.MemoryImage(logoBytes),
                    fit: pw.BoxFit.contain,
                  ),
                )
              else
                pw.Text(
                  company.tradeName,
                  style: theme.tradeName,
                  textAlign: pw.TextAlign.left,
                ),
              pw.Expanded(
                child: pw.Text(
                  'ORÇAMENTO',
                  style: theme.proposalTitle.copyWith(
                    color: finish.textPrimary,
                    fontSize: 22,
                    letterSpacing: 1.2,
                  ),
                  textAlign: pw.TextAlign.center,
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 10),
          pw.Container(width: double.infinity, height: 1, color: finish.gold),
        ],
      );
    }

    final header = pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.center,
      children: [
        if (logoBytes != null && _isSupportedImage(logoBytes))
          pw.Container(
            height: QuotePdfTheme.logoMaxHeight,
            constraints: const pw.BoxConstraints(maxWidth: 220),
            alignment: pw.Alignment.center,
            child: pw.Image(pw.MemoryImage(logoBytes), fit: pw.BoxFit.contain),
          ),
        if (logoBytes != null && _isSupportedImage(logoBytes))
          pw.SizedBox(height: 8),
        pw.Text(
          company.tradeName,
          style: theme.tradeName,
          textAlign: pw.TextAlign.center,
        ),
        if (legalLine != null) ...[
          pw.SizedBox(height: 3),
          pw.Text(
            legalLine,
            style: theme.caption,
            textAlign: pw.TextAlign.center,
          ),
        ],
        if (company.contactLines.isNotEmpty) ...[
          pw.SizedBox(height: 3),
          pw.Text(
            company.contactLines.join(' • '),
            style: theme.caption,
            textAlign: pw.TextAlign.center,
          ),
        ],
        if (company.address != null) ...[
          pw.SizedBox(height: 3),
          pw.Text(
            company.address!,
            style: theme.caption,
            textAlign: pw.TextAlign.center,
          ),
        ],
        pw.SizedBox(height: 10),
        pw.Container(width: double.infinity, height: 1, color: finish.gold),
      ],
    );

    return header;
  }

  pw.Widget _buildCompactPageHeader(
    QuotePdfDocumentData data,
    QuotePdfTheme theme,
  ) {
    return pw.Column(
      children: [
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Expanded(
              child: pw.Text(
                data.company.tradeName,
                style: theme.compactHeaderTitle,
              ),
            ),
            pw.SizedBox(width: 8),
            pw.Text(
              QuotePdfFormatter.formatClientFacingQuoteNumber(data.quoteNumber),
              style: theme.caption,
            ),
          ],
        ),
        pw.SizedBox(height: 4),
        pw.Container(
          width: double.infinity,
          height: 0.6,
          color: theme.finish.gold,
        ),
        pw.SizedBox(height: 6),
      ],
    );
  }

  pw.Widget _buildProposalIdentification(
    QuotePdfDocumentData data,
    QuotePdfTheme theme,
  ) {
    final finish = theme.finish;
    if (finish.isExecutive) {
      // The executive header already carries the document reference and issue
      // date, so no central identification block is needed here.
      return pw.SizedBox.shrink();
    }

    final isVip = finish.usesDarkBody;

    if (isVip) {
      return pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            QuotePdfFormatter.formatClientFacingQuoteNumber(data.quoteNumber),
            style: theme.proposalTitle.copyWith(fontSize: 14),
            textAlign: pw.TextAlign.left,
          ),
          pw.SizedBox(height: 8),
          pw.Row(
            children: [
              pw.Expanded(
                child: _metaColumn(
                  label: QuotePdfFormatter.proposalDateLabel,
                  value: data.proposalDateLabel,
                  theme: theme,
                  alignLeft: true,
                ),
              ),
              pw.Expanded(
                child: _metaColumn(
                  label: 'Validade',
                  value: data.validityDateLabel ?? '—',
                  theme: theme,
                  alignLeft: true,
                ),
              ),
              pw.Expanded(
                child: _metaColumn(
                  label: 'Status',
                  value: data.statusLabel,
                  theme: theme,
                  badge: data.statusOverlay.badgeText,
                  alignLeft: true,
                ),
              ),
            ],
          ),
        ],
      );
    }

    // Classic "Branco": the header already shows the centred "ORÇAMENTO"
    // title, so here we present the quote number + meta columns only.
    if (finish.isClassic) {
      return pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          pw.Text(
            QuotePdfFormatter.formatClientFacingQuoteNumber(data.quoteNumber),
            style: theme.quoteNumber,
            textAlign: pw.TextAlign.center,
          ),
          pw.SizedBox(height: 8),
          pw.Row(
            children: [
              pw.Expanded(
                child: _metaColumn(
                  label: QuotePdfFormatter.proposalDateLabel,
                  value: data.proposalDateLabel,
                  theme: theme,
                ),
              ),
              pw.Expanded(
                child: _metaColumn(
                  label: 'Validade',
                  value: data.validityDateLabel ?? '—',
                  theme: theme,
                ),
              ),
              pw.Expanded(
                child: _metaColumn(
                  label: 'Status',
                  value: data.statusLabel,
                  theme: theme,
                  badge: data.statusOverlay.badgeText,
                ),
              ),
            ],
          ),
        ],
      );
    }

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.center,
      children: [
        pw.Text(
          'PROPOSTA COMERCIAL',
          style: theme.proposalTitle,
          textAlign: pw.TextAlign.center,
        ),
        pw.SizedBox(height: 4),
        pw.Text(
          QuotePdfFormatter.formatClientFacingQuoteNumber(data.quoteNumber),
          style: theme.quoteNumber,
          textAlign: pw.TextAlign.center,
        ),
        pw.SizedBox(height: 8),
        pw.Row(
          children: [
            pw.Expanded(
              child: _metaColumn(
                label: QuotePdfFormatter.proposalDateLabel,
                value: data.proposalDateLabel,
                theme: theme,
              ),
            ),
            pw.Expanded(
              child: _metaColumn(
                label: 'Validade',
                value: data.validityDateLabel ?? '—',
                theme: theme,
              ),
            ),
            pw.Expanded(
              child: _metaColumn(
                label: 'Status',
                value: data.statusLabel,
                theme: theme,
                badge: data.statusOverlay.badgeText,
              ),
            ),
          ],
        ),
      ],
    );
  }

  pw.Widget _metaColumn({
    required String label,
    required String value,
    required QuotePdfTheme theme,
    String? badge,
    bool alignLeft = false,
  }) {
    final align = alignLeft ? pw.TextAlign.left : pw.TextAlign.center;
    return pw.Column(
      children: [
        pw.Text(label, style: theme.metaLabel, textAlign: align),
        pw.SizedBox(height: 2),
        if (badge != null)
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: theme.finish.gold, width: 0.8),
              borderRadius: pw.BorderRadius.circular(3),
            ),
            child: pw.Text(badge, style: theme.badge, textAlign: align),
          )
        else
          pw.Text(value, style: theme.metaValue, textAlign: align),
      ],
    );
  }

  pw.Widget _buildClientEventSection(
    QuotePdfDocumentData data,
    QuotePdfTheme theme,
  ) {
    final event = data.event;
    final finish = theme.finish;

    if (finish.isExecutive) {
      final eventLines = event == null ? <String>[] : _eventLines(event);
      final locationDate = eventLines.isNotEmpty
          ? eventLines.join('  •  ')
          : '—';
      return pw.Container(
        width: double.infinity,
        padding: const pw.EdgeInsets.all(16),
        decoration: pw.BoxDecoration(
          color: finish.panel,
          border: pw.Border.all(color: finish.border, width: 0.8),
          borderRadius: const pw.BorderRadius.all(pw.Radius.circular(2)),
        ),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Expanded(
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    'CONTRATANTE',
                    style: theme.caption.copyWith(
                      color: finish.gold,
                      letterSpacing: 1.2,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.SizedBox(height: 3),
                  for (final line in QuotePdfFormatter.clientInfoLines(
                    data.client,
                  ).take(2))
                    pw.Text(
                      line,
                      style: theme.bodySemiBold.copyWith(
                        color: finish.textPrimary,
                      ),
                    ),
                ],
              ),
            ),
            pw.SizedBox(width: 16),
            pw.Expanded(
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text(
                    'LOCAL & DATA',
                    style: theme.caption.copyWith(
                      color: finish.gold,
                      letterSpacing: 1.2,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.SizedBox(height: 3),
                  pw.Text(
                    locationDate,
                    style: theme.body.copyWith(color: finish.textPrimary),
                    textAlign: pw.TextAlign.right,
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Expanded(
          child: _infoBlock(
            title: 'Cliente',
            lines: QuotePdfFormatter.clientInfoLines(data.client),
            theme: theme,
          ),
        ),
        if (event != null) ...[
          pw.SizedBox(width: 10),
          pw.Expanded(
            child: _infoBlock(
              title: 'Evento',
              lines: _eventLines(event),
              theme: theme,
            ),
          ),
        ],
      ],
    );
  }

  List<String> _eventLines(QuotePdfEventSection event) {
    final summary = QuotePdfFormatter.joinInlineParts([
      event.name,
      event.type,
      event.dateLabel,
      event.timeLabel,
      if (event.guestCountLabel != null) '${event.guestCountLabel} convidados',
    ]);
    final location = QuotePdfFormatter.joinInlineParts([
      event.venueName,
      event.address,
    ]);

    return [?summary, ?location];
  }

  pw.Widget _infoBlock({
    required String title,
    required List<String> lines,
    required QuotePdfTheme theme,
  }) {
    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.all(QuotePdfTheme.blockPadding),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: theme.finish.border, width: 0.6),
        borderRadius: pw.BorderRadius.circular(4),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            title,
            style: theme.sectionTitle.copyWith(
              decoration: theme.finish.isClassic
                  ? pw.TextDecoration.underline
                  : null,
            ),
          ),
          pw.SizedBox(height: 4),
          for (final line in lines)
            pw.Padding(
              padding: const pw.EdgeInsets.only(
                bottom: QuotePdfTheme.lineSpacing,
              ),
              child: pw.Text(line, style: theme.body),
            ),
        ],
      ),
    );
  }

  pw.Widget _sectionTitle(String title, QuotePdfTheme theme) {
    final decoration =
        theme.finish.isClassic ? pw.TextDecoration.underline : null;
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 4),
      child: pw.Text(
        title,
        style: theme.sectionTitle.copyWith(decoration: decoration),
      ),
    );
  }

  pw.Widget _buildItemsTable(
    pw.Context context,
    List<QuotePdfLineRow> lines,
    QuotePdfTheme theme,
  ) {
    final finish = theme.finish;
    final zebra = finish.zebraBase;
    final headerBackground = finish.usesDarkBody ? finish.panel : finish.gold;

    if (finish.isExecutive) {
      return pw.Table(
        columnWidths: const {
          0: pw.FlexColumnWidth(3.0),
          1: pw.FlexColumnWidth(0.9),
          2: pw.FlexColumnWidth(2.2),
          3: pw.FlexColumnWidth(1.4),
        },
        border: pw.TableBorder(
          left: pw.BorderSide.none,
          right: pw.BorderSide.none,
          top: pw.BorderSide.none,
          bottom: pw.BorderSide(color: finish.border, width: 0.5),
          horizontalInside: pw.BorderSide(color: finish.border, width: 0.4),
          verticalInside: pw.BorderSide.none,
        ),
        children: [
          pw.TableRow(
            decoration: pw.BoxDecoration(color: finish.darkPanel),
            children: [
              _tableHeaderCell('ITEM / DESCRIÇÃO TÉCNICA', theme),
              _tableHeaderCell('QTDE', theme, align: pw.Alignment.center),
              _tableHeaderCell('PADRÃO', theme, align: pw.Alignment.center),
              _tableHeaderCell(
                'VALOR TOTAL',
                theme,
                align: pw.Alignment.centerRight,
              ),
            ],
          ),
          for (final line in lines)
            pw.TableRow(
              children: [
                _tableCell(line.itemName, theme),
                _tableCell(
                  '${line.quantityLabel} ${line.unit}'.trim(),
                  theme,
                  center: true,
                ),
                _tableCell(line.description ?? '', theme, center: true),
                _tableCell(line.lineTotalLabel, theme, right: true),
              ],
            ),
        ],
      );
    }

    if (zebra != null) {
      return pw.Table(
        columnWidths: const {
          0: pw.FlexColumnWidth(3.2),
          1: pw.FlexColumnWidth(1.0),
          2: pw.FlexColumnWidth(2.6),
          3: pw.FlexColumnWidth(1.5),
        },
        border: pw.TableBorder(
          left: pw.BorderSide(color: finish.border, width: 0.4),
          right: pw.BorderSide(color: finish.border, width: 0.4),
          top: pw.BorderSide(color: finish.border, width: 0.4),
          bottom: pw.BorderSide(color: finish.border, width: 0.4),
          horizontalInside: pw.BorderSide(color: finish.border, width: 0.3),
          verticalInside: pw.BorderSide(color: finish.border, width: 0.3),
        ),
        children: [
          pw.TableRow(
            decoration: pw.BoxDecoration(color: headerBackground),
            children: [
              _tableHeaderCell('Item / Equipamento', theme),
              _tableHeaderCell('Qtd', theme, align: pw.Alignment.center),
              _tableHeaderCell('Especificação', theme),
              _tableHeaderCell(
                'Valor (R\$)',
                theme,
                align: pw.Alignment.centerRight,
              ),
            ],
          ),
          for (final line in lines)
            pw.TableRow(
              decoration: pw.BoxDecoration(color: zebra),
              children: [
                _tableCell(line.itemName, theme),
                _tableCell(
                  '${line.quantityLabel} ${line.unit}'.trim(),
                  theme,
                  center: true,
                ),
                _tableCell(line.description ?? '', theme),
                _tableCell(line.lineTotalLabel, theme, right: true),
              ],
            ),
        ],
      );
    }

    return pw.TableHelper.fromTextArray(
      context: context,
      headers: const [
        'Item',
        'Descrição',
        'Qtd',
        'Un.',
        'Preço unit.',
        'Subtotal',
      ],
      headerStyle: theme.tableHeader,
      headerDecoration: pw.BoxDecoration(color: headerBackground),
      cellStyle: theme.tableCell,
      cellPadding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 4),
      border: pw.TableBorder(
        left: pw.BorderSide(color: theme.finish.border, width: 0.4),
        right: pw.BorderSide(color: theme.finish.border, width: 0.4),
        top: pw.BorderSide(color: theme.finish.border, width: 0.4),
        bottom: pw.BorderSide(color: theme.finish.border, width: 0.4),
        horizontalInside: pw.BorderSide(color: theme.finish.border, width: 0.3),
        verticalInside: pw.BorderSide(color: theme.finish.border, width: 0.3),
      ),
      cellAlignments: {
        4: pw.Alignment.centerRight,
        5: pw.Alignment.centerRight,
      },
      headerAlignments: {
        4: pw.Alignment.centerRight,
        5: pw.Alignment.centerRight,
      },
      columnWidths: {
        0: const pw.FlexColumnWidth(1.8),
        1: const pw.FlexColumnWidth(2.7),
        2: const pw.FlexColumnWidth(0.7),
        3: const pw.FlexColumnWidth(0.9),
        4: const pw.FlexColumnWidth(1.1),
        5: const pw.FlexColumnWidth(1.1),
      },
      data: [
        for (final line in lines)
          [
            line.itemName,
            line.description ?? '',
            line.quantityLabel,
            line.unit,
            line.unitPriceLabel,
            line.lineTotalLabel,
          ],
      ],
    );
  }

  pw.Widget _tableHeaderCell(
    String text,
    QuotePdfTheme theme, {
    pw.Alignment? align,
  }) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 4),
      alignment: align ?? pw.Alignment.centerLeft,
      child: pw.Text(text, style: theme.tableHeader),
    );
  }

  pw.Widget _tableCell(
    String text,
    QuotePdfTheme theme, {
    bool center = false,
    bool right = false,
  }) {
    final alignment = right
        ? pw.Alignment.centerRight
        : center
        ? pw.Alignment.center
        : pw.Alignment.centerLeft;
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 4),
      alignment: alignment,
      child: pw.Text(text, style: theme.tableCell),
    );
  }

  pw.Widget _buildFinancialSection(
    QuotePdfFinancialSummary financial,
    QuotePdfDocumentData data,
    QuotePdfTheme theme,
  ) {
    final finish = theme.finish;

    if (finish.isExecutive) {
      final approvalBlock = _buildApprovalAction(data, theme);
      return pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.SizedBox(
                width: 245,
                child: pw.Container(
                  padding: const pw.EdgeInsets.all(12),
                  decoration: pw.BoxDecoration(
                    border: pw.Border(
                      left: pw.BorderSide(color: finish.gold, width: 2),
                    ),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'GARANTIA DE EXECUÇÃO',
                        style: theme.bodySemiBold.copyWith(
                          fontSize: 7.5,
                          letterSpacing: 1.0,
                          color: finish.textPrimary,
                        ),
                      ),
                      pw.SizedBox(height: 4),
                      pw.Text(
                        'Estrutura homologada com equipe técnica no local durante '
                        '100% do evento. Equipamentos reserva prontos para '
                        'contingência imediata.',
                        style: theme.caption.copyWith(
                          color: finish.textSecondary,
                          fontSize: 7,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              pw.Container(
                width: 195,
                padding: const pw.EdgeInsets.all(14),
                decoration: pw.BoxDecoration(
                  color: finish.panel,
                  border: pw.Border.all(color: finish.gold, width: 1),
                  borderRadius: const pw.BorderRadius.all(
                    pw.Radius.circular(2),
                  ),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text(
                      'INVESTIMENTO TOTAL',
                      style: theme.caption.copyWith(
                        color: finish.textSecondary,
                        fontSize: 7,
                        letterSpacing: 1.2,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.SizedBox(height: 4),
                    pw.Text(
                      financial.totalLabel,
                      style: theme.total.copyWith(
                        color: finish.gold,
                        fontSize: 16,
                      ),
                    ),
                    if (financial.discountLabel != null) ...[
                      pw.SizedBox(height: 2),
                      pw.Text(
                        'Desconto: ${financial.discountLabel}',
                        style: theme.caption.copyWith(
                          color: finish.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          if (approvalBlock != null) ...[
            pw.SizedBox(height: 12),
            approvalBlock,
          ],
        ],
      );
    }

    final totalCard = finish.usesDarkBody
        ? pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: pw.BoxDecoration(
              color: finish.goldLight,
              borderRadius: pw.BorderRadius.circular(4),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.stretch,
              children: [
                pw.Text(
                  'INVESTIMENTO TOTAL',
                  style: theme.caption.copyWith(
                    color: finish.onAccent,
                    fontSize: 8,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.SizedBox(height: 2),
                pw.Text(
                  financial.totalLabel,
                  style: theme.total.copyWith(
                    color: finish.onAccent,
                    fontSize: 15,
                  ),
                ),
              ],
            ),
          )
        : pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            decoration: _isGold(finish: finish)
                ? pw.BoxDecoration(
                    borderRadius: pw.BorderRadius.circular(3),
                    gradient: pw.LinearGradient(
                      begin: pw.Alignment.centerLeft,
                      end: pw.Alignment.centerRight,
                      colors: [
                        finish.goldGradientStart,
                        finish.goldGradientEnd,
                      ],
                    ),
                    border: pw.Border.all(
                      color: finish.goldGradientEnd,
                      width: 0.8,
                    ),
                  )
                : pw.BoxDecoration(
                    border: pw.Border(
                      top: pw.BorderSide(color: finish.gold, width: 1.2),
                    ),
                  ),
            child: _financialRow(
              'Total',
              financial.totalLabel,
              theme,
              bold: true,
            ),
          );

    final approvalBlock = _buildApprovalAction(data, theme);

    final columnChildren = <pw.Widget>[
      _financialRow('Subtotal', financial.subtotalLabel, theme),
      if (financial.discountLabel != null)
        _financialRow('Desconto', financial.discountLabel!, theme),
      if (financial.freightLabel != null)
        _financialRow('Frete', financial.freightLabel!, theme),
      pw.SizedBox(height: 4),
      totalCard,
    ];

    return pw.Align(
      alignment: pw.Alignment.centerRight,
      child: pw.SizedBox(
        width: approvalBlock == null ? 220 : 320,
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            ...columnChildren,
            if (approvalBlock != null) ...[
              pw.SizedBox(height: 10),
              approvalBlock,
            ],
          ],
        ),
      ),
    );
  }

  /// Builds the "APROVAR & CONFIRMAR RESERVA" WhatsApp call-to-action shown on
  /// the premium VIP finish when the company has a WhatsApp number.
  pw.Widget? _buildApprovalAction(
    QuotePdfDocumentData data,
    QuotePdfTheme theme,
  ) {
    final finish = theme.finish;

    final destination = QuotePdfFormatter.buildApprovalWhatsAppLink(
      data.company.whatsAppDigits,
    );
    if (destination == null) {
      return null;
    }

    // Premium/VIP uses the yellow accent background; the other finishes use a
    // WhatsApp green so the call-to-action stands out on light paper.
    final buttonColor = finish.usesDarkBody
        ? finish.goldLight
        : PdfColor.fromInt(0xFF25D366);
    final buttonTextColor = finish.usesDarkBody
        ? finish.onAccent
        : PdfColors.white;

    return pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      crossAxisAlignment: pw.CrossAxisAlignment.center,
      children: [
        pw.UrlLink(
          destination: destination,
          child: pw.Container(
            padding: const pw.EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 10,
            ),
            decoration: pw.BoxDecoration(
              color: buttonColor,
              borderRadius: pw.BorderRadius.circular(6),
            ),
            child: pw.Text(
              'APROVAR & CONFIRMAR RESERVA',
              style: theme.bodySemiBold.copyWith(
                fontSize: 8.5,
                color: buttonTextColor,
              ),
            ),
          ),
        ),
        if (data.validityDateLabel != null)
          pw.Text(
            'Validade: ${data.validityDateLabel}',
            style: theme.caption,
            textAlign: pw.TextAlign.right,
          ),
      ],
    );
  }

  bool _isGold({required QuotePdfFinish finish}) =>
      finish == QuotePdfFinish.goldFinish;

  /// Builds a compact human summary of payment methods for the classic footer.
  String _paymentSummary(QuotePdfDocumentData data) {
    final payment = data.payment;
    if (payment == null) {
      return 'Pix e condições combinadas';
    }
    final terms = payment.paymentTerms;
    if (terms != null && terms.trim().isNotEmpty) {
      return terms.trim();
    }
    final pixLabel =
        payment.pixKeyTypeLabel != null ? 'PIX ${payment.pixKeyTypeLabel}' : null;
    if (pixLabel != null) {
      return pixLabel;
    }
    return 'A combinar';
  }

  List<String> _paymentLines(QuotePdfPaymentSection payment) {
    final lines = <String>[];

    if (payment.paymentTerms != null) {
      lines.add('Condições: ${payment.paymentTerms}');
    }

    final pix = QuotePdfFormatter.joinInlineParts([
      if (payment.pixKeyTypeLabel != null) 'PIX ${payment.pixKeyTypeLabel}',
      payment.pixKey,
    ]);
    if (pix != null) {
      lines.add(pix);
    }

    if (payment.beneficiaryName != null) {
      lines.add('Beneficiário: ${payment.beneficiaryName}');
    }

    return lines;
  }

  pw.Widget _buildLightSection({
    required String title,
    required List<String> lines,
    required QuotePdfTheme theme,
  }) {
    final finish = theme.finish;
    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.all(QuotePdfTheme.blockPadding),
      decoration: pw.BoxDecoration(
        color: finish.usesDarkBody ? finish.panel : finish.goldLight,
        border: finish.usesDarkBody
            ? pw.Border.all(color: finish.gold, width: 0.8)
            : null,
        borderRadius: pw.BorderRadius.circular(4),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            title,
            style: theme.sectionTitle.copyWith(
              decoration: theme.finish.isClassic
                  ? pw.TextDecoration.underline
                  : null,
            ),
          ),
          pw.SizedBox(height: 4),
          for (final line in lines)
            pw.Padding(
              padding: const pw.EdgeInsets.only(
                bottom: QuotePdfTheme.lineSpacing,
              ),
              child: pw.Text(line, style: theme.body),
            ),
        ],
      ),
    );
  }

  pw.Widget _buildAcceptanceSection(
    QuotePdfAcceptanceSection section,
    QuotePdfTheme theme,
  ) {
    final finish = theme.finish;
    final isPremium = finish.accentPremium;

    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.all(QuotePdfTheme.blockPadding),
      decoration: pw.BoxDecoration(
        color: finish.usesDarkBody ? finish.panel : finish.goldLight,
        border: pw.Border.all(
          color: isPremium ? finish.gold : finish.border,
          width: isPremium ? 0.8 : 0.6,
        ),
        borderRadius: pw.BorderRadius.circular(4),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          pw.Text(section.title, style: theme.sectionTitle),
          pw.SizedBox(height: 6),
          pw.Text(section.declarationText, style: theme.body),
          pw.SizedBox(height: 6),
          pw.Text(section.localAndDateLine, style: theme.body),
          if (section.approvedAtLabel != null) ...[
            pw.SizedBox(height: 4),
            pw.Text(section.approvedAtLabel!, style: theme.caption),
          ],
          pw.SizedBox(height: 10),
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(
                child: _buildSignatureColumn(
                  block: section.contractorBlock,
                  theme: theme,
                ),
              ),
              pw.SizedBox(width: 12),
              pw.Expanded(
                child: _buildSignatureColumn(
                  block: section.contracteeBlock,
                  theme: theme,
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 8),
          pw.Text(section.disclaimerText, style: theme.disclaimer),
        ],
      ),
    );
  }

  pw.Widget _buildSignatureColumn({
    required QuotePdfSignatureBlock block,
    required QuotePdfTheme theme,
  }) {
    final finish = theme.finish;
    final isPremium = finish.accentPremium;

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        pw.Text(block.roleLabel, style: theme.bodySemiBold),
        pw.SizedBox(height: 18),
        pw.Container(
          height: 22,
          decoration: pw.BoxDecoration(
            border: pw.Border(
              bottom: pw.BorderSide(
                color: isPremium ? finish.gold : finish.textPrimary,
                width: isPremium ? 1 : 0.8,
              ),
            ),
          ),
        ),
        pw.SizedBox(height: 6),
        for (final line in block.identificationLines)
          pw.Padding(
            padding: const pw.EdgeInsets.only(
              bottom: QuotePdfTheme.lineSpacing,
            ),
            child: pw.Text(line, style: theme.caption),
          ),
      ],
    );
  }

  pw.Widget _buildFooter(
    pw.Context context,
    QuotePdfDocumentData data,
    QuotePdfTheme theme,
  ) {
    final finish = theme.finish;
    final company = data.company;
    final legalLine = QuotePdfFormatter.formatCompanyLegalLine(
      tradeName: company.tradeName,
      legalName: company.legalName,
      cnpj: company.cnpj,
      stateRegistration: company.stateRegistration,
    );
    final companyIdentification = [
      legalLine,
      company.contactLines.join(' • '),
      company.address,
    ].where((line) => line != null && line.trim().isNotEmpty).join('  •  ');

    if (finish.isExecutive) {
      final leftText =
          '${company.tradeName} — '
          'SOLUÇÕES EM ÁUDIO E ILUMINAÇÃO';
      final rightText = company.contactLines.join('  ');
      return pw.Column(
        children: [
          pw.Container(
            width: double.infinity,
            height: 0.5,
            color: finish.border,
          ),
          pw.SizedBox(height: 10),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(
                child: pw.Text(
                  leftText,
                  style: theme.caption.copyWith(
                    color: finish.textSecondary,
                    fontSize: 6.5,
                    letterSpacing: 1.0,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ),
              pw.SizedBox(width: 12),
              pw.Expanded(
                child: pw.Text(
                  company.address != null ? '${company.address}' : rightText,
                  style: theme.caption.copyWith(
                    color: finish.textSecondary,
                    fontSize: 6.5,
                    letterSpacing: 1.0,
                  ),
                  textAlign: pw.TextAlign.right,
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 6),
        ],
      );
    }

    return pw.Column(
      children: [
        if (finish.usesDarkBody && companyIdentification.isNotEmpty) ...[
          pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 6),
            child: pw.Text(
              companyIdentification,
              style: theme.caption.copyWith(color: finish.textSecondary),
              textAlign: pw.TextAlign.center,
            ),
          ),
        ],
        pw.Container(
          width: double.infinity,
          height: finish.usesDarkBody ? 1 : 0.5,
          color: finish.footerFiligree,
        ),
        pw.SizedBox(height: 4),
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Expanded(
              flex: 2,
              child: pw.Text(
                QuotePdfFormatter.formatClientFacingQuoteNumber(
                  data.quoteNumber,
                ),
                style: theme.caption,
              ),
            ),
            pw.Expanded(
              flex: 3,
              child: pw.Text(
                data.footerProfessionalText,
                style: theme.caption,
                textAlign: pw.TextAlign.center,
              ),
            ),
            pw.Expanded(
              flex: 2,
              child: pw.Text(
                'Página ${context.pageNumber} de ${context.pagesCount}',
                style: theme.caption,
                textAlign: pw.TextAlign.right,
              ),
            ),
          ],
        ),
      ],
    );
  }

  pw.Widget _financialRow(
    String label,
    String value,
    QuotePdfTheme theme, {
    bool bold = false,
  }) {
    final valueStyle = bold ? theme.total : theme.bodySemiBold;

    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 2),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(label, style: theme.body),
          pw.Text(value, style: valueStyle),
        ],
      ),
    );
  }

  bool _isSupportedImage(Uint8List bytes) {
    if (bytes.length < 4) {
      return false;
    }

    final isPng =
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47;
    final isJpeg = bytes[0] == 0xFF && bytes[1] == 0xD8;

    return isPng || isJpeg;
  }
}
