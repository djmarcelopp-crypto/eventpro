import 'play_grounded_context_budget.dart';
import 'play_grounded_context_sanitizer.dart';
import 'play_grounded_context_stable_digest.dart';
import 'play_grounded_context_types.dart';

/// FEATURE-021 — one grounded context entry (immutable).
class PlayGroundedContextEntry {
  /// [text] must already be sanitizer output (no further changes, no truncation).
  /// Digest and scalarCount are derived internally from [text].
  factory PlayGroundedContextEntry({
    required PlayGroundedContextEntryKind kind,
    required PlayGroundedContextSupport support,
    required String text,
    required bool truncated,
    required List<String> opaqueSourceKeys,
    required List<String> opaqueEvidenceKeys,
  }) {
    if (text.isEmpty) {
      throw ArgumentError.value(text, 'text', 'non-empty sanitized text');
    }
    const sanitizer = PlayGroundedContextSanitizer();
    // Validate already-sanitized: no truncation path, exact equality.
    final sanitized = sanitizer.sanitize(text);
    if (sanitized.truncated) {
      throw ArgumentError.value(text, 'text', 'must not require truncation');
    }
    if (sanitized.materialControlRemoval) {
      throw ArgumentError.value(text, 'text', 'must not contain NUL/controls');
    }
    if (sanitized.text != text) {
      throw ArgumentError.value(
        text,
        'text',
        'must already equal sanitizer output '
            '(no leading/trailing/uncollapsed whitespace)',
      );
    }
    final scalarCount = text.runes.length;
    if (scalarCount > PlayGroundedContextBudget.maxScalarsPerEntry) {
      throw ArgumentError.value(
        scalarCount,
        'scalarCount',
        'must be ≤ ${PlayGroundedContextBudget.maxScalarsPerEntry}',
      );
    }
    final digest = playGroundedContextStableDigest('content|$text');
    final src = playGroundedCanonicalHexKeys(
      opaqueSourceKeys,
      fieldName: 'opaqueSourceKeys',
    );
    final ev = playGroundedCanonicalHexKeys(
      opaqueEvidenceKeys,
      fieldName: 'opaqueEvidenceKeys',
    );
    final material =
        '${kind.name}|${support.name}|$digest|'
        '${truncated ? '1' : '0'}|${src.join(',')}|${ev.join(',')}';
    return PlayGroundedContextEntry._(
      id: 'pgce|${playGroundedContextStableDigest(material)}',
      kind: kind,
      support: support,
      text: text,
      normalizedContentDigest: digest,
      scalarCount: scalarCount,
      truncated: truncated,
      opaqueSourceKeys: List.unmodifiable(src),
      opaqueEvidenceKeys: List.unmodifiable(ev),
    );
  }

  const PlayGroundedContextEntry._({
    required this.id,
    required this.kind,
    required this.support,
    required this.text,
    required this.normalizedContentDigest,
    required this.scalarCount,
    required this.truncated,
    required this.opaqueSourceKeys,
    required this.opaqueEvidenceKeys,
  });

  final String id;
  final PlayGroundedContextEntryKind kind;
  final PlayGroundedContextSupport support;
  final String text;
  final String normalizedContentDigest;
  final int scalarCount;
  final bool truncated;
  final List<String> opaqueSourceKeys;
  final List<String> opaqueEvidenceKeys;

  String get dedupeKey => '${kind.name}|$normalizedContentDigest';

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'kind': kind.name,
    'support': support.name,
    'scalarCount': scalarCount,
    'textLength': text.length,
    'truncated': truncated,
    'opaqueSourceKeyCount': opaqueSourceKeys.length,
    'opaqueEvidenceKeyCount': opaqueEvidenceKeys.length,
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PlayGroundedContextEntry && other.id == id;

  @override
  int get hashCode => id.hashCode;
}
