/// Shared, dependency-free helpers for the app-wide `DD/MM/AAAA` date entry
/// contract. This is the single place that knows how to turn typed/pasted
/// digits into a [DateTime] (or reject them) and how to render a [DateTime]
/// back into the canonical editable format.
///
/// This is intentionally decoupled from any module-specific *display*
/// format (e.g. quotes/clients show month names once a date is committed).
/// Those stay owned by their own formatters; this class only governs what
/// the user types.
abstract class BrazilianDateFormat {
  static const pattern = 'DD/MM/AAAA';

  /// Renders [date] as `DD/MM/AAAA`, using local (non-UTC) components.
  static String format(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    final year = date.year.toString().padLeft(4, '0');
    return '$day/$month/$year';
  }

  /// Parses a fully-typed `DD/MM/AAAA` (or already-formatted `DD/MM/AAAA`)
  /// string into a local, time-less [DateTime]. Returns null when the text
  /// has fewer/more than 8 digits, uses a zero day/month, or does not match
  /// a real calendar date (e.g. `31/02/2026`).
  static DateTime? tryParse(String text) {
    final digits = _digitsOf(text);
    if (digits.length != 8) {
      return null;
    }

    final day = int.parse(digits.substring(0, 2));
    final month = int.parse(digits.substring(2, 4));
    final year = int.parse(digits.substring(4, 8));

    if (day < 1 || day > 31 || month < 1 || month > 12 || year < 1) {
      return null;
    }

    final normalized = DateTime(year, month, day);
    final isRealCalendarDate =
        normalized.year == year &&
        normalized.month == month &&
        normalized.day == day;

    return isRealCalendarDate ? normalized : null;
  }

  /// Whether [text] already carries the 8 digits a complete date needs
  /// (regardless of separators), i.e. typing is "done" even if invalid.
  static bool hasCompleteDigits(String text) => _digitsOf(text).length == 8;

  static String _digitsOf(String text) => text.replaceAll(RegExp(r'\D'), '');
}
