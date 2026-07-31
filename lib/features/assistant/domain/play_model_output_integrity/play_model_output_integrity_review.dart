import 'play_model_output_integrity_check.dart';
import 'play_model_output_integrity_policy.dart';
import 'play_model_output_integrity_stable_digest.dart';
import 'play_model_output_integrity_types.dart';

/// FEATURE-025 — immutable review payload (opaque keys only).
class PlayModelOutputIntegrityReview {
  factory PlayModelOutputIntegrityReview({
    required String messageKey,
    required String correlationKey,
    required String planKey,
    required String recordKey,
    required String outputKey,
    required List<PlayModelOutputIntegrityCheck> checks,
  }) {
    if (messageKey.isEmpty || !isPlayModelOutputIntegrityHex16(messageKey)) {
      throw ArgumentError.value(messageKey, 'messageKey', 'must be hex16');
    }
    if (correlationKey.isNotEmpty &&
        !isPlayModelOutputIntegrityHex16(correlationKey)) {
      throw ArgumentError.value(
        correlationKey,
        'correlationKey',
        'must be empty or hex16',
      );
    }
    _requireHex16OrEmpty(planKey, 'planKey');
    _requireHex16OrEmpty(recordKey, 'recordKey');
    _requireHex16OrEmpty(outputKey, 'outputKey');

    final sorted = List<PlayModelOutputIntegrityCheck>.of(checks)
      ..sort(_compareChecks);
    final errorCount = sorted
        .where((c) => c.severity == PlayModelOutputIntegritySeverity.error)
        .length;
    final warningCount = sorted
        .where((c) => c.severity == PlayModelOutputIntegritySeverity.warning)
        .length;
    final orderedCheckIds = sorted.map((c) => c.id).toList(growable: false);
    final material =
        '$messageKey|$correlationKey|$planKey|$recordKey|$outputKey|'
        '${orderedCheckIds.join(',')}';

    return PlayModelOutputIntegrityReview._(
      id: 'pmor|${playModelOutputIntegrityStableDigest(material)}',
      messageKey: messageKey,
      correlationKey: correlationKey,
      planKey: planKey,
      recordKey: recordKey,
      outputKey: outputKey,
      checks: List.unmodifiable(sorted),
      errorCount: errorCount,
      warningCount: warningCount,
    );
  }

  const PlayModelOutputIntegrityReview._({
    required this.id,
    required this.messageKey,
    required this.correlationKey,
    required this.planKey,
    required this.recordKey,
    required this.outputKey,
    required this.checks,
    required this.errorCount,
    required this.warningCount,
  });

  final String id;
  final String messageKey;
  final String correlationKey;
  final String planKey;
  final String recordKey;
  final String outputKey;
  final List<PlayModelOutputIntegrityCheck> checks;
  final int errorCount;
  final int warningCount;

  static const List<String> forbiddenPublicFieldNames =
      PlayModelOutputIntegrityProjectionSentinel.forbiddenPublicFieldNames;

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'messageKey': messageKey,
    'hasCorrelation': correlationKey.isNotEmpty,
    'correlationKey': correlationKey,
    'planKey': planKey,
    'recordKey': recordKey,
    'outputKey': outputKey,
    'checkCount': checks.length,
    'errorCount': errorCount,
    'warningCount': warningCount,
    'orderedCheckIds': checks.map((c) => c.id).toList(growable: false),
    'checks': checks.map((c) => c.toDeterministicMap()).toList(growable: false),
    'policyVersion': PlayModelOutputIntegrityPolicy.policyVersion,
  };

  static int _compareChecks(
    PlayModelOutputIntegrityCheck a,
    PlayModelOutputIntegrityCheck b,
  ) {
    final code = a.checkCode.name.compareTo(b.checkCode.name);
    if (code != 0) return code;
    final rel = a.relatedArtifactKey.compareTo(b.relatedArtifactKey);
    if (rel != 0) return rel;
    final exp = a.expectedDigest.compareTo(b.expectedDigest);
    if (exp != 0) return exp;
    final act = a.actualDigest.compareTo(b.actualDigest);
    if (act != 0) return act;
    return a.id.compareTo(b.id);
  }

  static void _requireHex16OrEmpty(String value, String name) {
    if (value.isEmpty) return;
    if (!isPlayModelOutputIntegrityHex16(value)) {
      throw ArgumentError.value(value, name, 'must be empty or hex16');
    }
  }
}
