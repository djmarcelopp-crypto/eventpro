import 'play_model_output_integrity_check.dart';
import 'play_model_output_integrity_policy.dart';
import 'play_model_output_integrity_stable_digest.dart';

/// FEATURE-025 — opaque expected/actual projection (keys only; no upstream IDs).
class PlayModelOutputIntegrityProjection {
  factory PlayModelOutputIntegrityProjection({
    required String messageKey,
    required String executionStatusName,
    required String expectedPlanKey,
    required String actualPlanKey,
    required String expectedRecordKey,
    required String actualRecordKey,
    required String expectedOutputKey,
    required String actualOutputKey,
    required String expectedRequestDigest,
    required String actualRequestDigest,
    required String declaredContentDigest,
    required String recomputedContentDigest,
    required int declaredScalarCount,
    required int recomputedScalarCount,
    required String expectedConsumedReceiptKey,
    required String actualConsumedReceiptKey,
    required bool expectedProviderInvoked,
    required bool actualProviderInvoked,
    required bool expectedConsentConsumed,
    required bool actualConsentConsumed,
    required bool expectedTimeout,
    required bool actualTimeout,
    required String expectedOutcomeKind,
    required String actualOutcomeKind,
    required int expectedPolicyVersion,
    required int actualPolicyVersion,
    required int expectedBudgetScalars,
    required int actualBudgetScalars,
    required bool sanitizedMatches,
    required bool containsForbiddenControls,
    required String recomputedOutputKey,
    required bool outputTruncated,
    required bool expectsRecord,
    required bool expectsOutput,
  }) {
    if (messageKey.isEmpty || !isPlayModelOutputIntegrityHex16(messageKey)) {
      throw ArgumentError.value(messageKey, 'messageKey', 'must be hex16');
    }
    for (final e in <(String, String)>[
      ('expectedPlanKey', expectedPlanKey),
      ('actualPlanKey', actualPlanKey),
      ('expectedRecordKey', expectedRecordKey),
      ('actualRecordKey', actualRecordKey),
      ('expectedOutputKey', expectedOutputKey),
      ('actualOutputKey', actualOutputKey),
      ('recomputedOutputKey', recomputedOutputKey),
      ('expectedRequestDigest', expectedRequestDigest),
      ('actualRequestDigest', actualRequestDigest),
      ('declaredContentDigest', declaredContentDigest),
      ('recomputedContentDigest', recomputedContentDigest),
      ('expectedConsumedReceiptKey', expectedConsumedReceiptKey),
      ('actualConsumedReceiptKey', actualConsumedReceiptKey),
    ]) {
      _requireHex16OrEmpty(e.$2, e.$1);
    }
    if (declaredScalarCount < 0 || recomputedScalarCount < 0) {
      throw ArgumentError('scalar counts must be non-negative');
    }
    if (expectedBudgetScalars < 0 || actualBudgetScalars < 0) {
      throw ArgumentError('budget scalars must be non-negative');
    }
    if (expectedPolicyVersion !=
            PlayModelOutputIntegrityPolicy.supportedPolicyVersion &&
        expectedPolicyVersion != 0) {
      throw ArgumentError(
        'unsupported expectedPolicyVersion: $expectedPolicyVersion',
      );
    }
    if (actualPolicyVersion !=
            PlayModelOutputIntegrityPolicy.supportedPolicyVersion &&
        actualPolicyVersion != 0) {
      throw ArgumentError(
        'unsupported actualPolicyVersion: $actualPolicyVersion',
      );
    }
    if (executionStatusName.isEmpty) {
      throw ArgumentError('executionStatusName must be non-empty');
    }

    return PlayModelOutputIntegrityProjection._(
      messageKey: messageKey,
      executionStatusName: executionStatusName,
      expectedPlanKey: expectedPlanKey,
      actualPlanKey: actualPlanKey,
      expectedRecordKey: expectedRecordKey,
      actualRecordKey: actualRecordKey,
      expectedOutputKey: expectedOutputKey,
      actualOutputKey: actualOutputKey,
      expectedRequestDigest: expectedRequestDigest,
      actualRequestDigest: actualRequestDigest,
      declaredContentDigest: declaredContentDigest,
      recomputedContentDigest: recomputedContentDigest,
      declaredScalarCount: declaredScalarCount,
      recomputedScalarCount: recomputedScalarCount,
      expectedConsumedReceiptKey: expectedConsumedReceiptKey,
      actualConsumedReceiptKey: actualConsumedReceiptKey,
      expectedProviderInvoked: expectedProviderInvoked,
      actualProviderInvoked: actualProviderInvoked,
      expectedConsentConsumed: expectedConsentConsumed,
      actualConsentConsumed: actualConsentConsumed,
      expectedTimeout: expectedTimeout,
      actualTimeout: actualTimeout,
      expectedOutcomeKind: expectedOutcomeKind,
      actualOutcomeKind: actualOutcomeKind,
      expectedPolicyVersion: expectedPolicyVersion,
      actualPolicyVersion: actualPolicyVersion,
      expectedBudgetScalars: expectedBudgetScalars,
      actualBudgetScalars: actualBudgetScalars,
      sanitizedMatches: sanitizedMatches,
      containsForbiddenControls: containsForbiddenControls,
      recomputedOutputKey: recomputedOutputKey,
      outputTruncated: outputTruncated,
      expectsRecord: expectsRecord,
      expectsOutput: expectsOutput,
    );
  }

  const PlayModelOutputIntegrityProjection._({
    required this.messageKey,
    required this.executionStatusName,
    required this.expectedPlanKey,
    required this.actualPlanKey,
    required this.expectedRecordKey,
    required this.actualRecordKey,
    required this.expectedOutputKey,
    required this.actualOutputKey,
    required this.expectedRequestDigest,
    required this.actualRequestDigest,
    required this.declaredContentDigest,
    required this.recomputedContentDigest,
    required this.declaredScalarCount,
    required this.recomputedScalarCount,
    required this.expectedConsumedReceiptKey,
    required this.actualConsumedReceiptKey,
    required this.expectedProviderInvoked,
    required this.actualProviderInvoked,
    required this.expectedConsentConsumed,
    required this.actualConsentConsumed,
    required this.expectedTimeout,
    required this.actualTimeout,
    required this.expectedOutcomeKind,
    required this.actualOutcomeKind,
    required this.expectedPolicyVersion,
    required this.actualPolicyVersion,
    required this.expectedBudgetScalars,
    required this.actualBudgetScalars,
    required this.sanitizedMatches,
    required this.containsForbiddenControls,
    required this.recomputedOutputKey,
    required this.outputTruncated,
    required this.expectsRecord,
    required this.expectsOutput,
  });

  final String messageKey;
  final String executionStatusName;
  final String expectedPlanKey;
  final String actualPlanKey;
  final String expectedRecordKey;
  final String actualRecordKey;
  final String expectedOutputKey;
  final String actualOutputKey;
  final String expectedRequestDigest;
  final String actualRequestDigest;
  final String declaredContentDigest;
  final String recomputedContentDigest;
  final int declaredScalarCount;
  final int recomputedScalarCount;
  final String expectedConsumedReceiptKey;
  final String actualConsumedReceiptKey;
  final bool expectedProviderInvoked;
  final bool actualProviderInvoked;
  final bool expectedConsentConsumed;
  final bool actualConsentConsumed;
  final bool expectedTimeout;
  final bool actualTimeout;
  final String expectedOutcomeKind;
  final String actualOutcomeKind;
  final int expectedPolicyVersion;
  final int actualPolicyVersion;
  final int expectedBudgetScalars;
  final int actualBudgetScalars;
  final bool sanitizedMatches;
  final bool containsForbiddenControls;
  final String recomputedOutputKey;
  final bool outputTruncated;
  final bool expectsRecord;
  final bool expectsOutput;

  static const List<String> forbiddenPublicFieldNames =
      PlayModelOutputIntegrityProjectionSentinel.forbiddenPublicFieldNames;

  Map<String, Object?> toDeterministicMap() => {
    'messageKey': messageKey,
    'executionStatusName': executionStatusName,
    'expectedPlanKey': expectedPlanKey,
    'actualPlanKey': actualPlanKey,
    'planKeyEqual': expectedPlanKey == actualPlanKey,
    'expectedRecordKey': expectedRecordKey,
    'actualRecordKey': actualRecordKey,
    'recordKeyEqual': expectedRecordKey == actualRecordKey,
    'expectedOutputKey': expectedOutputKey,
    'actualOutputKey': actualOutputKey,
    'outputKeyEqual': expectedOutputKey == actualOutputKey,
    'requestDigestEqual': expectedRequestDigest == actualRequestDigest,
    'contentDigestEqual': declaredContentDigest == recomputedContentDigest,
    'scalarCountEqual': declaredScalarCount == recomputedScalarCount,
    'declaredScalarCount': declaredScalarCount,
    'recomputedScalarCount': recomputedScalarCount,
    'receiptKeyEqual':
        expectedConsumedReceiptKey == actualConsumedReceiptKey,
    'providerInvokedEqual': expectedProviderInvoked == actualProviderInvoked,
    'consentConsumedEqual': expectedConsentConsumed == actualConsentConsumed,
    'timeoutEqual': expectedTimeout == actualTimeout,
    'outcomeKindEqual': expectedOutcomeKind == actualOutcomeKind,
    'policyVersionEqual': expectedPolicyVersion == actualPolicyVersion,
    'budgetScalarsEqual': expectedBudgetScalars == actualBudgetScalars,
    'sanitizedMatches': sanitizedMatches,
    'containsForbiddenControls': containsForbiddenControls,
    'recomputedOutputKeyEqual': recomputedOutputKey == actualOutputKey,
    'outputTruncated': outputTruncated,
    'expectsRecord': expectsRecord,
    'expectsOutput': expectsOutput,
    'policyVersion': PlayModelOutputIntegrityPolicy.policyVersion,
  };

  static void _requireHex16OrEmpty(String value, String name) {
    if (value.isEmpty) return;
    if (!isPlayModelOutputIntegrityHex16(value)) {
      throw ArgumentError.value(value, name, 'must be empty or hex16');
    }
  }
}
