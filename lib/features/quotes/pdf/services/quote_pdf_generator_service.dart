import 'dart:typed_data';

import 'package:barcode/barcode.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../utils/quote_guarantees.dart';
import '../models/quote_pdf_acceptance_section.dart';
import '../models/quote_pdf_background_type.dart';
import '../models/quote_pdf_document_data.dart';
import '../models/quote_pdf_event_section.dart';
import '../models/quote_pdf_financial_summary.dart';
import '../models/quote_pdf_line_row.dart';
import '../models/quote_pdf_payment_section.dart';
import '../theme/quote_pdf_fonts.dart';
import '../theme/quote_pdf_theme.dart';
import '../utils/quote_pdf_formatter.dart';
import '../utils/quote_pdf_status_policy.dart';
import '../utils/quote_pdf_value_sizer.dart';

abstract class QuotePdfGenerator {
  Future<Uint8List> generate({
    required QuotePdfDocumentData data,
    required QuotePdfFonts fonts,
    Uint8List? logoBytes,
    Uint8List? eventProLogoBytes,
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
    Uint8List? eventProLogoBytes,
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
        footer: (context) => _buildFooter(context, data, theme, logoBytes),
        build: (context) => [
          if (theme.finish.usesDarkBody) ...[
            _buildPremiumHero(data, theme, logoBytes),
            pw.SizedBox(height: QuotePdfTheme.sectionSpacing),
          ] else ...[
            _buildFullCompanyHeader(data, theme, logoBytes),
            pw.SizedBox(height: QuotePdfTheme.sectionSpacing),
            _buildProposalIdentification(data, theme),
            pw.SizedBox(height: QuotePdfTheme.sectionSpacing),
          ],
          _buildClientEventSection(data, theme),
          pw.SizedBox(height: QuotePdfTheme.sectionSpacing),
          _sectionTitle('Itens da proposta', theme),
          _buildItemsTable(context, data.lines, theme),
          pw.SizedBox(height: QuotePdfTheme.sectionSpacing),
          _buildFinancialSection(data.financial, data, theme),
          pw.SizedBox(height: QuotePdfTheme.sectionSpacing),
          _sectionTitle('Etapas do evento', theme),
          _buildTimelineSection(theme),
          pw.SizedBox(height: QuotePdfTheme.sectionSpacing),
          // Inseparable: a quebra de página não pode separar o título
          // "Garantias" dos cards. Sem isto, nos estilos claros (Básico,
          // Timbrado e Executive) o título caía no rodapé de uma página e os
          // cards iam para a seguinte, deixando a seção com cara de vazia.
          // Mesmo tratamento já dado a Pagamento, Observações e Aceite.
          // O próprio construtor aplica o `Inseparable` por bloco (BUG #03).
          _buildGuaranteesSection(data, theme),
          pw.SizedBox(height: QuotePdfTheme.sectionSpacing),
          _buildDifferentiatorsSection(data, theme),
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
          if (theme.finish.usesDarkBody) ...[
            pw.SizedBox(height: QuotePdfTheme.sectionSpacing),
            _buildPremiumPortfolio(theme),
          ],
          pw.SizedBox(height: QuotePdfTheme.sectionSpacing),
          _buildCtaSection(data, theme),
        ],
      ),
    );

    return doc.save();
  }

  /// Classic "Básico" validation notice replacing the signature block: it
  /// invites the client to confirm the quote through the WhatsApp link.
  pw.Widget _buildValidationNotice(
    QuotePdfDocumentData data,
    QuotePdfTheme theme,
  ) {
    final finish = theme.finish;
    final destination = QuotePdfFormatter.buildApprovalWhatsAppLink(
      data.company.whatsAppDigits,
    );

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

  /// Classic "Básico" closing notes inspired by the reference proposal:
  /// review period and copyright line. The payment methods are not repeated
  /// here — they already have their own "Pagamento" section in the document.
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
        pw.Text('• Prazo de Revisões: 5 dias.', style: theme.body),
        pw.SizedBox(height: 2),
        pw.Text(
          '• Direitos Autorais: Todos os direitos reservados a '
          '${data.company.tradeName}.',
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
        // Non-positioned gradient base: soft graphite — kept subtle so the
        // content (not the background) is the protagonist on the page.
        pw.Container(
          width: double.infinity,
          height: double.infinity,
          decoration: pw.BoxDecoration(
            gradient: pw.LinearGradient(
              colors: [finish.pageBackground, PdfColor.fromInt(0xFF191F2B)],
              begin: pw.Alignment.topLeft,
              end: pw.Alignment.bottomRight,
            ),
          ),
        ),
        // Subtle (not neon) inner filigree framing the dark VIP page.
        pw.Positioned.fill(
          left: 8,
          top: 8,
          right: 8,
          bottom: 8,
          child: pw.Container(
            decoration: pw.BoxDecoration(
              border: pw.Border.all(
                color: finish.gold.withAlpha(0.16),
                width: 0.6,
              ),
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

  /// Builds the document masthead. The issuing company is the protagonist:
  /// its logo/name and identification lead the document, without any platform
  /// branding.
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
      final hasLogo = logoBytes != null && _isSupportedImage(logoBytes);
      return pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          pw.SizedBox(height: 2),
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    if (hasLogo)
                      pw.Container(
                        height: 56,
                        constraints: const pw.BoxConstraints(maxWidth: 240),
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
                          fontSize: 20,
                          letterSpacing: 3.0,
                        ),
                      ),
                    pw.SizedBox(height: 4),
                    pw.Text(
                      'SOLUÇÕES EM ÁUDIO E ILUMINAÇÃO',
                      style: theme.caption.copyWith(
                        color: finish.gold,
                        letterSpacing: 2.0,
                      ),
                    ),
                  ],
                ),
              ),
              pw.SizedBox(width: 16),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Container(
                    padding: const pw.EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 5,
                    ),
                    decoration: pw.BoxDecoration(
                      border: pw.Border.all(color: finish.gold, width: 0.9),
                      borderRadius: pw.BorderRadius.circular(4),
                    ),
                    child: pw.Text(
                      'PROPOSTA COMERCIAL',
                      style: theme.proposalTitle.copyWith(
                        fontSize: 8,
                        color: finish.textPrimary,
                        letterSpacing: 1.4,
                      ),
                      textAlign: pw.TextAlign.center,
                    ),
                  ),
                  pw.SizedBox(height: 6),
                  pw.Text(
                    // Canonical document number here: the client-facing
                    // format ("ORÇAMENTO 016 - 2026") would repeat the word
                    // "ORÇAMENTO" right below the PROPOSTA COMERCIAL badge.
                    'DOCUMENTO Nº: ${data.quoteNumber}',
                    style: theme.caption.copyWith(
                      color: finish.textSecondary,
                      fontSize: 7,
                    ),
                    textAlign: pw.TextAlign.right,
                  ),
                  pw.SizedBox(height: 2),
                  pw.Text(
                    'EMISSÃO: ${data.proposalDateLabel}',
                    style: theme.caption.copyWith(
                      color: finish.textSecondary,
                      fontSize: 7,
                    ),
                    textAlign: pw.TextAlign.right,
                  ),
                ],
              ),
            ],
          ),
          pw.SizedBox(height: 18),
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
      // Dark premium panel with the issuer brand and VIP badge. The company
      // is the protagonist; no platform branding is drawn here.
      return pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          pw.SizedBox(height: 2),
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 14,
            ),
            decoration: pw.BoxDecoration(
              color: finish.darkPanel,
              borderRadius: pw.BorderRadius.circular(4),
              border: pw.Border.all(color: finish.gold, width: 0.8),
            ),
            child: pw.Row(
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
                if (logoBytes != null && _isSupportedImage(logoBytes)) ...[
                  pw.SizedBox(width: 12),
                  pw.Container(
                    height: 120,
                    alignment: pw.Alignment.centerLeft,
                    child: pw.Image(
                      pw.MemoryImage(logoBytes),
                      fit: pw.BoxFit.contain,
                    ),
                  ),
                ],
                pw.SizedBox(width: 12),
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
          ),
        ],
      );
    }

    // Classic "Básico": a warm gold-tinted banner on top (matching the gold
    // accent). It carries only the elegant company name — no logo and no
    // duplicated centred "ORÇAMENTO" title, since the quote number
    // ("ORÇAMENTO 011-2026") already appears right below.
    if (finish.isClassic) {
      return pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          pw.SizedBox(height: 2),
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.fromLTRB(18, 14, 18, 12),
            decoration: pw.BoxDecoration(
              gradient: pw.LinearGradient(
                colors: [finish.goldGradientStart, finish.goldGradientEnd],
                begin: pw.Alignment.topLeft,
                end: pw.Alignment.bottomRight,
              ),
              borderRadius: pw.BorderRadius.circular(8),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.stretch,
              children: [
                pw.Text(
                  company.tradeName.toUpperCase(),
                  style: theme.tradeName.copyWith(
                    color: finish.onAccent,
                    fontSize: 15,
                    letterSpacing: 2.0,
                  ),
                  textAlign: pw.TextAlign.center,
                ),
                pw.SizedBox(height: 4),
                pw.Container(
                  width: double.infinity,
                  height: 0.8,
                  color: finish.onAccent.withAlpha(0.4),
                ),
              ],
            ),
          ),
        ],
      );
    }

    // Timbrado (letterhead): the issuer logo — when available — leads the
    // masthead, with the company identification aligned on the right and a
    // single gold rule below. No platform branding is drawn here.
    final hasLogo = logoBytes != null && _isSupportedImage(logoBytes);
    final identificationLines = <String>[
      ?legalLine,
      ...company.contactLines,
      ?company.address,
    ];

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.center,
          children: [
            if (hasLogo) ...[
              pw.Container(
                height: 56,
                constraints: const pw.BoxConstraints(maxWidth: 220),
                alignment: pw.Alignment.centerLeft,
                child: pw.Image(
                  pw.MemoryImage(logoBytes),
                  fit: pw.BoxFit.contain,
                ),
              ),
              pw.SizedBox(width: 16),
            ],
            pw.Expanded(
              child: pw.Column(
                crossAxisAlignment: hasLogo
                    ? pw.CrossAxisAlignment.end
                    : pw.CrossAxisAlignment.center,
                children: [
                  pw.Text(
                    company.tradeName,
                    style: theme.tradeName.copyWith(
                      fontSize: hasLogo ? 15 : 17,
                      letterSpacing: hasLogo ? 1.0 : 2.0,
                    ),
                    textAlign: hasLogo
                        ? pw.TextAlign.right
                        : pw.TextAlign.center,
                  ),
                  pw.SizedBox(height: 3),
                  for (final line in identificationLines)
                    pw.Padding(
                      padding: const pw.EdgeInsets.only(bottom: 1),
                      child: pw.Text(
                        line,
                        style: theme.caption,
                        textAlign: hasLogo
                            ? pw.TextAlign.right
                            : pw.TextAlign.center,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        pw.SizedBox(height: 10),
        pw.Container(width: double.infinity, height: 1.2, color: finish.gold),
        pw.SizedBox(height: 2),
        pw.Container(width: double.infinity, height: 0.5, color: finish.border),
        pw.SizedBox(height: 14),
      ],
    );
  }

  /// Premium hero / cover: a magazine-style opening block with the logo
  /// (translucent, never inside a white box), the company name, a thin rule,
  /// and an organised meta strip with proposal number, client, date and
  /// status. Only used by the Premium finish.
  pw.Widget _buildPremiumHero(
    QuotePdfDocumentData data,
    QuotePdfTheme theme,
    Uint8List? logoBytes,
  ) {
    final finish = theme.finish;
    final eventName = data.event?.name?.isNotEmpty == true
        ? data.event!.name!
        : null;
    final eventDateLabel = data.event?.dateLabel?.isNotEmpty == true
        ? data.event!.dateLabel!
        : null;
    final clientName = data.client.name.trim().isNotEmpty
        ? data.client.name.trim()
        : '—';
    final validity = data.validityDateLabel?.isNotEmpty == true
        ? data.validityDateLabel!
        : '—';

    // The issuer brand is presented as refined typography (trade name), not as
    // its logo image: the stored logo for this company is dark and invisible
    // on the dark Premium hero, while clear letter-spaced text stays legible.

    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.fromLTRB(28, 34, 28, 26),
      decoration: pw.BoxDecoration(
        borderRadius: pw.BorderRadius.circular(12),
        gradient: pw.LinearGradient(
          colors: [finish.pageBackground, finish.darkPanel],
          begin: pw.Alignment.topCenter,
          end: pw.Alignment.bottomCenter,
        ),
        border: pw.Border.all(color: finish.gold.withAlpha(0.22), width: 0.8),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          // === P1/P2: Campo de honra da marca ===
          // The issuer brand is the protagonist. It sits on an elegant,
          // film-like "honour field": a frame of thin lines (no opaque
          // white/black box) that lets the logo breathe into the dark
          // background, preserves its transparency and proportions, and reads
          // as a deliberate placement rather than a pasted image.
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.fromLTRB(0, 6, 0, 4),
            decoration: pw.BoxDecoration(
              border: pw.Border(
                top: pw.BorderSide(
                  color: finish.gold.withAlpha(0.35),
                  width: 0.7,
                ),
                bottom: pw.BorderSide(
                  color: finish.gold.withAlpha(0.35),
                  width: 0.7,
                ),
              ),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.center,
              children: [
                pw.SizedBox(height: 12),
                // The issuer brand is presented as refined typography instead
                // of the logo image. The stored logo for this company is dark
                // (near-black), which is invisible on the dark Premium hero;
                // a clear, letter-spaced trade name reads as premium and stays
                // legible against the page finish.
                pw.Text(
                  data.company.tradeName,
                  textAlign: pw.TextAlign.center,
                  style: theme.tradeName.copyWith(
                    color: finish.textPrimary,
                    fontSize: 17,
                    letterSpacing: 3.4,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.SizedBox(height: 5),
                pw.Text(
                  'FESTAS & EVENTOS',
                  textAlign: pw.TextAlign.center,
                  style: theme.caption.copyWith(
                    color: finish.gold,
                    fontSize: 8,
                    letterSpacing: 5.4,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.SizedBox(height: 12),
              ],
            ),
          ),
          pw.SizedBox(height: 16),
          // Document identification of the model, replacing the raw quote
          // number in the cover: the real number continues to appear in the
          // footer and page headers, where it belongs as a reference.
          pw.Text(
            'ORÇAMENTO PREMIUM',
            style: theme.caption.copyWith(
              color: finish.gold,
              fontSize: 8.5,
              letterSpacing: 1.4,
              fontWeight: pw.FontWeight.bold,
            ),
            textAlign: pw.TextAlign.center,
          ),
          pw.SizedBox(height: 20),
          // Client headline — the primary high-impact element of the cover.
          pw.Text(
            clientName.isNotEmpty ? clientName : 'Client',
            style: theme.tradeName.copyWith(
              color: finish.textPrimary,
              fontSize: 27,
              letterSpacing: 0.6,
              fontWeight: pw.FontWeight.bold,
            ),
            textAlign: pw.TextAlign.center,
          ),
          pw.SizedBox(height: 10),
          // Event as a discreet subtitle (secondary, elegant).
          pw.Text(
            eventName?.isNotEmpty == true
                ? eventName!.toUpperCase()
                : 'Your event',
            style: theme.caption.copyWith(
              color: finish.textSecondary,
              fontSize: 9,
              letterSpacing: 2.2,
            ),
            textAlign: pw.TextAlign.center,
          ),
          pw.SizedBox(height: 22),
          // Thin accent rule.
          pw.Container(width: 56, height: 1.2, color: finish.gold),
          pw.SizedBox(height: 16),
          // Compact one-line meta: location, date, validity — core context only.
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.center,
            children: [
              _heroMeta(
                'Local',
                _premiumVenueLabel(data),
                theme,
                finish,
                align: pw.TextAlign.center,
              ),
              _heroDivider(finish),
              _heroMeta(
                'Data',
                eventDateLabel ?? data.proposalDateLabel,
                theme,
                finish,
                align: pw.TextAlign.center,
              ),
              _heroDivider(finish),
              _heroMeta(
                'Validade',
                validity,
                theme,
                finish,
                align: pw.TextAlign.center,
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Compact venue line used in the premium hero meta: venue name + address.
  String _premiumVenueLabel(QuotePdfDocumentData data) {
    final venueName = data.event?.venueName?.trim();
    final address = data.event?.address?.trim();
    if (venueName != null && venueName.isNotEmpty) return venueName;
    return (address != null && address.isNotEmpty) ? address : '—';
  }

  /// Compact meta cell used in the premium header: a tiny label above a value
  /// aligned within its column. Used inside [pw.Row] grids, separated by thin
  /// vertical rules (no boxes, no backgrounds).
  pw.Widget _heroMeta(
    String label,
    String value,
    QuotePdfTheme theme,
    QuotePdfFinish finish, {
    pw.TextAlign align = pw.TextAlign.center,
    bool accent = false,
  }) {
    final valueStyle = theme.bodySemiBold.copyWith(
      color: accent ? finish.gold : finish.textPrimary,
      fontSize: 8,
    );
    return pw.Expanded(
      child: pw.Column(
        crossAxisAlignment: accent
            ? pw.CrossAxisAlignment.end
            : pw.CrossAxisAlignment.stretch,
        children: [
          pw.Text(
            label.toUpperCase(),
            style: theme.caption.copyWith(
              color: finish.textSecondary,
              fontSize: 6,
              letterSpacing: 1.1,
              fontWeight: pw.FontWeight.bold,
            ),
            textAlign: align,
          ),
          pw.SizedBox(height: 2),
          pw.Text(value, style: valueStyle, textAlign: align),
        ],
      ),
    );
  }

  /// Thin vertical rule used to separate the premium header meta columns.
  pw.Widget _heroDivider(QuotePdfFinish finish) {
    return pw.Container(
      width: 1,
      height: 24,
      color: finish.gold.withAlpha(0.35),
      margin: const pw.EdgeInsets.symmetric(horizontal: 8),
    );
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
              if (QuotePdfStatusPolicy.shouldShowStatusColumn(
                data.statusOverlay,
                data.statusLabel,
              ))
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

    // Classic "Básico": the header already shows the centred "ORÇAMENTO"
    // title, so here we present the document label + meta columns only. The
    // real quote number remains in the document footer.
    if (finish.isClassic) {
      return pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          pw.Text(
            'ORÇAMENTO',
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
              if (QuotePdfStatusPolicy.shouldShowStatusColumn(
                data.statusOverlay,
                data.statusLabel,
              ))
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
        // Timbrado header identification: the document label "ORÇAMENTO"
        // replaces the repeated number ("ORÇAMENTO 016 - 2026"), which stays
        // in the document footer where it reads as a reference.
        pw.Text(
          'ORÇAMENTO',
          style: theme.proposalTitle,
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
            if (QuotePdfStatusPolicy.shouldShowStatusColumn(
              data.statusOverlay,
              data.statusLabel,
            ))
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
      final (location, dateLine, timeDetailLines) = _executiveLocationDate(
        event,
      );
      return pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          // Corporate event header: name prominent, thin rule below.
          if (event?.name?.isNotEmpty == true) ...[
            pw.Text(
              event!.name!.toUpperCase(),
              style: theme.tradeName.copyWith(
                fontSize: 16,
                letterSpacing: 1.4,
                color: finish.textPrimary,
              ),
            ),
            pw.SizedBox(height: 4),
            pw.Container(width: 44, height: 2, color: finish.gold),
            pw.SizedBox(height: 12),
          ],
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.all(14),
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
                        location,
                        style: theme.body.copyWith(color: finish.textPrimary),
                        textAlign: pw.TextAlign.right,
                      ),
                      if (dateLine != null) ...[
                        pw.SizedBox(height: 3),
                        pw.Text(
                          dateLine,
                          style: theme.body.copyWith(
                            color: finish.textPrimary,
                          ),
                          textAlign: pw.TextAlign.right,
                        ),
                      ],
                      // Horário por dia: as horas entram abaixo da linha de
                      // data, alinhadas à direita como o resto do painel. São
                      // poucas linhas por construção — só os dias com horário
                      // próprio, nunca os quinze dias abrangidos.
                      for (final detailLine in timeDetailLines) ...[
                        pw.SizedBox(height: 2),
                        pw.Text(
                          detailLine,
                          style: theme.body.copyWith(
                            color: finish.textPrimary,
                          ),
                          textAlign: pw.TextAlign.right,
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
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

    return [?summary, ...event.timeDetailLines, ?location];
  }

  /// Executive "LOCAL & DATA" panel content: location on the first line, then
  /// the date/time line and, no evento por dia, as linhas de horário. The event
  /// name is intentionally excluded — it is already the section title above, so
  /// it is not repeated here.
  (String, String?, List<String>) _executiveLocationDate(
    QuotePdfEventSection? event,
  ) {
    final location = QuotePdfFormatter.joinInlineParts([
      event?.venueName,
      event?.address,
    ]);
    final dateLine = QuotePdfFormatter.joinInlineParts([
      event?.dateLabel,
      event?.timeLabel,
    ]);

    return (location ?? '—', dateLine, event?.timeDetailLines ?? const []);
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
    final decoration = theme.finish.isClassic
        ? pw.TextDecoration.underline
        : null;
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 4),
      child: pw.Text(
        title,
        style: theme.sectionTitle.copyWith(decoration: decoration),
      ),
    );
  }

  /// Wraps any section content into a modern premium card: rounded corners,
  /// soft shadow and generous padding, adapting the fill to the finish.
  pw.Widget _buildPremiumCard({
    required QuotePdfTheme theme,
    required pw.Widget child,
    PdfColor? fill,
  }) {
    final finish = theme.finish;
    final surface = fill ?? finish.panel;
    final shadowColor = finish.usesDarkBody ? PdfColors.black : finish.border;
    return pw.Container(
      decoration: pw.BoxDecoration(
        color: surface,
        boxShadow: [QuotePdfTheme.cardShadow(shadowColor)],
        borderRadius: pw.BorderRadius.circular(QuotePdfTheme.cardRadius),
        border: pw.Border.all(color: finish.border, width: 0.5),
      ),
      padding: const pw.EdgeInsets.all(12),
      child: child,
    );
  }

  /// Timeline of the event execution: reserve, planning, setup, event,
  /// teardown. Rendered as five connected steps.
  pw.Widget _buildTimelineSection(QuotePdfTheme theme) {
    const steps = <(String, String)>[
      ('Reserva', 'Proposta aprovada e reserva da data'),
      ('Planejamento', 'Alinhamento de detalhes e logística'),
      ('Montagem', 'Instalação e configuração no local'),
      ('Evento', 'Execução completa no dia'),
      ('Desmontagem', 'Retirada e organização final'),
    ];
    final finish = theme.finish;

    final stepWidgets = <pw.Widget>[];
    for (var i = 0; i < steps.length; i++) {
      final (title, caption) = steps[i];
      final isLast = i == steps.length - 1;
      stepWidgets.add(
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Container(
                  width: 16,
                  height: 16,
                  alignment: pw.Alignment.center,
                  decoration: pw.BoxDecoration(
                    color: finish.gold,
                    shape: pw.BoxShape.circle,
                  ),
                  child: pw.Text(
                    '✓',
                    style: theme.timelineTitle.copyWith(
                      color: finish.onAccent,
                      fontSize: 8,
                    ),
                  ),
                ),
                pw.SizedBox(width: 6),
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(title, style: theme.timelineTitle),
                      pw.SizedBox(height: 1),
                      pw.Text(caption, style: theme.timelineCaption),
                    ],
                  ),
                ),
              ],
            ),
            if (!isLast) ...[
              pw.Container(
                width: 1,
                height: 7,
                margin: const pw.EdgeInsets.only(left: 7, top: 2, bottom: 2),
                color: finish.gold.withAlpha(0.5),
              ),
            ],
          ],
        ),
      );
    }

    return _buildPremiumCard(
      theme: theme,
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < stepWidgets.length; i++) ...[
            pw.Expanded(child: stepWidgets[i]),
            if (i < stepWidgets.length - 1) pw.SizedBox(width: 6),
          ],
        ],
      ),
    );
  }

  /// Checks-style block used by guarantees and differentiators.
  pw.Widget _buildCheckItems(
    List<(String, String)> items,
    QuotePdfTheme theme, {
    required PdfColor accent,
    required PdfColor onAccent,
  }) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        for (final (title, body) in items) ...[
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Container(
                width: 14,
                height: 14,
                alignment: pw.Alignment.center,
                decoration: pw.BoxDecoration(
                  color: accent,
                  borderRadius: pw.BorderRadius.circular(3),
                ),
                child: pw.Text('✓', style: _iconStyle(theme, 8, onAccent)),
              ),
              pw.SizedBox(width: 7),
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(title, style: theme.checkTitle),
                    pw.SizedBox(height: 1),
                    pw.Text(body, style: theme.checkBody),
                  ],
                ),
              ),
            ],
          ),
          if (title != items.last.$1) pw.SizedBox(height: 8),
        ],
      ],
    );
  }

  /// Small helper for icon glyphs (keeps a resolvable PDF font).
  pw.TextStyle _iconStyle(QuotePdfTheme theme, double size, PdfColor color) =>
      pw.TextStyle(fontSize: size, color: color);

  /// Upper bound of guarantee cards rendered inside a single page-safe block.
  ///
  /// BUG #03 — with many guarantee lines the section grew taller than a page
  /// and, wrapped in one `pw.Inseparable` (unbreakable), crashed the build.
  /// 16 keeps every block comfortably below the page height while leaving all
  /// documents up to 16 guarantees rendering exactly as before.
  static const int _maxGuaranteeItemsPerBlock = 16;

  /// Elegant guarantees section rendered as icon cards.
  ///
  /// When the quote carries its own guarantees text (v34), each non-empty line
  /// becomes a check card. Otherwise the system defaults are used — both come
  /// from [QuoteGuarantees], the single source of truth — so the section is
  /// never empty and pre-v34 PDFs stay identical.
  pw.Widget _buildGuaranteesSection(
    QuotePdfDocumentData data,
    QuotePdfTheme theme,
  ) {
    final items = QuoteGuarantees.effectiveItems(data.guarantees);
    // BUG #03 — many guarantee lines made the section taller than a page. Inside
    // a single `pw.Inseparable` the block is unbreakable, so `MultiPage` threw
    // `PdfException: Widget won't fit into the page ...`. The items are split
    // into bounded, page-safe blocks: each block stays whole (title + its cards
    // are never parted — the BUG #02 invariant) and `MultiPage` can place the
    // following blocks on the next pages. Up to [_maxGuaranteeItemsPerBlock]
    // items the output is byte-for-byte the same as before (a single card), so
    // every already-working document is untouched.
    final blocks = <List<(String, String)>>[
      for (var i = 0; i < items.length; i += _maxGuaranteeItemsPerBlock)
        items.sublist(
          i,
          i + _maxGuaranteeItemsPerBlock > items.length
              ? items.length
              : i + _maxGuaranteeItemsPerBlock,
        ),
    ];

    if (blocks.length == 1) {
      return pw.Inseparable(
        child: _buildGuaranteesBlock(blocks.first, theme, withTitle: true),
      );
    }

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < blocks.length; i++) ...[
          if (i > 0) pw.SizedBox(height: QuotePdfTheme.sectionSpacing),
          pw.Inseparable(
            child: _buildGuaranteesBlock(blocks[i], theme, withTitle: i == 0),
          ),
        ],
      ],
    );
  }

  /// A single, unbreakable guarantees card holding at most
  /// [_maxGuaranteeItemsPerBlock] items.
  pw.Widget _buildGuaranteesBlock(
    List<(String, String)> items,
    QuotePdfTheme theme, {
    required bool withTitle,
  }) {
    return _buildPremiumCard(
      theme: theme,
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          if (withTitle) ...[
            _sectionTitle('Garantias', theme),
            pw.SizedBox(height: 8),
          ],
          pw.Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final item in items) _buildGuaranteeItem(item, theme),
            ],
          ),
        ],
      ),
    );
  }

  /// One guarantee card: gold check + title (+ optional body).
  pw.Widget _buildGuaranteeItem((String, String) item, QuotePdfTheme theme) {
    final finish = theme.finish;
    final (title, body) = item;
    return pw.Container(
      width:
          ((QuotePdfTheme.pageFormat.width -
                  QuotePdfTheme.pageMargin.left -
                  QuotePdfTheme.pageMargin.right -
                  12 * 2) -
              16) /
          2,
      padding: const pw.EdgeInsets.all(8),
      decoration: pw.BoxDecoration(
        color: finish.panel,
        borderRadius: pw.BorderRadius.circular(QuotePdfTheme.cardRadius),
        border: pw.Border.all(color: finish.border, width: 0.5),
      ),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          // Check/visto quadrado, no mesmo padrão visual da seção
          // "Por que escolher": item garantido, benefício entregue.
          pw.Container(
            width: 14,
            height: 14,
            alignment: pw.Alignment.center,
            decoration: pw.BoxDecoration(
              color: finish.gold,
              borderRadius: pw.BorderRadius.circular(3),
            ),
            child: pw.Text('✓', style: _iconStyle(theme, 8, finish.onAccent)),
          ),
          pw.SizedBox(width: 7),
          pw.Expanded(
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(title, style: theme.checkTitle),
                // O corpo é opcional: nas garantias escritas pelo
                // usuário cada linha é um título, sem descrição.
                if (body.isNotEmpty) ...[
                  pw.SizedBox(height: 1),
                  pw.Text(body, style: theme.checkBody),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Why choose us section.
  pw.Widget _buildDifferentiatorsSection(
    QuotePdfDocumentData data,
    QuotePdfTheme theme,
  ) {
    final finish = theme.finish;
    return _buildPremiumCard(
      theme: theme,
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            'Por que escolher ${data.company.tradeName}',
            style: theme.bodySemiBold.copyWith(fontSize: 10),
          ),
          pw.SizedBox(height: 8),
          _buildCheckItems(
            const [
              ('Experiência', 'Anos de eventos realizados com excelência.'),
              ('Equipe especializada', 'Profissionais comprometidos.'),
              ('Equipamentos premium', 'Tecnologia de ponta para seu evento.'),
              ('Atendimento', 'Cuidado pessoal do início ao fim.'),
              ('Pontualidade', 'Respeito total aos horários combinados.'),
            ],
            theme,
            accent: finish.gold,
            onAccent: finish.onAccent,
          ),
        ],
      ),
    );
  }

  /// Premium portfolio: three highlighted "events delivered" cards shown on
  /// the dark Premium page as a gallery stand-in (no photos available).
  pw.Widget _buildPremiumPortfolio(QuotePdfTheme theme) {
    final finish = theme.finish;
    const items = <(String, String, String)>[
      ('Casamentos', 'Cerimônias e festas com produção impecável.', '141'),
      ('Corporativo', 'Convenções, lançamentos e eventos empresariais.', '◆'),
      ('Festas & Shows', 'Grandes eventos com som e luz de alto padrão.', '★'),
    ];
    return _buildPremiumCard(
      theme: theme,
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          _sectionTitle('Eventos realizados', theme),
          pw.SizedBox(height: 8),
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < items.length; i++) ...[
                pw.Expanded(
                  child: pw.Container(
                    padding: const pw.EdgeInsets.all(10),
                    decoration: pw.BoxDecoration(
                      gradient: pw.LinearGradient(
                        colors: [finish.border.withAlpha(0.35), finish.panel],
                        begin: pw.Alignment.topLeft,
                        end: pw.Alignment.bottomRight,
                      ),
                      borderRadius: pw.BorderRadius.circular(8),
                      border: pw.Border.all(color: finish.border, width: 0.5),
                    ),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.center,
                      children: [
                        pw.Text(
                          items[i].$3,
                          style: theme.timelineTitle.copyWith(
                            color: finish.gold,
                            fontSize: 18,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                        pw.SizedBox(height: 2),
                        pw.Container(width: 24, height: 1, color: finish.gold),
                        pw.SizedBox(height: 6),
                        pw.Text(
                          items[i].$1,
                          style: theme.checkTitle.copyWith(fontSize: 8),
                          textAlign: pw.TextAlign.center,
                        ),
                        pw.SizedBox(height: 2),
                        pw.Text(
                          items[i].$2,
                          style: theme.checkBody.copyWith(fontSize: 6.5),
                          textAlign: pw.TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                ),
                if (i < items.length - 1) pw.SizedBox(width: 8),
              ],
            ],
          ),
        ],
      ),
    );
  }

  /// Single approval area, rendered only as the final block of the document
  /// (therefore on the last page). Shows the WhatsApp action button and the
  /// QR Code side by side. The button always stays green; the cyan accent is
  /// reserved for titles, icons, lines and highlights.
  pw.Widget _buildCtaSection(QuotePdfDocumentData data, QuotePdfTheme theme) {
    final finish = theme.finish;
    final waLink = QuotePdfFormatter.buildApprovalWhatsAppLink(
      data.company.whatsAppDigits,
    );
    final target =
        waLink ??
        'https://api.whatsapp.com/send?phone=${data.company.whatsAppDigits ?? ''}';

    // QR Code always on a white surface to preserve readability.
    final qrSize = finish.usesDarkBody ? 96.0 : 72.0;
    final qrCard = pw.Container(
      padding: finish.usesDarkBody
          ? const pw.EdgeInsets.all(10)
          : const pw.EdgeInsets.all(8),
      decoration: pw.BoxDecoration(
        color: PdfColors.white,
        borderRadius: pw.BorderRadius.circular(finish.usesDarkBody ? 8 : 4),
        boxShadow: [
          QuotePdfTheme.cardShadow(
            finish.usesDarkBody ? PdfColors.black : finish.gold,
          ),
        ],
      ),
      child: pw.Column(
        mainAxisSize: pw.MainAxisSize.min,
        children: [
          pw.BarcodeWidget(
            data: target,
            barcode: Barcode.qrCode(),
            color: PdfColors.black,
            drawText: false,
            width: qrSize,
            height: qrSize,
          ),
          if (finish.usesDarkBody) ...[
            pw.SizedBox(height: 4),
            pw.Text(
              'Escaneie para aprovar',
              style: theme.caption.copyWith(
                color: PdfColor.fromInt(0xFF334155),
                fontSize: 6.5,
                letterSpacing: 0.5,
                fontWeight: pw.FontWeight.bold,
              ),
              textAlign: pw.TextAlign.center,
            ),
          ],
        ],
      ),
    );

    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.symmetric(vertical: 14, horizontal: 16),
      decoration: pw.BoxDecoration(
        color: finish.usesDarkBody ? finish.panel : finish.panel,
        borderRadius: pw.BorderRadius.circular(QuotePdfTheme.cardRadius),
        border: pw.Border.all(color: finish.gold.withAlpha(0.5), width: 0.6),
      ),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          pw.Expanded(
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'Confirmação da reserva',
                  style: theme.ctaTitle.copyWith(
                    color: finish.textPrimary,
                    fontSize: 14,
                  ),
                ),
                pw.SizedBox(height: 4),
                pw.Text(
                  'Aprove e garanta a sua data. Você será redirecionado para '
                  'o WhatsApp ou E-mail para concluir.',
                  style: theme.ctaSubtitle.copyWith(
                    color: finish.textSecondary,
                    fontSize: 8,
                  ),
                ),
                if (waLink != null) ...[
                  pw.SizedBox(height: 12),
                  // Primary commercial action: approval/confirmation, the main
                  // CTA of the proposal. A real clickable link inside the
                  // document, pointing to the same approval flow of the QR Code.
                  _buildApprovalButton(data, theme),
                  pw.SizedBox(height: 8),
                  // Secondary commercial action "Ajustar proposta": discreet,
                  // gold and smaller so it never competes with the approval
                  // CTA. A real clickable link that opens the negotiation
                  // channel with the issuer.
                  _buildAdjustProposalButton(data, theme),
                ],
              ],
            ),
          ),
          pw.SizedBox(width: 18),
          qrCard,
        ],
      ),
    );
  }

  /// Secondary commercial action "Ajustar proposta": discreet, gold and
  /// smaller so it never competes with the approval CTA. It is still a real
  /// clickable link inside the document, opening the negotiation channel with
  /// the issuer so the client adjusts the proposal instead of abandoning it.
  pw.Widget _buildAdjustProposalButton(
    QuotePdfDocumentData data,
    QuotePdfTheme theme,
  ) {
    final destination = QuotePdfFormatter.buildAdjustProposalWhatsAppLink(
      data.company.whatsAppDigits,
      data.quoteNumber,
    );
    if (destination == null) {
      return pw.SizedBox.shrink();
    }

    final finish = theme.finish;
    return pw.Align(
      alignment: pw.Alignment.centerLeft,
      child: pw.UrlLink(
        destination: destination,
        child: pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: pw.BoxDecoration(
            color: finish.usesDarkBody ? finish.panel : PdfColors.white,
            borderRadius: pw.BorderRadius.circular(8),
            border: pw.Border.all(
              color: finish.gold.withAlpha(0.7),
              width: 0.8,
            ),
          ),
          child: pw.Text(
            'Ajustar proposta',
            style: theme.caption.copyWith(
              fontSize: 8,
              color: finish.gold,
              letterSpacing: 0.6,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
        ),
      ),
    );
  }

  /// Primary commercial action "Aprovar & Confirmar Reserva". It is the main
  /// CTA of the proposal: bigger and green so the client always lands on the
  /// approval decision first. It is a real clickable link inside the document,
  /// pointing to the exact same approval destination used by the QR Code.
  pw.Widget _buildApprovalButton(
    QuotePdfDocumentData data,
    QuotePdfTheme theme,
  ) {
    final destination = QuotePdfFormatter.buildApprovalWhatsAppLink(
      data.company.whatsAppDigits,
    );
    if (destination == null) {
      return pw.SizedBox.shrink();
    }
    final buttonColor = theme.finish.usesDarkBody
        // Premium: usa o token oficial de ação (verde #16C15D).
        ? theme.finish.action
        // Demais templates: mantém o verde WhatsApp da área de aprovação.
        : const PdfColor.fromInt(0xFF25D366);

    return pw.Align(
      alignment: pw.Alignment.centerLeft,
      child: pw.UrlLink(
        destination: destination,
        child: pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 22, vertical: 12),
          decoration: pw.BoxDecoration(
            color: buttonColor,
            borderRadius: pw.BorderRadius.circular(8),
          ),
          child: pw.Text(
            '✓  Aprovar & Confirmar Reserva',
            style: theme.bodySemiBold.copyWith(
              fontSize: 10.5,
              color: PdfColors.white,
              letterSpacing: 0.4,
            ),
          ),
        ),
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
    // Header: on the dark Premium we use a sober graphite fill (not cyan) with
    // white text so column titles read clearly (cyan is reserved for details).
    final headerBackground = finish.usesDarkBody
        ? PdfColor.fromInt(0xFF1A2230)
        : finish.gold;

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
                _tableCell(
                  line.lineTotalLabel,
                  theme,
                  right: true,
                  intense: true,
                ),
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
                _tableCell(
                  line.lineTotalLabel,
                  theme,
                  right: true,
                  intense: true,
                ),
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
    final pad = theme.finish.usesDarkBody ? 8.0 : 4.0;
    return pw.Container(
      padding: pw.EdgeInsets.symmetric(horizontal: 6, vertical: pad),
      alignment: align ?? pw.Alignment.centerLeft,
      child: pw.Text(text, style: theme.tableHeader),
    );
  }

  pw.Widget _tableCell(
    String text,
    QuotePdfTheme theme, {
    bool center = false,
    bool right = false,
    bool intense = false,
  }) {
    final alignment = right
        ? pw.Alignment.centerRight
        : center
        ? pw.Alignment.center
        : pw.Alignment.centerLeft;
    final pad = theme.finish.usesDarkBody ? 8.0 : 4.0;
    final base = theme.tableCell;
    final style = intense
        ? base.copyWith(color: theme.finish.textPrimary)
        : base;
    return pw.Container(
      padding: pw.EdgeInsets.symmetric(horizontal: 6, vertical: pad),
      alignment: alignment,
      child: pw.Text(text, style: style),
    );
  }

  pw.Widget _buildFinancialSection(
    QuotePdfFinancialSummary financial,
    QuotePdfDocumentData data,
    QuotePdfTheme theme,
  ) {
    final finish = theme.finish;

    if (finish.isExecutive) {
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
        ],
      );
    }

    final totalCard = finish.usesDarkBody
        ? pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.all(16),
            decoration: pw.BoxDecoration(
              color: finish.panel,
              borderRadius: pw.BorderRadius.circular(10),
              border: pw.Border.all(color: finish.gold, width: 1.2),
              boxShadow: [QuotePdfTheme.cardShadow(PdfColors.black)],
            ),
            child: pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.center,
              children: [
                pw.Container(
                  width: 38,
                  height: 38,
                  alignment: pw.Alignment.center,
                  decoration: pw.BoxDecoration(
                    color: finish.gold,
                    shape: pw.BoxShape.circle,
                  ),
                  child: pw.Text(
                    'R\$',
                    style: pw.TextStyle(
                      fontSize: 12,
                      color: finish.onAccent,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ),
                pw.SizedBox(width: 14),
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'INVESTIMENTO TOTAL',
                        style: theme.caption.copyWith(
                          color: finish.goldLight,
                          fontSize: 9,
                          fontWeight: pw.FontWeight.bold,
                          letterSpacing: 1.6,
                        ),
                      ),
                      pw.SizedBox(height: 4),
                      pw.Text(
                        financial.totalLabel,
                        style: theme.total.copyWith(
                          color: finish.gold,
                          fontSize: QuotePdfValueSizer.fontSizeFor(
                            financial.totalLabel,
                          ),
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                    ],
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

    final mutedSubtle = finish.usesDarkBody;
    final columnChildren = <pw.Widget>[
      _financialRow(
        'Subtotal',
        financial.subtotalLabel,
        theme,
        muted: mutedSubtle,
      ),
      if (financial.discountLabel != null)
        _financialRow(
          'Desconto',
          financial.discountLabel!,
          theme,
          muted: mutedSubtle,
        ),
      if (financial.freightLabel != null)
        _financialRow(
          'Frete',
          financial.freightLabel!,
          theme,
          muted: mutedSubtle,
        ),
      pw.SizedBox(height: 4),
      totalCard,
    ];

    return pw.Align(
      alignment: pw.Alignment.centerRight,
      child: pw.SizedBox(
        width: 220,
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: columnChildren,
        ),
      ),
    );
  }

  bool _isGold({required QuotePdfFinish finish}) =>
      finish == QuotePdfFinish.goldFinish;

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
          // Digital validation note (replaces manual signature blocks).
          pw.Container(
            padding: const pw.EdgeInsets.all(8),
            decoration: pw.BoxDecoration(
              color: finish.usesDarkBody ? finish.panel : PdfColors.white,
              borderRadius: pw.BorderRadius.circular(4),
              border: pw.Border.all(
                color: isPremium ? finish.gold : finish.border,
                width: 0.5,
              ),
            ),
            child: pw.Text(
              'Esta proposta é validada digitalmente. '
              'A confirmação da reserva ocorre via WhatsApp ou E-mail '
              'e fica registrada no sistema.',
              style: theme.body.copyWith(color: finish.textSecondary),
            ),
          ),
        ],
      ),
    );
  }

  pw.Widget _buildFooter(
    pw.Context context,
    QuotePdfDocumentData data,
    QuotePdfTheme theme,
    Uint8List? issuerLogoBytes,
  ) {
    final finish = theme.finish;
    final company = data.company;
    final legalLine = QuotePdfFormatter.formatCompanyLegalLine(
      tradeName: company.tradeName,
      legalName: company.legalName,
      cnpj: company.cnpj,
      stateRegistration: company.stateRegistration,
    );
    // On the dark Premium footer the contacts are now rendered as functional
    // links, so the institutional identification keeps only the legal line
    // and the address (no repeated contact text).
    final footerIdentification = [
      legalLine,
      company.address,
    ].where((line) => line != null && line.trim().isNotEmpty).join('  •  ');
    final contactStrip = _buildContactLinksRow(data, theme);

    if (finish.isExecutive) {
      // The tagline is already presented in the masthead, so the footer keeps
      // only the trade name on the left (no repeated company info).
      final leftText = company.tradeName;
      final rightText = company.address ?? company.contactLines.join('  ');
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
                  rightText,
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
          if (contactStrip != null) ...[pw.SizedBox(height: 8), contactStrip],
          pw.SizedBox(height: 6),
        ],
      );
    }

    return pw.Column(
      children: [
        if (contactStrip != null)
          pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 6),
            child: contactStrip,
          ),
        if (finish.usesDarkBody && footerIdentification.isNotEmpty) ...[
          // No duplicate issuer logo on the Premium footer: the brand already
          // appears as the protagonist in the hero. Only the institutional
          // identification text remains here (clean, non-redundant footer).
          pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 6),
            child: pw.Text(
              footerIdentification,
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

  /// Functional, clickable contact strip for the footer: small, elegant links
  /// (WhatsApp, Instagram, Site and E-mail) plus the plain phone number when
  /// it differs from WhatsApp. Returns null when the company has no contact
  /// channel, so the footer stays clean and never becomes a heavy bar.
  pw.Widget? _buildContactLinksRow(
    QuotePdfDocumentData data,
    QuotePdfTheme theme,
  ) {
    final finish = theme.finish;
    final company = data.company;
    final items = <pw.Widget>[];

    void addItem(pw.Widget child) {
      if (items.isNotEmpty) {
        items.add(
          pw.Padding(
            padding: const pw.EdgeInsets.symmetric(horizontal: 4),
            child: pw.Text(
              '•',
              style: theme.caption.copyWith(color: finish.textSecondary),
            ),
          ),
        );
      }
      items.add(child);
    }

    pw.Widget linkItem(String label, String destination) {
      return pw.UrlLink(
        destination: destination,
        child: pw.Text(
          label,
          style: theme.caption.copyWith(
            color: finish.gold,
            fontSize: 7,
            letterSpacing: 0.6,
            decoration: pw.TextDecoration.underline,
          ),
        ),
      );
    }

    final whatsAppLink = QuotePdfFormatter.buildWhatsAppLink(
      company.whatsAppDigits,
    );
    if (whatsAppLink != null) {
      addItem(linkItem('WhatsApp', whatsAppLink));
    }

    final instagramLink = QuotePdfFormatter.buildInstagramLink(
      company.instagram,
    );
    if (instagramLink != null) {
      addItem(linkItem('Instagram', instagramLink));
    }

    final websiteLink = QuotePdfFormatter.buildWebsiteLink(company.website);
    if (websiteLink != null) {
      addItem(linkItem('Site', websiteLink));
    }

    final emailLink = QuotePdfFormatter.buildEmailLink(company.email);
    if (emailLink != null) {
      addItem(linkItem('E-mail', emailLink));
    }

    final phoneLabel = QuotePdfFormatter.formatPhoneDigits(company.phoneDigits);
    final phoneDigits =
        company.phoneDigits?.replaceAll(RegExp(r'\D'), '') ?? '';
    final whatsAppDigits =
        company.whatsAppDigits?.replaceAll(RegExp(r'\D'), '') ?? '';
    if (phoneLabel != null && phoneDigits != whatsAppDigits) {
      addItem(
        pw.Text(
          phoneLabel,
          style: theme.caption.copyWith(
            color: finish.textSecondary,
            fontSize: 7,
            letterSpacing: 0.6,
          ),
        ),
      );
    }

    if (items.isEmpty) {
      return null;
    }

    return pw.Wrap(
      alignment: pw.WrapAlignment.center,
      crossAxisAlignment: pw.WrapCrossAlignment.center,
      runSpacing: 2,
      children: items,
    );
  }

  pw.Widget _financialRow(
    String label,
    String value,
    QuotePdfTheme theme, {
    bool bold = false,
    bool muted = false,
  }) {
    final valueStyle = bold ? theme.total : theme.bodySemiBold;

    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 2),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            label,
            style: muted
                ? theme.caption.copyWith(color: theme.finish.textSecondary)
                : theme.body,
          ),
          pw.Text(
            value,
            style: muted
                ? valueStyle.copyWith(color: theme.finish.textSecondary)
                : valueStyle,
          ),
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
