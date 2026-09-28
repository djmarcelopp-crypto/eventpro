/// Responsive sizing for monetary values rendered as a single PDF line.
///
/// The PDF value ("R$ 20.000,00") must stay on ONE line inside the fixed
/// "INVESTIMENTO TOTAL" card. Because the available width is bounded and
/// larger amounts must not wrap, we scale the font size down as the rendered
/// text grows, while capping at a premium ceiling for shorter values.
///
/// Measurement uses proportional per-glyph advance widths (in `em`) matching
/// the Inter SemiBold font actually embedded in the document, instead of a
/// naive character count, so currencies with different digit groups are
/// sized accurately.
class QuotePdfValueSizer {
  QuotePdfValueSizer._();

  /// Maximum font size used when the value is short enough to comfortably fit
  /// (keeps the premium look while in one line).
  static const double maxFontSize = 20;

  /// Smallest legible font size ever used, so very long values stay readable.
  static const double minFontSize = 14;

  /// Available horizontal width (in PDF points) for the value text, measured
  /// from the VIP total card layout: the right-aligned 220pt column minus the
  /// card padding (16pt x2) and the leading "R$" icon + spacing (52pt).
  static const double availableWidth = 132;

  /// Safety margin so we never sit exactly at the overflow edge.
  static const double margin = 2;

  static double _advanceFor(String rune) {
    // Inter SemiBold proportional advances (em).
    switch (rune) {
      case 'R':
        return 0.75;
      case 'r':
        return 0.5;
      case '\$':
        return 0.55;
      case ' ':
      case '\u00A0':
        return 0.28;
      case '1':
      case '4':
        return 0.55;
      case '.':
      case ',':
        return 0.3;
      case '0':
      case '2':
      case '3':
      case '5':
      case '6':
      case '7':
      case '8':
      case '9':
        return 0.6;
      default:
        return 0.6;
    }
  }

  /// Total estimated width (em) for [value].
  static double _advanceEm(String value) {
    var total = 0.0;
    for (final rune in value.runes) {
      total += _advanceFor(String.fromCharCode(rune));
    }
    return total;
  }

  /// Width (in PDF points) if [value] is rendered at [fontSize] points.
  static double widthAt(String value, double fontSize) =>
      _advanceEm(value) * fontSize;

  /// Font size that keeps [value] on one line within [availableWidth].
  static double fontSizeFor(String value) {
    final em = _advanceEm(value);
    if (em <= 0) {
      return maxFontSize;
    }
    final budget = availableWidth - margin;
    final needed = budget / em;
    return needed.clamp(minFontSize, maxFontSize);
  }
}
