import '../play_authorized_local_model_execution/play_authorized_local_model_execution.dart';
import 'play_model_output_integrity_input.dart';
import 'play_model_output_integrity_policy.dart';
import 'play_model_output_integrity_projection.dart';
import 'play_model_output_integrity_stable_digest.dart';

/// FEATURE-025 — sole domain component authorized to read Output.text.
class PlayModelOutputIntegrityProjectionAdapter {
  const PlayModelOutputIntegrityProjectionAdapter();

  PlayModelOutputIntegrityProjectionOutcome adapt({
    required String messageId,
    required PlayAuthorizedLocalExecutionResult execution,
    PlayModelOutputIntegrityExpectedContext? context,
  }) {
    try {
      if (context == null) {
        return const PlayModelOutputIntegrityProjectionUnavailable(
          reasonLabel: 'expectedContextMissing',
        );
      }
      return PlayModelOutputIntegrityProjectionAvailable(
        _build(
          messageId: messageId,
          execution: execution,
          context: context,
        ),
      );
    } catch (e) {
      return PlayModelOutputIntegrityProjectionUnavailable(
        reasonLabel: e.runtimeType.toString(),
      );
    }
  }

  PlayModelOutputIntegrityProjection _build({
    required String messageId,
    required PlayAuthorizedLocalExecutionResult execution,
    required PlayModelOutputIntegrityExpectedContext context,
  }) {
    final status = execution.status;
    final record = execution.record;
    final output = execution.output;

    final expectsOutput =
        status == PlayAuthorizedLocalExecutionStatus.completed;
    final expectsRecord =
        status == PlayAuthorizedLocalExecutionStatus.completed ||
        status == PlayAuthorizedLocalExecutionStatus.providerFailure ||
        status == PlayAuthorizedLocalExecutionStatus.timedOut;

    if (expectsOutput && (output == null || record == null)) {
      throw StateError('completed projection requires record+output');
    }
    if (expectsRecord &&
        status != PlayAuthorizedLocalExecutionStatus.completed &&
        record == null) {
      throw StateError('$status projection requires record');
    }

    final rawActualPlanId = record?.planId ?? output?.planId ?? '';
    final rawExpectedPlanId = context.planId.isNotEmpty
        ? context.planId
        : rawActualPlanId;
    final rawActualRecordId = record?.id ?? '';
    final rawActualOutputId = output?.id ?? '';
    final actualConsumedReceiptKey = record?.consumedReceiptKey ?? '';

    var rawExpectedRecordId = '';
    var rawExpectedOutputId = '';
    var expectedRequestDigest = '';
    var actualRequestDigest = '';
    var declaredContentDigest = '';
    var recomputedContentDigest = '';
    var declaredScalarCount = 0;
    var recomputedScalarCount = 0;
    var expectedConsumedReceiptKey = context.consumedReceiptKey ?? '';
    var rawRecomputedOutputId = '';
    var sanitizedMatches = true;
    var containsForbiddenControls = false;
    var outputTruncated = false;
    var expectedProviderInvoked = false;
    var expectedConsentConsumed = false;
    var expectedTimeout = false;
    var expectedOutcomeKind = '';

    switch (status) {
      case PlayAuthorizedLocalExecutionStatus.completed:
        final out = output!;
        expectedProviderInvoked = true;
        expectedConsentConsumed = true;
        expectedTimeout = false;
        expectedOutcomeKind =
            PlayAuthorizedLocalPortOutcomeKind.completed.name;
        expectedRequestDigest = context.requestContentDigest;
        actualRequestDigest = out.requestContentDigest;
        declaredContentDigest = out.contentDigest;
        declaredScalarCount = out.scalarCount;
        containsForbiddenControls = out.text.contains('\u0000');
        final sanitized =
            PlayAuthorizedLocalExecutionOutput.sanitizeModelOutput(out.text);
        final recomputeTruncated =
            sanitized.runes.length >
            PlayAuthorizedLocalExecutionPolicy.maxOutputScalars;
        final textForDigest = recomputeTruncated
            ? String.fromCharCodes(
                sanitized.runes.take(
                  PlayAuthorizedLocalExecutionPolicy.maxOutputScalars,
                ),
              )
            : sanitized;
        recomputedScalarCount = textForDigest.runes.length;
        recomputedContentDigest =
            playAuthorizedLocalContentDigest(textForDigest);
        sanitizedMatches =
            !containsForbiddenControls && out.text == textForDigest;
        outputTruncated = out.truncated;
        rawRecomputedOutputId = PlayAuthorizedLocalExecutionOutput.computeId(
          planId: rawExpectedPlanId,
          requestContentDigest: expectedRequestDigest,
          contentDigest: recomputedContentDigest,
          scalarCount: recomputedScalarCount,
          truncated: recomputeTruncated,
        );
        rawExpectedOutputId = rawRecomputedOutputId;
        expectedConsumedReceiptKey =
            context.consumedReceiptKey ?? actualConsumedReceiptKey;
        rawExpectedRecordId = PlayAuthorizedLocalExecutionRecord.computeId(
          planId: rawExpectedPlanId,
          messageId: context.messageId,
          requestContentDigest: expectedRequestDigest,
          promptScalarCount: context.promptScalarCount,
          outcomeKind: PlayAuthorizedLocalPortOutcomeKind.completed,
          consentConsumed: true,
          providerInvoked: true,
          timeout: false,
          consumedReceiptKey: expectedConsumedReceiptKey.isEmpty
              ? null
              : expectedConsumedReceiptKey,
          outputId: rawExpectedOutputId,
        );
      case PlayAuthorizedLocalExecutionStatus.providerFailure:
        expectedTimeout = false;
        expectedOutcomeKind =
            PlayAuthorizedLocalPortOutcomeKind.providerFailure.name;
        expectedProviderInvoked = record!.providerInvoked;
        expectedConsentConsumed = record.consentConsumed;
        expectedConsumedReceiptKey =
            context.consumedReceiptKey ?? actualConsumedReceiptKey;
        expectedRequestDigest = context.requestContentDigest;
        rawExpectedRecordId = PlayAuthorizedLocalExecutionRecord.computeId(
          planId: rawExpectedPlanId,
          messageId: context.messageId,
          requestContentDigest: expectedRequestDigest,
          promptScalarCount: context.promptScalarCount,
          outcomeKind: PlayAuthorizedLocalPortOutcomeKind.providerFailure,
          consentConsumed: expectedConsentConsumed,
          providerInvoked: expectedProviderInvoked,
          timeout: false,
          consumedReceiptKey: expectedConsentConsumed
              ? (expectedConsumedReceiptKey.isEmpty
                    ? null
                    : expectedConsumedReceiptKey)
              : null,
          outputId: null,
        );
      case PlayAuthorizedLocalExecutionStatus.timedOut:
        expectedProviderInvoked = true;
        expectedTimeout = true;
        expectedOutcomeKind =
            PlayAuthorizedLocalPortOutcomeKind.timedOut.name;
        expectedConsentConsumed = record!.consentConsumed;
        expectedConsumedReceiptKey =
            context.consumedReceiptKey ?? actualConsumedReceiptKey;
        expectedRequestDigest = context.requestContentDigest;
        rawExpectedRecordId = PlayAuthorizedLocalExecutionRecord.computeId(
          planId: rawExpectedPlanId,
          messageId: context.messageId,
          requestContentDigest: expectedRequestDigest,
          promptScalarCount: context.promptScalarCount,
          outcomeKind: PlayAuthorizedLocalPortOutcomeKind.timedOut,
          consentConsumed: expectedConsentConsumed,
          providerInvoked: true,
          timeout: true,
          consumedReceiptKey: expectedConsentConsumed
              ? (expectedConsumedReceiptKey.isEmpty
                    ? null
                    : expectedConsumedReceiptKey)
              : null,
          outputId: null,
        );
      default:
        // Pre-execução with context present is unusual; empty keys OK.
        break;
    }

    return PlayModelOutputIntegrityProjection(
      messageKey: playModelOutputIntegrityMessageKey(messageId),
      executionStatusName: status.name,
      expectedPlanKey: playModelOutputIntegrityPlanKey(rawExpectedPlanId),
      actualPlanKey: playModelOutputIntegrityPlanKey(rawActualPlanId),
      expectedRecordKey: playModelOutputIntegrityRecordKey(rawExpectedRecordId),
      actualRecordKey: playModelOutputIntegrityRecordKey(rawActualRecordId),
      expectedOutputKey: playModelOutputIntegrityOutputKey(rawExpectedOutputId),
      actualOutputKey: playModelOutputIntegrityOutputKey(rawActualOutputId),
      expectedRequestDigest: expectedRequestDigest,
      actualRequestDigest: actualRequestDigest,
      declaredContentDigest: declaredContentDigest,
      recomputedContentDigest: recomputedContentDigest,
      declaredScalarCount: declaredScalarCount,
      recomputedScalarCount: recomputedScalarCount,
      expectedConsumedReceiptKey: expectedConsumedReceiptKey,
      actualConsumedReceiptKey: actualConsumedReceiptKey,
      expectedProviderInvoked: expectedProviderInvoked,
      actualProviderInvoked: record?.providerInvoked ?? false,
      expectedConsentConsumed: expectedConsentConsumed,
      actualConsentConsumed: record?.consentConsumed ?? false,
      expectedTimeout: expectedTimeout,
      actualTimeout: record?.timeout ?? false,
      expectedOutcomeKind: expectedOutcomeKind,
      actualOutcomeKind: record?.outcomeKind.name ?? '',
      expectedPolicyVersion:
          PlayModelOutputIntegrityPolicy.supportedPolicyVersion,
      actualPolicyVersion: PlayModelOutputIntegrityPolicy.policyVersion,
      expectedBudgetScalars:
          PlayAuthorizedLocalExecutionPolicy.maxOutputScalars,
      actualBudgetScalars: PlayAuthorizedLocalExecutionPolicy.maxOutputScalars,
      sanitizedMatches: sanitizedMatches,
      containsForbiddenControls: containsForbiddenControls,
      recomputedOutputKey:
          playModelOutputIntegrityOutputKey(rawRecomputedOutputId),
      outputTruncated: outputTruncated,
      expectsRecord: expectsRecord,
      expectsOutput: expectsOutput,
    );
  }
}
