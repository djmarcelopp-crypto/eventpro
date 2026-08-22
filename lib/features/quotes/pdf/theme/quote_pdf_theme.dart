import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../models/quote_pdf_background_type.dart';
import 'quote_pdf_fonts.dart';

/// Palette used by the generator to draw the finish (light / premium VIP /
/// premium gold) while keeping the base layout identical.
class QuotePdfFinish {
  const QuotePdfFinish({
    required this.pageBackground,
    required this.textPrimary,
    required this.textSecondary,
    required this.gold,
    required this.goldLight,
    required this.border,
    required this.darkPanel,
    required this.panel,
    required this.onDark,
    required this.onAccent,
    required this.goldGradientStart,
    required this.goldGradientEnd,
    required this.sideBarColor,
    required this.footerFiligree,
    required this.tableHeaderText,
    this.zebraBase = _noZebra,
    this.actionColor,
  });

  final PdfColor pageBackground;
  final PdfColor textPrimary;
  final PdfColor textSecondary;
  final PdfColor gold;
  final PdfColor goldLight;
  final PdfColor border;
  final PdfColor darkPanel;
  final PdfColor panel;
  final PdfColor onDark;
  final PdfColor onAccent;
  final PdfColor goldGradientStart;
  final PdfColor goldGradientEnd;
  final PdfColor sideBarColor;
  final PdfColor footerFiligree;
  final PdfColor tableHeaderText;

  /// Color used for primary action buttons (e.g. "Aprovar Proposta"). Falls
  /// back to [gold] when not set, keeping the other finishes unchanged.
  final PdfColor? actionColor;
  PdfColor get action => actionColor ?? gold;
  /// Alternate row color used to create the zebra effect on dark bodies, or
  /// null when the finish does not use a striped table.
  static const PdfColor? _noZebra = null;
  final PdfColor? zebraBase;

  /// Whether the whole document body sits on a dark background. When true,
  /// panels, borders, footer and the acceptance box are drawn on dark
  /// surfaces and the table is striped.
  bool get usesDarkBody => pageBackground.luminance < 0.2;

  /// Whether the full company header must be placed on a dark panel.
  bool get usesDarkHeader => sideBarColor.luminance < 0.2;

  /// Whether signature/footer emphasis uses the accent color (premium gold or
  /// VIP cyan) instead of a neutral tone. True for premium and VIP finishes.
  bool get accentPremium => sideBarColor != PdfColors.white;

  /// Whether this is the high-end white "Executive" finish with editorial
  /// gold accents, technical table and institutional footer.
  bool get isExecutive => identical(this, executive);

  /// Whether this is the classic neutral "Básico" finish with the simple
  /// logo + centred "ORÇAMENTO" header.
  bool get isClassic => identical(this, light);

  static const light = QuotePdfFinish(
    pageBackground: PdfColors.white,
    textPrimary: PdfColor.fromInt(0xFF1A1A1A),
    textSecondary: PdfColor.fromInt(0xFF4A4A4A),
    gold: PdfColor.fromInt(0xFFB8962E),
    goldLight: PdfColor.fromInt(0xFFF6F1E3),
    border: PdfColor.fromInt(0xFFE6E6E6),
    darkPanel: PdfColor.fromInt(0xFF1A1A1A),
    panel: PdfColor.fromInt(0xFFF8F4EA),
    onDark: PdfColors.white,
    onAccent: PdfColor.fromInt(0xFF5C4500),
    goldGradientStart: PdfColor.fromInt(0xFFF3E8BF),
    goldGradientEnd: PdfColor.fromInt(0xFFE4CE8E),
    sideBarColor: PdfColors.white,
    footerFiligree: PdfColor.fromInt(0xFFE6E6E6),
    tableHeaderText: PdfColors.white,
  );

  /// Premium VIP finish: a full dark page with a restrained cyan accent used
  /// only for titles, icons, lines and highlights, plus a green action
  /// button — dark graphite base (#0F1117 / #171B22 / #1E293B), accent #2EA3E8,
  /// button #16C15D. Mapped to [QuotePdfBackgroundType.darkPremium].
  static const vip = QuotePdfFinish(
    pageBackground: PdfColor.fromInt(0xFF10131B),
    textPrimary: PdfColor.fromInt(0xFFF4F6FA),
    textSecondary: PdfColor.fromInt(0xFF9AA6B6),
    gold: PdfColor.fromInt(0xFF4FB3E8),
    goldLight: PdfColor.fromInt(0xFFBBD8EE),
    border: PdfColor.fromInt(0xFF232B38),
    darkPanel: PdfColor.fromInt(0xFF161B24),
    panel: PdfColor.fromInt(0xFF161B24),
    onDark: PdfColors.white,
    onAccent: PdfColor.fromInt(0xFF04222E),
    goldGradientStart: PdfColor.fromInt(0xFF2EA3E8),
    goldGradientEnd: PdfColor.fromInt(0xFF10131B),
    sideBarColor: PdfColor.fromInt(0xFF161B24),
    footerFiligree: PdfColor.fromInt(0xFF2A3A4C),
    tableHeaderText: PdfColors.white,
    zebraBase: PdfColor.fromInt(0xFF1D2530),
    actionColor: PdfColor.fromInt(0xFF1B7A44),
  );

  /// Premium "paper" finish: champagne base with metallic gold accents, a
  /// gold total box (gradient + dark text) and a gold filigree footer.
  static const goldFinish = QuotePdfFinish(
    pageBackground: PdfColor.fromInt(0xFFFDFBF5),
    textPrimary: PdfColor.fromInt(0xFF2B2417),
    textSecondary: PdfColor.fromInt(0xFF5A5040),
    gold: PdfColor.fromInt(0xFFD4AF37),
    goldLight: PdfColor.fromInt(0xFFF3E5AB),
    border: PdfColor.fromInt(0xFFE8D9A0),
    darkPanel: PdfColor.fromInt(0xFF1A1A1A),
    panel: PdfColor.fromInt(0xFFF3E5AB),
    onDark: PdfColors.white,
    onAccent: PdfColors.white,
    goldGradientStart: PdfColor.fromInt(0xFFF6E27A),
    goldGradientEnd: PdfColor.fromInt(0xFFB8962E),
    sideBarColor: PdfColor.fromInt(0xFFD4AF37),
    footerFiligree: PdfColor.fromInt(0xFFD4AF37),
    tableHeaderText: PdfColors.white,
  );

  static const executive = QuotePdfFinish(
    pageBackground: PdfColors.white,
    textPrimary: PdfColor.fromInt(0xFF111827),
    textSecondary: PdfColor.fromInt(0xFF6B7280),
    gold: PdfColor.fromInt(0xFFC5A059),
    goldLight: PdfColor.fromInt(0xFFFAFAFA),
    border: PdfColor.fromInt(0xFFE5E7EB),
    darkPanel: PdfColor.fromInt(0xFF111827),
    panel: PdfColor.fromInt(0xFFFAFAFA),
    onDark: PdfColors.white,
    onAccent: PdfColors.white,
    goldGradientStart: PdfColor.fromInt(0xFFC5A059),
    goldGradientEnd: PdfColor.fromInt(0xFFA8863E),
    sideBarColor: PdfColors.white,
    footerFiligree: PdfColor.fromInt(0xFFC5A059),
    tableHeaderText: PdfColors.white,
  );

  static QuotePdfFinish forBackground(QuotePdfBackgroundType type) {
    return switch (type) {
      QuotePdfBackgroundType.white => light,
      QuotePdfBackgroundType.darkPremium => vip,
      QuotePdfBackgroundType.letterhead => goldFinish,
      QuotePdfBackgroundType.executive => executive,
    };
  }
}

class QuotePdfTheme {
  QuotePdfTheme._({
    required this.themeData,
    required this.tradeName,
    required this.proposalTitle,
    required this.quoteNumber,
    required this.sectionTitle,
    required this.body,
    required this.bodySemiBold,
    required this.caption,
    required this.metaLabel,
    required this.metaValue,
    required this.tableHeader,
    required this.tableCell,
    required this.badge,
    required this.watermarkTextStyle,
    required this.total,
    required this.compactHeaderTitle,
    required this.disclaimer,
    required this.finish,
    required this.heroTitle,
    required this.heroSubtitle,
    required this.ctaTitle,
    required this.ctaSubtitle,
    required this.checkTitle,
    required this.checkBody,
    required this.timelineTitle,
    required this.timelineCaption,
    required this.vipBadge,
  });

  /// Rounded-corner radius used across premium cards.
  static const double cardRadius = 8;

  /// Padding used inside premium cards.
  static const pw.EdgeInsets cardPadding = pw.EdgeInsets.all(12);

  /// Soft shadow reused by premium cards (drawn as a subtle border/edge to
  /// keep the print robust, since true blur is expensive in the PDF layer).
  static pw.BoxShadow cardShadow(PdfColor color) => pw.BoxShadow(
        color: color.withAlpha(0.1),
        blurRadius: 1.5,
        spreadRadius: 0,
        offset: const PdfPoint(0, 1),
      );

  static const pageFormat = PdfPageFormat.a4;
  static const pageMargin = pw.EdgeInsets.symmetric(horizontal: 36, vertical: 32);

  static const double logoMaxHeight = 72;
  static const double logoHeaderHeight = 48;
  static const double sectionSpacing = 14;
  static const double lineSpacing = 3;
  static const double blockPadding = 10;

  /// The premium palette used to render this document palette.
  final QuotePdfFinish finish;

  final pw.ThemeData themeData;
  final pw.TextStyle tradeName;
  final pw.TextStyle proposalTitle;
  final pw.TextStyle quoteNumber;
  final pw.TextStyle sectionTitle;
  final pw.TextStyle body;
  final pw.TextStyle bodySemiBold;
  final pw.TextStyle caption;
  final pw.TextStyle metaLabel;
  final pw.TextStyle metaValue;
  final pw.TextStyle tableHeader;
  final pw.TextStyle tableCell;
  final pw.TextStyle badge;
  final pw.TextStyle watermarkTextStyle;
  final pw.TextStyle total;
  final pw.TextStyle compactHeaderTitle;
  final pw.TextStyle disclaimer;
  final pw.TextStyle heroTitle;
  final pw.TextStyle heroSubtitle;
  final pw.TextStyle ctaTitle;
  final pw.TextStyle ctaSubtitle;
  final pw.TextStyle checkTitle;
  final pw.TextStyle checkBody;
  final pw.TextStyle timelineTitle;
  final pw.TextStyle timelineCaption;
  final pw.TextStyle vipBadge;

  static QuotePdfTheme create(
    QuotePdfFonts fonts, {
    QuotePdfBackgroundType backgroundType = QuotePdfBackgroundType.white,
  }) {
    final palette = QuotePdfFinish.forBackground(backgroundType);
    final bodyStyle = pw.TextStyle(
      font: fonts.regular,
      fontSize: 9.5,
      color: palette.textPrimary,
    );
    final captionStyle = pw.TextStyle(
      font: fonts.regular,
      fontSize: 8,
      color: palette.textSecondary,
    );

    return QuotePdfTheme._(
      themeData: pw.ThemeData.withFont(
        base: fonts.regular,
        bold: fonts.semiBold,
      ),
      tradeName: pw.TextStyle(
        font: fonts.semiBold,
        fontSize: 18,
        color: palette.textPrimary,
      ),
      proposalTitle: pw.TextStyle(
        font: fonts.semiBold,
        fontSize: 14,
        color: palette.gold,
        letterSpacing: 1.2,
      ),
      quoteNumber: pw.TextStyle(
        font: fonts.semiBold,
        fontSize: 11,
        color: palette.textPrimary,
      ),
      sectionTitle: pw.TextStyle(
        font: fonts.semiBold,
        fontSize: 10,
        color: palette.gold,
      ),
      body: bodyStyle,
      bodySemiBold: pw.TextStyle(
        font: fonts.semiBold,
        fontSize: 9.5,
        color: palette.textPrimary,
      ),
      caption: captionStyle,
      metaLabel: pw.TextStyle(
        font: fonts.regular,
        fontSize: 7.5,
        color: palette.textSecondary,
      ),
      metaValue: pw.TextStyle(
        font: fonts.semiBold,
        fontSize: 9,
        color: palette.textPrimary,
      ),
      tableHeader: pw.TextStyle(
        font: fonts.semiBold,
        fontSize: 8.5,
        color: palette.tableHeaderText,
      ),
      tableCell: bodyStyle,
      badge: pw.TextStyle(
        font: fonts.semiBold,
        fontSize: 8.5,
        color: palette.gold,
      ),
      watermarkTextStyle: pw.TextStyle(
        font: fonts.semiBold,
        fontSize: 60,
        color: palette.gold.withAlpha(0.13),
      ),
      total: pw.TextStyle(
        font: fonts.semiBold,
        fontSize: 13,
        color: palette.textPrimary,
      ),
      compactHeaderTitle: pw.TextStyle(
        font: fonts.semiBold,
        fontSize: 9,
        color: palette.textPrimary,
      ),
      disclaimer: pw.TextStyle(
        font: fonts.regular,
        fontSize: 7,
        color: palette.textSecondary,
      ),
      heroTitle: pw.TextStyle(
        font: fonts.semiBold,
        fontSize: 26,
        color: palette.textPrimary,
        letterSpacing: 0.5,
      ),
      heroSubtitle: pw.TextStyle(
        font: fonts.regular,
        fontSize: 11,
        color: palette.textSecondary,
        letterSpacing: 0.4,
      ),
      ctaTitle: pw.TextStyle(
        font: fonts.semiBold,
        fontSize: 13,
        color: palette.onAccent,
      ),
      ctaSubtitle: pw.TextStyle(
        font: fonts.regular,
        fontSize: 8,
        color: palette.onAccent,
      ),
      checkTitle: pw.TextStyle(
        font: fonts.semiBold,
        fontSize: 9,
        color: palette.textPrimary,
      ),
      checkBody: pw.TextStyle(
        font: fonts.regular,
        fontSize: 8,
        color: palette.textSecondary,
      ),
      timelineTitle: pw.TextStyle(
        font: fonts.semiBold,
        fontSize: 8.5,
        color: palette.textPrimary,
      ),
      timelineCaption: pw.TextStyle(
        font: fonts.regular,
        fontSize: 7,
        color: palette.textSecondary,
      ),
      vipBadge: pw.TextStyle(
        font: fonts.semiBold,
        fontSize: 7,
        color: palette.goldLight,
        letterSpacing: 1,
      ),
      finish: palette,
    );
  }
}
