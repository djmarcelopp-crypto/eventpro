/// FEATURE-021 — deterministic sanitizer (no NFC, no extra deps).
class PlayGroundedContextSanitizeResult {
  const PlayGroundedContextSanitizeResult({
    required this.text,
    required this.scalarCount,
    required this.materialControlRemoval,
    required this.truncated,
  });

  final String text;
  final int scalarCount;
  final bool materialControlRemoval;
  final bool truncated;
}

class PlayGroundedContextSanitizer {
  const PlayGroundedContextSanitizer();

  PlayGroundedContextSanitizeResult sanitize(String raw, {int? maxScalars}) {
    final runes = <int>[];
    var material = false;
    for (final r in raw.runes) {
      if (r == 0x00) {
        material = true;
        continue;
      }
      if (_isControl(r)) {
        material = true;
        continue;
      }
      if (_isWhitespace(r)) {
        if (runes.isEmpty || runes.last == 0x20) continue;
        runes.add(0x20);
      } else {
        runes.add(r);
      }
    }
    while (runes.isNotEmpty && runes.first == 0x20) {
      runes.removeAt(0);
    }
    while (runes.isNotEmpty && runes.last == 0x20) {
      runes.removeLast();
    }

    var truncated = false;
    if (maxScalars != null && runes.length > maxScalars) {
      runes.removeRange(maxScalars, runes.length);
      truncated = true;
    }

    return PlayGroundedContextSanitizeResult(
      text: String.fromCharCodes(runes),
      scalarCount: runes.length,
      materialControlRemoval: material,
      truncated: truncated,
    );
  }

  /// C0/C1 controls excluding whitespace handled separately.
  bool _isControl(int r) {
    if (r >= 0x01 && r <= 0x08) return true;
    if (r >= 0x0E && r <= 0x1F) return true;
    if (r == 0x7F) return true;
    if (r >= 0x80 && r <= 0x9F) return true;
    return false;
  }

  bool _isWhitespace(int r) =>
      r == 0x20 ||
      r == 0x09 ||
      r == 0x0A ||
      r == 0x0D ||
      r == 0x0B ||
      r == 0x0C;
}
