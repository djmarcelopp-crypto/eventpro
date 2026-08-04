abstract class QuotePdfFilenameBuilder {
  static const prefix = 'orcamento_';
  static const extension = '.pdf';

  /// Characters that are invalid (or problematic) in a file name.
  static final _invalidCharacters = RegExp(r'[\\/:*?"<>|]');

  /// Trims and replaces invalid file-name characters with a single space.
  static String _normalize(String raw) {
    final cleaned = raw.trim().replaceAll(_invalidCharacters, ' ');
    return cleaned.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  static String build(String quoteNumber, [String? eventName]) {
    final normalizedEvent = eventName == null ? '' : _normalize(eventName);
    final trimmedNumber = quoteNumber.trim();
    final safeNumber = _normalize(trimmedNumber);
    final numberToken = safeNumber.isEmpty ? 'orcamento' : safeNumber;

    if (normalizedEvent.isNotEmpty) {
      return '$normalizedEvent - $numberToken$extension';
    }
    return '$prefix$numberToken$extension';
  }
}
