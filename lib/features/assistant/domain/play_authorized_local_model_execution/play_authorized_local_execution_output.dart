import 'play_authorized_local_execution_policy.dart';
import 'play_authorized_local_execution_stable_digest.dart';

/// FEATURE-024 — sanitized untrusted model output (in-memory only).
class PlayAuthorizedLocalExecutionOutput {
  factory PlayAuthorizedLocalExecutionOutput({
    required String rawContent,
    required String planId,
    required String requestContentDigest,
  }) {
    final sanitized = sanitizeModelOutput(rawContent);
    if (sanitized.isEmpty) {
      throw ArgumentError('output content empty after sanitize');
    }
    final truncated =
        sanitized.runes.length >
        PlayAuthorizedLocalExecutionPolicy.maxOutputScalars;
    final text = truncated
        ? String.fromCharCodes(
            sanitized.runes.take(
              PlayAuthorizedLocalExecutionPolicy.maxOutputScalars,
            ),
          )
        : sanitized;
    final digest = playAuthorizedLocalContentDigest(text);
    return PlayAuthorizedLocalExecutionOutput._(
      id: computeId(
        planId: planId,
        requestContentDigest: requestContentDigest,
        contentDigest: digest,
        scalarCount: text.runes.length,
        truncated: truncated,
      ),
      planId: planId,
      requestContentDigest: requestContentDigest,
      contentDigest: digest,
      scalarCount: text.runes.length,
      truncated: truncated,
      text: text,
      contentIsUntrustedModelOutput:
          PlayAuthorizedLocalExecutionPolicy.contentIsUntrustedModelOutput,
    );
  }

  const PlayAuthorizedLocalExecutionOutput._({
    required this.id,
    required this.planId,
    required this.requestContentDigest,
    required this.contentDigest,
    required this.scalarCount,
    required this.truncated,
    required this.text,
    required this.contentIsUntrustedModelOutput,
  });

  final String id;
  final String planId;
  final String requestContentDigest;
  final String contentDigest;
  final int scalarCount;
  final bool truncated;
  final String text;
  final bool contentIsUntrustedModelOutput;

  /// Canonical material for `paeo|<hex16>` (no output text).
  static String computeCanonicalMaterial({
    required String planId,
    required String requestContentDigest,
    required String contentDigest,
    required int scalarCount,
    required bool truncated,
  }) =>
      '$planId|$requestContentDigest|$contentDigest|$scalarCount|'
      '${truncated ? 1 : 0}|'
      '${PlayAuthorizedLocalExecutionPolicy.contentIsUntrustedModelOutput ? 1 : 0}';

  /// Stable `paeo|<hex16>` from canonical fields (FEATURE-025 recompute).
  static String computeId({
    required String planId,
    required String requestContentDigest,
    required String contentDigest,
    required int scalarCount,
    required bool truncated,
  }) =>
      'paeo|${playAuthorizedLocalStableDigest(computeCanonicalMaterial(
        planId: planId,
        requestContentDigest: requestContentDigest,
        contentDigest: contentDigest,
        scalarCount: scalarCount,
        truncated: truncated,
      ))}';

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'planId': planId,
    'requestContentDigest': requestContentDigest,
    'contentDigest': contentDigest,
    'scalarCount': scalarCount,
    'truncated': truncated,
    'contentIsUntrustedModelOutput': contentIsUntrustedModelOutput,
    'persistsOutput': PlayAuthorizedLocalExecutionPolicy.persistsOutput,
    // text omitted from maps
  };

  /// Strip NUL, collapse whitespace runs, trim.
  static String sanitizeModelOutput(String raw) {
    final noNul = raw.replaceAll('\u0000', '');
    final collapsed = noNul.replaceAll(RegExp(r'\s+'), ' ');
    return collapsed.trim();
  }
}
