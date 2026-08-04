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

  /// Whether this is the classic neutral "Branco" finish with the simple
  /// logo + centred "ORÇAMENTO" header.
  bool get isClassic => identical(this, light);

  static const light = QuotePdfFinish(
    pageBackground: PdfColors.white,
    textPrimary: PdfColor.fromInt(0xFF1A1A1A),
    textSecondary: PdfColor.fromInt(0xFF4A4A4A),
    gold: PdfColor.fromInt(0xFFB8962E),
    goldLight: PdfColor.fromInt(0xFFF8F4EA),
    border: PdfColor.fromInt(0xFFE6E6E6),
    darkPanel: PdfColor.fromInt(0xFF1A1A1A),
    panel: PdfColor.fromInt(0xFFF8F4EA),
    onDark: PdfColors.white,
    onAccent: PdfColors.white,
    goldGradientStart: PdfColor.fromInt(0xFFF6E27A),
    goldGradientEnd: PdfColor.fromInt(0xFFB8962E),
    sideBarColor: PdfColors.white,
    footerFiligree: PdfColor.fromInt(0xFFE6E6E6),
    tableHeaderText: PdfColors.white,
  );

  /// Premium VIP finish: a full dark page (#0F0F12) with cyan accent and a
  /// yellow call-to-action, a striped dark table and a light-tone header on a
  /// dark panel. Mapped to [QuotePdfBackgroundType.darkPremium].
  static const vip = QuotePdfFinish(
    pageBackground: PdfColor.fromInt(0xFF0F0F12),
    textPrimary: PdfColor.fromInt(0xFFF5F6F8),
    textSecondary: PdfColor.fromInt(0xFFB9BCC4),
    gold: PdfColor.fromInt(0xFF00A8E8),
    goldLight: PdfColor.fromInt(0xFFFFD000),
    border: PdfColor.fromInt(0xFF2A2A32),
    darkPanel: PdfColor.fromInt(0xFF131318),
    panel: PdfColor.fromInt(0xFF1A1A22),
    onDark: PdfColors.white,
    onAccent: PdfColor.fromInt(0xFF0F0F12),
    goldGradientStart: PdfColor.fromInt(0xFFFFD000),
    goldGradientEnd: PdfColor.fromInt(0xFF00A8E8),
    sideBarColor: PdfColor.fromInt(0xFF131318),
    footerFiligree: PdfColor.fromInt(0xFF00A8E8),
    tableHeaderText: PdfColor.fromInt(0xFFFFD000),
    zebraBase: PdfColor.fromInt(0xFF131318),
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
  });

  static const pageFormat = PdfPageFormat.a4;
  static const pageMargin = pw.EdgeInsets.symmetric(horizontal: 36, vertical: 32);

  static const double logoMaxHeight = 72;
  static const double logoHeaderHeight = 48;
  static const double sectionSpacing = 10;
  static const double lineSpacing = 2;
  static const double blockPadding = 8;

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
      finish: palette,
    );
  }
}
