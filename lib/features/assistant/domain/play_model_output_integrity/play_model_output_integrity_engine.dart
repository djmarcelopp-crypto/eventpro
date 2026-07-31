import '../play_authorized_local_model_execution/play_authorized_local_model_execution.dart';
import 'play_model_output_integrity_check.dart';
import 'play_model_output_integrity_projection.dart';
import 'play_model_output_integrity_review.dart';
import 'play_model_output_integrity_stable_digest.dart';
import 'play_model_output_integrity_types.dart';

/// FEATURE-025 — pure structural comparison engine (no status from adapter).
class LocalPlayModelOutputIntegrityEngine {
  const LocalPlayModelOutputIntegrityEngine();

  /// Returns review + derived status for a valid projection.
  ({
    PlayModelOutputIntegrityStatus status,
    PlayModelOutputIntegrityReview review,
  })
  evaluate({
    required PlayModelOutputIntegrityProjection projection,
    required String correlationKey,
    required PlayAuthorizedLocalExecutionStatus executionStatus,
  }) {
    final byDedupe = <String, PlayModelOutputIntegrityCheck>{};

    void add(PlayModelOutputIntegrityCheck check) {
      byDedupe.putIfAbsent(check.dedupeKey, () => check);
    }

    _emitPresenceChecks(projection, add);
    if (executionStatus == PlayAuthorizedLocalExecutionStatus.completed) {
      _emitCompletedIdentityChecks(projection, add);
    } else {
      _emitNonCompletedCoherenceChecks(projection, add);
    }

    final review = PlayModelOutputIntegrityReview(
      messageKey: projection.messageKey,
      correlationKey: correlationKey,
      planKey: projection.actualPlanKey.isNotEmpty
          ? projection.actualPlanKey
          : projection.expectedPlanKey,
      recordKey: projection.actualRecordKey,
      outputKey: projection.actualOutputKey,
      checks: byDedupe.values.toList(),
    );

    final status = _statusFor(
      executionStatus: executionStatus,
      review: review,
    );
    return (status: status, review: review);
  }

  PlayModelOutputIntegrityStatus _statusFor({
    required PlayAuthorizedLocalExecutionStatus executionStatus,
    required PlayModelOutputIntegrityReview review,
  }) {
    if (review.errorCount > 0) {
      return PlayModelOutputIntegrityStatus.rejected;
    }
    if (executionStatus == PlayAuthorizedLocalExecutionStatus.completed) {
      if (review.warningCount > 0) {
        return PlayModelOutputIntegrityStatus.verifiedWithCaution;
      }
      return PlayModelOutputIntegrityStatus.verified;
    }
    return PlayModelOutputIntegrityStatus.notApplicable;
  }

  void _emitPresenceChecks(
    PlayModelOutputIntegrityProjection p,
    void Function(PlayModelOutputIntegrityCheck) add,
  ) {
    if (p.expectsRecord && p.actualRecordKey.isEmpty) {
      add(
        PlayModelOutputIntegrityCheck(
          checkCode: PlayModelOutputIntegrityCheckCode.missingRecord,
          relatedArtifactKey: '',
          expectedDigest: _idDigest(p.expectedRecordKey),
          actualDigest: '',
        ),
      );
    }
    if (!p.expectsRecord && p.actualRecordKey.isNotEmpty) {
      add(
        PlayModelOutputIntegrityCheck(
          checkCode: PlayModelOutputIntegrityCheckCode.unexpectedRecord,
          relatedArtifactKey: p.actualRecordKey,
          expectedDigest: '',
          actualDigest: _idDigest(p.actualRecordKey),
        ),
      );
    }
    if (p.expectsOutput && p.actualOutputKey.isEmpty) {
      add(
        PlayModelOutputIntegrityCheck(
          checkCode: PlayModelOutputIntegrityCheckCode.missingOutput,
          relatedArtifactKey: '',
          expectedDigest: _idDigest(p.expectedOutputKey),
          actualDigest: '',
        ),
      );
    }
    if (!p.expectsOutput && p.actualOutputKey.isNotEmpty) {
      add(
        PlayModelOutputIntegrityCheck(
          checkCode: PlayModelOutputIntegrityCheckCode.unexpectedOutput,
          relatedArtifactKey: p.actualOutputKey,
          expectedDigest: '',
          actualDigest: _idDigest(p.actualOutputKey),
        ),
      );
    }
  }

  void _emitCompletedIdentityChecks(
    PlayModelOutputIntegrityProjection p,
    void Function(PlayModelOutputIntegrityCheck) add,
  ) {
    _mismatchId(
      add,
      code: PlayModelOutputIntegrityCheckCode.planIdMismatch,
      expected: p.expectedPlanKey,
      actual: p.actualPlanKey,
    );
    _mismatchId(
      add,
      code: PlayModelOutputIntegrityCheckCode.recordIdMismatch,
      expected: p.expectedRecordKey,
      actual: p.actualRecordKey,
    );
    _mismatchId(
      add,
      code: PlayModelOutputIntegrityCheckCode.outputIdMismatch,
      expected: p.expectedOutputKey,
      actual: p.actualOutputKey,
    );
    _mismatchHex(
      add,
      code: PlayModelOutputIntegrityCheckCode.requestDigestMismatch,
      expected: p.expectedRequestDigest,
      actual: p.actualRequestDigest,
      artifact: p.actualOutputKey,
    );
    _mismatchHex(
      add,
      code: PlayModelOutputIntegrityCheckCode.contentDigestMismatch,
      expected: p.declaredContentDigest,
      actual: p.recomputedContentDigest,
      artifact: p.actualOutputKey,
    );
    if (p.declaredScalarCount != p.recomputedScalarCount) {
      add(
        PlayModelOutputIntegrityCheck(
          checkCode: PlayModelOutputIntegrityCheckCode.scalarCountMismatch,
          relatedArtifactKey: '',
          expectedDigest: playModelOutputIntegrityCountDigest(
            'scalar',
            p.declaredScalarCount,
          ),
          actualDigest: playModelOutputIntegrityCountDigest(
            'scalar',
            p.recomputedScalarCount,
          ),
        ),
      );
    }
    _mismatchHex(
      add,
      code: PlayModelOutputIntegrityCheckCode.consumedReceiptKeyMismatch,
      expected: p.expectedConsumedReceiptKey,
      actual: p.actualConsumedReceiptKey,
      artifact: '',
    );
    _mismatchFlag(
      add,
      code: PlayModelOutputIntegrityCheckCode.providerInvokedMismatch,
      name: 'providerInvoked',
      expected: p.expectedProviderInvoked,
      actual: p.actualProviderInvoked,
    );
    _mismatchFlag(
      add,
      code: PlayModelOutputIntegrityCheckCode.consentConsumedMismatch,
      name: 'consentConsumed',
      expected: p.expectedConsentConsumed,
      actual: p.actualConsentConsumed,
    );
    _mismatchFlag(
      add,
      code: PlayModelOutputIntegrityCheckCode.timeoutMismatch,
      name: 'timeout',
      expected: p.expectedTimeout,
      actual: p.actualTimeout,
    );
    if (p.expectedOutcomeKind != p.actualOutcomeKind) {
      add(
        PlayModelOutputIntegrityCheck(
          checkCode: PlayModelOutputIntegrityCheckCode.outcomeKindMismatch,
          relatedArtifactKey: '',
          expectedDigest: playModelOutputIntegrityEnumDigest(
            'outcomeKind',
            p.expectedOutcomeKind,
          ),
          actualDigest: playModelOutputIntegrityEnumDigest(
            'outcomeKind',
            p.actualOutcomeKind,
          ),
        ),
      );
    }
    if (p.expectedPolicyVersion != p.actualPolicyVersion) {
      add(
        PlayModelOutputIntegrityCheck(
          checkCode: PlayModelOutputIntegrityCheckCode.policyVersionMismatch,
          relatedArtifactKey: '',
          expectedDigest: playModelOutputIntegrityCountDigest(
            'policy',
            p.expectedPolicyVersion,
          ),
          actualDigest: playModelOutputIntegrityCountDigest(
            'policy',
            p.actualPolicyVersion,
          ),
        ),
      );
    }
    if (p.expectedBudgetScalars != p.actualBudgetScalars) {
      add(
        PlayModelOutputIntegrityCheck(
          checkCode: PlayModelOutputIntegrityCheckCode.budgetScalarsMismatch,
          relatedArtifactKey: '',
          expectedDigest: playModelOutputIntegrityCountDigest(
            'budget',
            p.expectedBudgetScalars,
          ),
          actualDigest: playModelOutputIntegrityCountDigest(
            'budget',
            p.actualBudgetScalars,
          ),
        ),
      );
    }
    if (!p.sanitizedMatches) {
      add(
        PlayModelOutputIntegrityCheck(
          checkCode: PlayModelOutputIntegrityCheckCode.sanitizedMismatch,
          relatedArtifactKey: p.recomputedContentDigest.isEmpty
              ? ''
              : p.recomputedContentDigest,
          expectedDigest: p.declaredContentDigest,
          actualDigest: p.recomputedContentDigest,
        ),
      );
    }
    if (p.containsForbiddenControls) {
      add(
        PlayModelOutputIntegrityCheck(
          checkCode: PlayModelOutputIntegrityCheckCode.forbiddenControls,
          relatedArtifactKey: p.recomputedContentDigest.isEmpty
              ? ''
              : p.recomputedContentDigest,
          expectedDigest: '',
          actualDigest: p.recomputedContentDigest,
        ),
      );
    }
    if (p.recomputedOutputKey.isNotEmpty &&
        p.actualOutputKey.isNotEmpty &&
        p.recomputedOutputKey != p.actualOutputKey) {
      add(
        PlayModelOutputIntegrityCheck(
          checkCode: PlayModelOutputIntegrityCheckCode.recomputedOutputIdMismatch,
          relatedArtifactKey: p.actualOutputKey,
          expectedDigest: _idDigest(p.recomputedOutputKey),
          actualDigest: _idDigest(p.actualOutputKey),
        ),
      );
    }
    if (p.outputTruncated) {
      add(
        PlayModelOutputIntegrityCheck(
          checkCode: PlayModelOutputIntegrityCheckCode.outputTruncated,
          relatedArtifactKey: p.actualOutputKey.isEmpty
              ? ''
              : p.actualOutputKey,
          expectedDigest: playModelOutputIntegrityFlagDigest('truncated', false),
          actualDigest: playModelOutputIntegrityFlagDigest('truncated', true),
        ),
      );
    }
  }

  void _emitNonCompletedCoherenceChecks(
    PlayModelOutputIntegrityProjection p,
    void Function(PlayModelOutputIntegrityCheck) add,
  ) {
    // Coherent failures/timeouts: presence checks only (above).
    // If record present and expectsRecord, optionally verify flag coherence.
    if (!p.expectsRecord) return;
    if (p.actualRecordKey.isEmpty) return;
    _mismatchFlag(
      add,
      code: PlayModelOutputIntegrityCheckCode.timeoutMismatch,
      name: 'timeout',
      expected: p.expectedTimeout,
      actual: p.actualTimeout,
    );
    _mismatchFlag(
      add,
      code: PlayModelOutputIntegrityCheckCode.providerInvokedMismatch,
      name: 'providerInvoked',
      expected: p.expectedProviderInvoked,
      actual: p.actualProviderInvoked,
    );
    if (p.expectedOutcomeKind != p.actualOutcomeKind) {
      add(
        PlayModelOutputIntegrityCheck(
          checkCode: PlayModelOutputIntegrityCheckCode.outcomeKindMismatch,
          relatedArtifactKey: '',
          expectedDigest: playModelOutputIntegrityEnumDigest(
            'outcomeKind',
            p.expectedOutcomeKind,
          ),
          actualDigest: playModelOutputIntegrityEnumDigest(
            'outcomeKind',
            p.actualOutcomeKind,
          ),
        ),
      );
    }
  }

  void _mismatchId(
    void Function(PlayModelOutputIntegrityCheck) add, {
    required PlayModelOutputIntegrityCheckCode code,
    required String expected,
    required String actual,
  }) {
    if (expected == actual) return;
    if (expected.isEmpty && actual.isEmpty) return;
    add(
      PlayModelOutputIntegrityCheck(
        checkCode: code,
        relatedArtifactKey: actual.isEmpty
            ? (expected.isEmpty
                  ? ''
                  : expected)
            : actual,
        expectedDigest: _idDigest(expected),
        actualDigest: _idDigest(actual),
      ),
    );
  }

  void _mismatchHex(
    void Function(PlayModelOutputIntegrityCheck) add, {
    required PlayModelOutputIntegrityCheckCode code,
    required String expected,
    required String actual,
    required String artifact,
  }) {
    if (expected == actual) return;
    add(
      PlayModelOutputIntegrityCheck(
        checkCode: code,
        relatedArtifactKey: artifact.isEmpty
            ? ''
            : artifact,
        expectedDigest: expected,
        actualDigest: actual,
      ),
    );
  }

  void _mismatchFlag(
    void Function(PlayModelOutputIntegrityCheck) add, {
    required PlayModelOutputIntegrityCheckCode code,
    required String name,
    required bool expected,
    required bool actual,
  }) {
    if (expected == actual) return;
    add(
      PlayModelOutputIntegrityCheck(
        checkCode: code,
        relatedArtifactKey: '',
        expectedDigest: playModelOutputIntegrityFlagDigest(name, expected),
        actualDigest: playModelOutputIntegrityFlagDigest(name, actual),
      ),
    );
  }

  String _idDigest(String id) {
    if (id.isEmpty) return '';
    return playModelOutputIntegrityValueDigest('id|$id');
  }
}
