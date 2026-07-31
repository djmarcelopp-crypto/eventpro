import 'play_model_output_integrity_stable_digest.dart';
import 'play_model_output_integrity_types.dart';

/// FEATURE-025 — structural check (severity derived exclusively from checkCode).
///
/// Sentinel: no fields named text, content, prompt, rawText, replyText,
/// entityId, route, or receiptId.
class PlayModelOutputIntegrityCheck {
  factory PlayModelOutputIntegrityCheck({
    required PlayModelOutputIntegrityCheckCode checkCode,
    required String relatedArtifactKey,
    required String expectedDigest,
    required String actualDigest,
  }) {
    if (relatedArtifactKey.isNotEmpty &&
        !isPlayModelOutputIntegrityHex16(relatedArtifactKey)) {
      throw ArgumentError.value(
        relatedArtifactKey,
        'relatedArtifactKey',
        'must be empty or hex16',
      );
    }
    if (expectedDigest.isNotEmpty &&
        !isPlayModelOutputIntegrityHex16(expectedDigest)) {
      throw ArgumentError.value(
        expectedDigest,
        'expectedDigest',
        'must be empty or hex16',
      );
    }
    if (actualDigest.isNotEmpty &&
        !isPlayModelOutputIntegrityHex16(actualDigest)) {
      throw ArgumentError.value(
        actualDigest,
        'actualDigest',
        'must be empty or hex16',
      );
    }
    final severity = checkCode.derivedSeverity;
    final material =
        '${checkCode.name}|$relatedArtifactKey|$expectedDigest|$actualDigest|'
        '${severity.name}';
    return PlayModelOutputIntegrityCheck._(
      id: 'pmoc|${playModelOutputIntegrityStableDigest(material)}',
      checkCode: checkCode,
      severity: severity,
      relatedArtifactKey: relatedArtifactKey,
      expectedDigest: expectedDigest,
      actualDigest: actualDigest,
    );
  }

  const PlayModelOutputIntegrityCheck._({
    required this.id,
    required this.checkCode,
    required this.severity,
    required this.relatedArtifactKey,
    required this.expectedDigest,
    required this.actualDigest,
  });

  final String id;
  final PlayModelOutputIntegrityCheckCode checkCode;
  final PlayModelOutputIntegritySeverity severity;
  final String relatedArtifactKey;
  final String expectedDigest;
  final String actualDigest;

  String get dedupeKey =>
      '${checkCode.name}|$relatedArtifactKey|$expectedDigest|$actualDigest';

  static const List<String> forbiddenPublicFieldNames =
      PlayModelOutputIntegrityProjectionSentinel.forbiddenPublicFieldNames;

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'checkCode': checkCode.name,
    'severity': severity.name,
    'relatedArtifactKey': relatedArtifactKey,
    'expectedDigest': expectedDigest,
    'actualDigest': actualDigest,
    'digestsEqual': expectedDigest == actualDigest,
    'blocksPresentation': checkCode.blocksPresentation,
  };
}

/// Shared sentinel list (projection / input / review / check).
class PlayModelOutputIntegrityProjectionSentinel {
  static const List<String> forbiddenPublicFieldNames = [
    'text',
    'content',
    'prompt',
    'rawText',
    'replyText',
    'entityId',
    'route',
    'receiptId',
  ];
}
