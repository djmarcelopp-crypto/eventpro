// FEATURE-025 R2 test accounting (honest):
// physical_tests=35
// behavioral_unique=28
// parameterized_metamorphic=0
// Inflation series forbidden.

import 'dart:async';

import 'package:eventpro/features/assistant/domain/play_ai_disclosure_consent/play_ai_disclosure_consent.dart';
import 'package:eventpro/features/assistant/domain/play_authorized_local_model_execution/play_authorized_local_model_execution.dart';
import 'package:eventpro/features/assistant/domain/play_follow_up_continuity/play_follow_up_continuity.dart';
import 'package:eventpro/features/assistant/domain/play_grounded_context_pack/play_grounded_context_pack.dart';
import 'package:eventpro/features/assistant/domain/play_model_output_integrity/play_model_output_integrity.dart';
import 'package:eventpro/features/assistant/models/assistant_intent_type.dart';
import 'package:eventpro/features/assistant/presentation/play/play_conversation_controller.dart';
import 'package:eventpro/features/assistant/presentation/play/play_conversation_types.dart';
import 'package:eventpro/features/assistant/presentation/play/play_local_pipeline.dart';
import 'package:eventpro/features/assistant/presentation/play/play_view_models.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:eventpro/features/assistant/services/local_mock_play_authorized_execution_adapter.dart';
import 'package:flutter_test/flutter_test.dart';

PlayAuthorizedLocalExecutionObservation _empty024Obs() =>
    const PlayAuthorizedLocalExecutionObservation(
      localExecutionAttempts: 0,
      providerHealthChecks: 0,
      providerInvocations: 0,
      localExecutionConsentsConsumed: 0,
      localExecutionsCompleted: 0,
      localExecutionProviderFailures: 0,
      localExecutionTimeouts: 0,
      localExecutionStaleDiscarded: 0,
      localExecutionDoubleClicksBlocked: 0,
      localExecutionFallbacks: 0,
      localExecutionPromptBudgetExceeded: 0,
      localExecutionRequestBuildFailures: 0,
      localExecutionProviderUnavailable: 0,
      localExecutionDestinationUnsupported: 0,
    );

String _planId(String seed) =>
    'paep|${playAuthorizedLocalStableDigest('plan|$seed')}';

({
  PlayAuthorizedLocalExecutionResult result,
  PlayModelOutputIntegrityExpectedContext context,
  String messageId,
  String receiptKey,
})
_completedFixture({String seed = 'ok', String text = 'hello mock output'}) {
  final messageId = 'msg-$seed';
  final planId = _planId(seed);
  final requestDigest = playAuthorizedLocalStableDigest('req|$seed');
  final receiptKey = playAuthorizedLocalStableDigest('receipt|$seed');
  final output = PlayAuthorizedLocalExecutionOutput(
    rawContent: text,
    planId: planId,
    requestContentDigest: requestDigest,
  );
  final record = PlayAuthorizedLocalExecutionRecord(
    planId: planId,
    messageId: messageId,
    requestContentDigest: requestDigest,
    promptScalarCount: 12,
    outcomeKind: PlayAuthorizedLocalPortOutcomeKind.completed,
    consentConsumed: true,
    providerInvoked: true,
    timeout: false,
    consumedReceiptKey: receiptKey,
    outputId: output.id,
  );
  final result = PlayAuthorizedLocalExecutionResult(
    status: PlayAuthorizedLocalExecutionStatus.completed,
    record: record,
    output: output,
    observation: _empty024Obs(),
  );
  final context = PlayModelOutputIntegrityExpectedContext(
    planId: planId,
    messageId: messageId,
    requestContentDigest: requestDigest,
    promptScalarCount: 12,
    consumedReceiptKey: receiptKey,
  );
  return (
    result: result,
    context: context,
    messageId: messageId,
    receiptKey: receiptKey,
  );
}

({
  PlayAuthorizedLocalExecutionResult result,
  PlayModelOutputIntegrityExpectedContext context,
})
_providerFailureFixture({String seed = 'pf'}) {
  final messageId = 'msg-$seed';
  final planId = _planId(seed);
  final requestDigest = playAuthorizedLocalStableDigest('req|$seed');
  final receiptKey = playAuthorizedLocalStableDigest('receipt|$seed');
  final record = PlayAuthorizedLocalExecutionRecord(
    planId: planId,
    messageId: messageId,
    requestContentDigest: requestDigest,
    promptScalarCount: 12,
    outcomeKind: PlayAuthorizedLocalPortOutcomeKind.providerFailure,
    consentConsumed: true,
    providerInvoked: false,
    timeout: false,
    consumedReceiptKey: receiptKey,
  );
  return (
    result: PlayAuthorizedLocalExecutionResult(
      status: PlayAuthorizedLocalExecutionStatus.providerFailure,
      record: record,
      observation: _empty024Obs(),
    ),
    context: PlayModelOutputIntegrityExpectedContext(
      planId: planId,
      messageId: messageId,
      requestContentDigest: requestDigest,
      promptScalarCount: 12,
      consumedReceiptKey: receiptKey,
    ),
  );
}

({
  PlayAuthorizedLocalExecutionResult result,
  PlayModelOutputIntegrityExpectedContext context,
})
_timedOutFixture({String seed = 'to'}) {
  final messageId = 'msg-$seed';
  final planId = _planId(seed);
  final requestDigest = playAuthorizedLocalStableDigest('req|$seed');
  final receiptKey = playAuthorizedLocalStableDigest('receipt|$seed');
  final record = PlayAuthorizedLocalExecutionRecord(
    planId: planId,
    messageId: messageId,
    requestContentDigest: requestDigest,
    promptScalarCount: 12,
    outcomeKind: PlayAuthorizedLocalPortOutcomeKind.timedOut,
    consentConsumed: true,
    providerInvoked: true,
    timeout: true,
    consumedReceiptKey: receiptKey,
  );
  return (
    result: PlayAuthorizedLocalExecutionResult(
      status: PlayAuthorizedLocalExecutionStatus.timedOut,
      record: record,
      observation: _empty024Obs(),
    ),
    context: PlayModelOutputIntegrityExpectedContext(
      planId: planId,
      messageId: messageId,
      requestContentDigest: requestDigest,
      promptScalarCount: 12,
      consumedReceiptKey: receiptKey,
    ),
  );
}

void main() {
  group('FEATURE-025 domain', () {
    test('001 severity derived from checkCode only', () {
      final warning = PlayModelOutputIntegrityCheck(
        checkCode: PlayModelOutputIntegrityCheckCode.outputTruncated,
        relatedArtifactKey: '',
        expectedDigest: playModelOutputIntegrityFlagDigest('truncated', false),
        actualDigest: playModelOutputIntegrityFlagDigest('truncated', true),
      );
      final error = PlayModelOutputIntegrityCheck(
        checkCode: PlayModelOutputIntegrityCheckCode.planIdMismatch,
        relatedArtifactKey: playModelOutputIntegrityOutputKey(
          'paep|aaaaaaaaaaaaaaaa',
        ),
        expectedDigest: playModelOutputIntegrityValueDigest('id|a'),
        actualDigest: playModelOutputIntegrityValueDigest('id|b'),
      );
      expect(warning.severity, PlayModelOutputIntegritySeverity.warning);
      expect(error.severity, PlayModelOutputIntegritySeverity.error);
    });

    test('002 sentinel forbids text/content/prompt fields', () {
      const forbidden =
          PlayModelOutputIntegrityProjectionSentinel.forbiddenPublicFieldNames;
      expect(forbidden, containsAll(['text', 'content', 'prompt', 'rawText']));
      expect(
        PlayModelOutputIntegrityProjection.forbiddenPublicFieldNames,
        forbidden,
      );
      expect(
        PlayModelOutputIntegrityCheck.forbiddenPublicFieldNames,
        forbidden,
      );
      expect(
        PlayModelOutputIntegrityReview.forbiddenPublicFieldNames,
        forbidden,
      );
    });

    test('003 relatedArtifactKey rejects prefixed IDs', () {
      expect(
        () => PlayModelOutputIntegrityCheck(
          checkCode: PlayModelOutputIntegrityCheckCode.outputIdMismatch,
          relatedArtifactKey: 'paeo|aaaaaaaaaaaaaaaa',
          expectedDigest: '',
          actualDigest: '',
        ),
        throwsArgumentError,
      );
    });

    test('004 expectedDigest must be hex16 or empty', () {
      expect(
        () => PlayModelOutputIntegrityCheck(
          checkCode: PlayModelOutputIntegrityCheckCode.planIdMismatch,
          relatedArtifactKey: '',
          expectedDigest: 'not-hex',
          actualDigest: '',
        ),
        throwsArgumentError,
      );
    });

    test('005 completed verified keeps output and allows display', () {
      final fx = _completedFixture();
      final adapter = const PlayModelOutputIntegrityProjectionAdapter();
      final outcome = adapter.adapt(
        messageId: fx.messageId,
        execution: fx.result,
        context: fx.context,
      );
      expect(outcome, isA<PlayModelOutputIntegrityProjectionAvailable>());
      final facade = LocalPlayModelOutputIntegrityFacade(
        canPlayModelOutputIntegrity: true,
      );
      final reviewed = facade.review(
        PlayModelOutputIntegrityInput(
          messageKey: playModelOutputIntegrityMessageKey(fx.messageId),
          correlationKey: playModelOutputIntegrityCorrelationKey('corr-1'),
          executionStatus: fx.result.status,
          hasRecord: true,
          hasOutput: true,
          projectionOutcome: outcome,
        ),
      );
      expect(reviewed.status, PlayModelOutputIntegrityStatus.verified);
      expect(reviewed.review, isNotNull);
      expect(reviewed.review!.errorCount, 0);
      expect(reviewed.review!.warningCount, 0);
      expect(fx.result.output, isNotNull);

      final presentation = PlayModelOutputPresentationViewModel.fromResults(
        execution024: fx.result,
        integrity025: reviewed,
        integrityCapEnabled: true,
      );
      expect(presentation.displayAllowed, isTrue);
      expect(presentation.displayText, fx.result.output!.text);
    });

    test('006 A/B identical inputs yield identical review id', () {
      final fx = _completedFixture(seed: 'ab');
      final adapter = const PlayModelOutputIntegrityProjectionAdapter();
      final facade = LocalPlayModelOutputIntegrityFacade(
        canPlayModelOutputIntegrity: true,
      );
      PlayModelOutputIntegrityResult once() {
        final outcome = adapter.adapt(
          messageId: fx.messageId,
          execution: fx.result,
          context: fx.context,
        );
        return facade.review(
          PlayModelOutputIntegrityInput(
            messageKey: playModelOutputIntegrityMessageKey(fx.messageId),
            correlationKey: playModelOutputIntegrityCorrelationKey('corr-ab'),
            executionStatus: fx.result.status,
            hasRecord: true,
            hasOutput: true,
            projectionOutcome: outcome,
          ),
        );
      }

      final a = once();
      final b = once();
      expect(a.review!.id, b.review!.id);
      expect(a.status, b.status);
    });

    test('007 correlationId raw absent from maps; correlationKey present', () {
      final fx = _completedFixture(seed: 'corr');
      final adapter = const PlayModelOutputIntegrityProjectionAdapter();
      final facade = LocalPlayModelOutputIntegrityFacade(
        canPlayModelOutputIntegrity: true,
      );
      final reviewed = facade.review(
        PlayModelOutputIntegrityInput(
          messageKey: playModelOutputIntegrityMessageKey(fx.messageId),
          correlationKey: playModelOutputIntegrityCorrelationKey(
            'raw-correlation-secret',
          ),
          executionStatus: fx.result.status,
          hasRecord: true,
          hasOutput: true,
          projectionOutcome: adapter.adapt(
            messageId: fx.messageId,
            execution: fx.result,
            context: fx.context,
          ),
        ),
      );
      final map = reviewed.toDeterministicMap();
      final encoded = map.toString();
      expect(encoded.contains('raw-correlation-secret'), isFalse);
      expect(reviewed.review!.correlationKey, isNotEmpty);
      expect(reviewed.review!.toDeterministicMap()['hasCorrelation'], isTrue);
      expect(
        reviewed.review!.toDeterministicMap().containsKey('correlationId'),
        isFalse,
      );
    });

    test(
      '008 projection unavailable → prerequisitesUnavailable via facade 1×',
      () {
        final facade = LocalPlayModelOutputIntegrityFacade(
          canPlayModelOutputIntegrity: true,
        );
        final reviewed = facade.review(
          PlayModelOutputIntegrityInput(
            messageKey: playModelOutputIntegrityMessageKey('m1'),
            executionStatus: PlayAuthorizedLocalExecutionStatus.completed,
            hasOutput: true,
            hasRecord: true,
            projectionOutcome: PlayModelOutputIntegrityProjectionUnavailable(
              reasonLabel: 'StateError',
            ),
          ),
        );
        expect(
          reviewed.status,
          PlayModelOutputIntegrityStatus.prerequisitesUnavailable,
        );
        expect(reviewed.review, isNull);
        expect(reviewed.observation.outputIntegrityPrerequisitesUnavailable, 1);
        expect(reviewed.observation.outputIntegrityReviewsCompleted, 0);
      },
    );

    test('009 adapter exception normalized as projection unavailable', () {
      final adapter = const PlayModelOutputIntegrityProjectionAdapter();
      final completed = PlayAuthorizedLocalExecutionResult(
        status: PlayAuthorizedLocalExecutionStatus.completed,
        record: PlayAuthorizedLocalExecutionRecord(
          planId: _planId('x'),
          messageId: 'm',
          requestContentDigest: playAuthorizedLocalStableDigest('r'),
          promptScalarCount: 1,
          outcomeKind: PlayAuthorizedLocalPortOutcomeKind.completed,
          consentConsumed: true,
          providerInvoked: true,
          timeout: false,
          consumedReceiptKey: playAuthorizedLocalStableDigest('k'),
          outputId: PlayAuthorizedLocalExecutionOutput(
            rawContent: 't',
            planId: _planId('x'),
            requestContentDigest: playAuthorizedLocalStableDigest('r'),
          ).id,
        ),
        output: PlayAuthorizedLocalExecutionOutput(
          rawContent: 't',
          planId: _planId('x'),
          requestContentDigest: playAuthorizedLocalStableDigest('r'),
        ),
        observation: _empty024Obs(),
      );
      // Missing context for completed → unavailable (not status decision).
      final outcome = adapter.adapt(messageId: 'm', execution: completed);
      expect(outcome, isA<PlayModelOutputIntegrityProjectionUnavailable>());
    });

    test('010 adapter does not decide status — engine/facade does', () {
      final fx = _completedFixture(seed: 'eng');
      final adapter = const PlayModelOutputIntegrityProjectionAdapter();
      final outcome = adapter.adapt(
        messageId: fx.messageId,
        execution: fx.result,
        context: fx.context,
      );
      expect(outcome, isA<PlayModelOutputIntegrityProjectionAvailable>());
      // Adapter only returns projection facts; no status field on outcome.
      expect(outcome.runtimeType.toString(), isNot(contains('Verified')));
    });

    test('011 expected/actual divergence → rejected with ≥1 error', () {
      final fx = _completedFixture(seed: 'div');
      final adapter = const PlayModelOutputIntegrityProjectionAdapter();
      final available =
          adapter.adapt(
                messageId: fx.messageId,
                execution: fx.result,
                context: fx.context,
              )
              as PlayModelOutputIntegrityProjectionAvailable;
      final p = available.projection;
      final tampered = PlayModelOutputIntegrityProjection(
        messageKey: p.messageKey,
        executionStatusName: p.executionStatusName,
        expectedPlanKey: p.expectedPlanKey,
        actualPlanKey: playModelOutputIntegrityPlanKey(_planId('other')),
        expectedRecordKey: p.expectedRecordKey,
        actualRecordKey: p.actualRecordKey,
        expectedOutputKey: p.expectedOutputKey,
        actualOutputKey: p.actualOutputKey,
        expectedRequestDigest: p.expectedRequestDigest,
        actualRequestDigest: p.actualRequestDigest,
        declaredContentDigest: p.declaredContentDigest,
        recomputedContentDigest: p.recomputedContentDigest,
        declaredScalarCount: p.declaredScalarCount,
        recomputedScalarCount: p.recomputedScalarCount,
        expectedConsumedReceiptKey: p.expectedConsumedReceiptKey,
        actualConsumedReceiptKey: p.actualConsumedReceiptKey,
        expectedProviderInvoked: p.expectedProviderInvoked,
        actualProviderInvoked: p.actualProviderInvoked,
        expectedConsentConsumed: p.expectedConsentConsumed,
        actualConsentConsumed: p.actualConsentConsumed,
        expectedTimeout: p.expectedTimeout,
        actualTimeout: p.actualTimeout,
        expectedOutcomeKind: p.expectedOutcomeKind,
        actualOutcomeKind: p.actualOutcomeKind,
        expectedPolicyVersion: p.expectedPolicyVersion,
        actualPolicyVersion: p.actualPolicyVersion,
        expectedBudgetScalars: p.expectedBudgetScalars,
        actualBudgetScalars: p.actualBudgetScalars,
        sanitizedMatches: p.sanitizedMatches,
        containsForbiddenControls: p.containsForbiddenControls,
        recomputedOutputKey: p.recomputedOutputKey,
        outputTruncated: p.outputTruncated,
        expectsRecord: p.expectsRecord,
        expectsOutput: p.expectsOutput,
      );
      final facade = LocalPlayModelOutputIntegrityFacade(
        canPlayModelOutputIntegrity: true,
      );
      final reviewed = facade.review(
        PlayModelOutputIntegrityInput(
          messageKey: playModelOutputIntegrityMessageKey(fx.messageId),
          executionStatus: fx.result.status,
          hasRecord: true,
          hasOutput: true,
          projectionOutcome: PlayModelOutputIntegrityProjectionAvailable(
            tampered,
          ),
        ),
      );
      expect(reviewed.status, PlayModelOutputIntegrityStatus.rejected);
      expect(reviewed.review, isNotNull);
      expect(reviewed.review!.errorCount, greaterThanOrEqualTo(1));
      expect(fx.result.output, isNotNull); // 024 preserved
      final presentation = PlayModelOutputPresentationViewModel.fromResults(
        execution024: fx.result,
        integrity025: reviewed,
        integrityCapEnabled: true,
      );
      expect(presentation.displayText, isNull);
      expect(presentation.displayAllowed, isFalse);
    });

    test(
      '012 two same-code checks with distinct artifacts do not collapse',
      () {
        final a = PlayModelOutputIntegrityCheck(
          checkCode: PlayModelOutputIntegrityCheckCode.outputIdMismatch,
          relatedArtifactKey: playModelOutputIntegrityOutputKey(
            'paeo|aaaaaaaaaaaaaaaa',
          ),
          expectedDigest: playModelOutputIntegrityValueDigest('id|1'),
          actualDigest: playModelOutputIntegrityValueDigest('id|2'),
        );
        final b = PlayModelOutputIntegrityCheck(
          checkCode: PlayModelOutputIntegrityCheckCode.outputIdMismatch,
          relatedArtifactKey: playModelOutputIntegrityOutputKey(
            'paeo|bbbbbbbbbbbbbbbb',
          ),
          expectedDigest: playModelOutputIntegrityValueDigest('id|3'),
          actualDigest: playModelOutputIntegrityValueDigest('id|4'),
        );
        expect(a.dedupeKey, isNot(b.dedupeKey));
        final review = PlayModelOutputIntegrityReview(
          messageKey: playModelOutputIntegrityMessageKey('m'),
          correlationKey: '',
          planKey: '',
          recordKey: '',
          outputKey: '',
          checks: [a, b],
        );
        expect(review.checks.length, 2);
      },
    );

    test('013 providerFailure coherent → notApplicable', () {
      final fx = _providerFailureFixture();
      final facade = LocalPlayModelOutputIntegrityFacade(
        canPlayModelOutputIntegrity: true,
      );
      final reviewed = facade.review(
        PlayModelOutputIntegrityInput(
          messageKey: playModelOutputIntegrityMessageKey(fx.context.messageId),
          executionStatus: fx.result.status,
          hasRecord: true,
          hasOutput: false,
          projectionOutcome: const PlayModelOutputIntegrityProjectionAdapter()
              .adapt(
                messageId: fx.context.messageId,
                execution: fx.result,
                context: fx.context,
              ),
        ),
      );
      expect(reviewed.status, PlayModelOutputIntegrityStatus.notApplicable);
      expect(reviewed.review, isNotNull);
      expect(reviewed.review!.errorCount, 0);
      final presentation = PlayModelOutputPresentationViewModel.fromResults(
        execution024: fx.result,
        integrity025: reviewed,
        integrityCapEnabled: true,
      );
      expect(presentation.displayText, isNull);
    });

    test('014 timedOut coherent → notApplicable', () {
      final fx = _timedOutFixture();
      final facade = LocalPlayModelOutputIntegrityFacade(
        canPlayModelOutputIntegrity: true,
      );
      final reviewed = facade.review(
        PlayModelOutputIntegrityInput(
          messageKey: playModelOutputIntegrityMessageKey(fx.context.messageId),
          executionStatus: fx.result.status,
          hasRecord: true,
          hasOutput: false,
          projectionOutcome: const PlayModelOutputIntegrityProjectionAdapter()
              .adapt(
                messageId: fx.context.messageId,
                execution: fx.result,
                context: fx.context,
              ),
        ),
      );
      expect(reviewed.status, PlayModelOutputIntegrityStatus.notApplicable);
    });

    test('015 unexpected output on non-completed projection → rejected', () {
      final fx = _providerFailureFixture(seed: 'uo');
      final available =
          const PlayModelOutputIntegrityProjectionAdapter().adapt(
                messageId: fx.context.messageId,
                execution: fx.result,
                context: fx.context,
              )
              as PlayModelOutputIntegrityProjectionAvailable;
      final p = available.projection;
      final withOutput = PlayModelOutputIntegrityProjection(
        messageKey: p.messageKey,
        executionStatusName: p.executionStatusName,
        expectedPlanKey: p.expectedPlanKey,
        actualPlanKey: p.actualPlanKey,
        expectedRecordKey: p.expectedRecordKey,
        actualRecordKey: p.actualRecordKey,
        expectedOutputKey: '',
        actualOutputKey: playModelOutputIntegrityOutputKey(
          'paeo|${playAuthorizedLocalStableDigest('unexpected')}',
        ),
        expectedRequestDigest: p.expectedRequestDigest,
        actualRequestDigest: p.actualRequestDigest,
        declaredContentDigest: p.declaredContentDigest,
        recomputedContentDigest: p.recomputedContentDigest,
        declaredScalarCount: p.declaredScalarCount,
        recomputedScalarCount: p.recomputedScalarCount,
        expectedConsumedReceiptKey: p.expectedConsumedReceiptKey,
        actualConsumedReceiptKey: p.actualConsumedReceiptKey,
        expectedProviderInvoked: p.expectedProviderInvoked,
        actualProviderInvoked: p.actualProviderInvoked,
        expectedConsentConsumed: p.expectedConsentConsumed,
        actualConsentConsumed: p.actualConsentConsumed,
        expectedTimeout: p.expectedTimeout,
        actualTimeout: p.actualTimeout,
        expectedOutcomeKind: p.expectedOutcomeKind,
        actualOutcomeKind: p.actualOutcomeKind,
        expectedPolicyVersion: p.expectedPolicyVersion,
        actualPolicyVersion: p.actualPolicyVersion,
        expectedBudgetScalars: p.expectedBudgetScalars,
        actualBudgetScalars: p.actualBudgetScalars,
        sanitizedMatches: true,
        containsForbiddenControls: false,
        recomputedOutputKey: '',
        outputTruncated: false,
        expectsRecord: true,
        expectsOutput: false,
      );
      final reviewed =
          LocalPlayModelOutputIntegrityFacade(
            canPlayModelOutputIntegrity: true,
          ).review(
            PlayModelOutputIntegrityInput(
              messageKey: playModelOutputIntegrityMessageKey(
                fx.context.messageId,
              ),
              executionStatus: fx.result.status,
              hasRecord: true,
              hasOutput: true,
              projectionOutcome: PlayModelOutputIntegrityProjectionAvailable(
                withOutput,
              ),
            ),
          );
      expect(reviewed.status, PlayModelOutputIntegrityStatus.rejected);
      expect(
        reviewed.review!.checks.any(
          (c) =>
              c.checkCode == PlayModelOutputIntegrityCheckCode.unexpectedOutput,
        ),
        isTrue,
      );
    });

    test(
      '016 capabilityDisabled has null review and preserves legacy display',
      () {
        final fx = _completedFixture(seed: 'cap');
        final facade = LocalPlayModelOutputIntegrityFacade(
          canPlayModelOutputIntegrity: false,
        );
        final reviewed = facade.review(
          PlayModelOutputIntegrityInput(
            messageKey: playModelOutputIntegrityMessageKey(fx.messageId),
            executionStatus: fx.result.status,
            hasRecord: true,
            hasOutput: true,
            projectionOutcome:
                const PlayModelOutputIntegrityProjectionUnavailable(),
          ),
        );
        expect(
          reviewed.status,
          PlayModelOutputIntegrityStatus.capabilityDisabled,
        );
        expect(reviewed.review, isNull);
        final presentation = PlayModelOutputPresentationViewModel.fromResults(
          execution024: fx.result,
          integrity025: reviewed,
          integrityCapEnabled: false,
        );
        expect(presentation.displayText, fx.result.output!.text);
      },
    );

    test('017 outputsSuppressed only when output + cap on + blocked', () {
      final fx = _completedFixture(seed: 'sup');
      final available =
          const PlayModelOutputIntegrityProjectionAdapter().adapt(
                messageId: fx.messageId,
                execution: fx.result,
                context: fx.context,
              )
              as PlayModelOutputIntegrityProjectionAvailable;
      final p = available.projection;
      final tampered = PlayModelOutputIntegrityProjection(
        messageKey: p.messageKey,
        executionStatusName: p.executionStatusName,
        expectedPlanKey: p.expectedPlanKey,
        actualPlanKey: playModelOutputIntegrityPlanKey(_planId('sup-other')),
        expectedRecordKey: p.expectedRecordKey,
        actualRecordKey: p.actualRecordKey,
        expectedOutputKey: p.expectedOutputKey,
        actualOutputKey: p.actualOutputKey,
        expectedRequestDigest: p.expectedRequestDigest,
        actualRequestDigest: p.actualRequestDigest,
        declaredContentDigest: p.declaredContentDigest,
        recomputedContentDigest: p.recomputedContentDigest,
        declaredScalarCount: p.declaredScalarCount,
        recomputedScalarCount: p.recomputedScalarCount,
        expectedConsumedReceiptKey: p.expectedConsumedReceiptKey,
        actualConsumedReceiptKey: p.actualConsumedReceiptKey,
        expectedProviderInvoked: p.expectedProviderInvoked,
        actualProviderInvoked: p.actualProviderInvoked,
        expectedConsentConsumed: p.expectedConsentConsumed,
        actualConsentConsumed: p.actualConsentConsumed,
        expectedTimeout: p.expectedTimeout,
        actualTimeout: p.actualTimeout,
        expectedOutcomeKind: p.expectedOutcomeKind,
        actualOutcomeKind: p.actualOutcomeKind,
        expectedPolicyVersion: p.expectedPolicyVersion,
        actualPolicyVersion: p.actualPolicyVersion,
        expectedBudgetScalars: p.expectedBudgetScalars,
        actualBudgetScalars: p.actualBudgetScalars,
        sanitizedMatches: p.sanitizedMatches,
        containsForbiddenControls: p.containsForbiddenControls,
        recomputedOutputKey: p.recomputedOutputKey,
        outputTruncated: p.outputTruncated,
        expectsRecord: true,
        expectsOutput: true,
      );
      final facade = LocalPlayModelOutputIntegrityFacade(
        canPlayModelOutputIntegrity: true,
      );
      final reviewed = facade.review(
        PlayModelOutputIntegrityInput(
          messageKey: playModelOutputIntegrityMessageKey(fx.messageId),
          executionStatus: fx.result.status,
          hasRecord: true,
          hasOutput: true,
          projectionOutcome: PlayModelOutputIntegrityProjectionAvailable(
            tampered,
          ),
        ),
      );
      expect(reviewed.status, PlayModelOutputIntegrityStatus.rejected);
      expect(reviewed.observation.outputIntegrityOutputsSuppressed, 1);

      final naFacade = LocalPlayModelOutputIntegrityFacade(
        canPlayModelOutputIntegrity: true,
      );
      final pf = _providerFailureFixture(seed: 'sup-na');
      final na = naFacade.review(
        PlayModelOutputIntegrityInput(
          messageKey: playModelOutputIntegrityMessageKey(pf.context.messageId),
          executionStatus: pf.result.status,
          hasRecord: true,
          hasOutput: false,
          projectionOutcome: const PlayModelOutputIntegrityProjectionAdapter()
              .adapt(
                messageId: pf.context.messageId,
                execution: pf.result,
                context: pf.context,
              ),
        ),
      );
      expect(na.status, PlayModelOutputIntegrityStatus.notApplicable);
      expect(na.observation.outputIntegrityOutputsSuppressed, 0);
    });

    test('018 reviewsCompleted tracks review presence only', () {
      final facade = LocalPlayModelOutputIntegrityFacade(
        canPlayModelOutputIntegrity: true,
      );
      facade.review(
        PlayModelOutputIntegrityInput(
          messageKey: playModelOutputIntegrityMessageKey('m'),
          executionStatus: PlayAuthorizedLocalExecutionStatus.completed,
          projectionOutcome: PlayModelOutputIntegrityProjectionUnavailable(),
        ),
      );
      expect(facade.snapshotObservation().outputIntegrityReviewsCompleted, 0);

      final fx = _completedFixture(seed: 'rc');
      facade.review(
        PlayModelOutputIntegrityInput(
          messageKey: playModelOutputIntegrityMessageKey(fx.messageId),
          executionStatus: fx.result.status,
          hasRecord: true,
          hasOutput: true,
          projectionOutcome: const PlayModelOutputIntegrityProjectionAdapter()
              .adapt(
                messageId: fx.messageId,
                execution: fx.result,
                context: fx.context,
              ),
        ),
      );
      expect(facade.snapshotObservation().outputIntegrityReviewsCompleted, 1);
    });

    test('019 verifiedWithCaution when only truncation warning', () {
      final fx = _completedFixture(seed: 'trc', text: 'short');
      final available =
          const PlayModelOutputIntegrityProjectionAdapter().adapt(
                messageId: fx.messageId,
                execution: fx.result,
                context: fx.context,
              )
              as PlayModelOutputIntegrityProjectionAvailable;
      final p = available.projection;
      final caution = PlayModelOutputIntegrityProjection(
        messageKey: p.messageKey,
        executionStatusName: p.executionStatusName,
        expectedPlanKey: p.expectedPlanKey,
        actualPlanKey: p.actualPlanKey,
        expectedRecordKey: p.expectedRecordKey,
        actualRecordKey: p.actualRecordKey,
        expectedOutputKey: p.expectedOutputKey,
        actualOutputKey: p.actualOutputKey,
        expectedRequestDigest: p.expectedRequestDigest,
        actualRequestDigest: p.actualRequestDigest,
        declaredContentDigest: p.declaredContentDigest,
        recomputedContentDigest: p.recomputedContentDigest,
        declaredScalarCount: p.declaredScalarCount,
        recomputedScalarCount: p.recomputedScalarCount,
        expectedConsumedReceiptKey: p.expectedConsumedReceiptKey,
        actualConsumedReceiptKey: p.actualConsumedReceiptKey,
        expectedProviderInvoked: p.expectedProviderInvoked,
        actualProviderInvoked: p.actualProviderInvoked,
        expectedConsentConsumed: p.expectedConsentConsumed,
        actualConsentConsumed: p.actualConsentConsumed,
        expectedTimeout: p.expectedTimeout,
        actualTimeout: p.actualTimeout,
        expectedOutcomeKind: p.expectedOutcomeKind,
        actualOutcomeKind: p.actualOutcomeKind,
        expectedPolicyVersion: p.expectedPolicyVersion,
        actualPolicyVersion: p.actualPolicyVersion,
        expectedBudgetScalars: p.expectedBudgetScalars,
        actualBudgetScalars: p.actualBudgetScalars,
        sanitizedMatches: true,
        containsForbiddenControls: false,
        recomputedOutputKey: p.recomputedOutputKey,
        outputTruncated: true,
        expectsRecord: true,
        expectsOutput: true,
      );
      final reviewed =
          LocalPlayModelOutputIntegrityFacade(
            canPlayModelOutputIntegrity: true,
          ).review(
            PlayModelOutputIntegrityInput(
              messageKey: playModelOutputIntegrityMessageKey(fx.messageId),
              executionStatus: fx.result.status,
              hasRecord: true,
              hasOutput: true,
              projectionOutcome: PlayModelOutputIntegrityProjectionAvailable(
                caution,
              ),
            ),
          );
      expect(
        reviewed.status,
        PlayModelOutputIntegrityStatus.verifiedWithCaution,
      );
      expect(reviewed.review!.errorCount, 0);
      expect(reviewed.review!.warningCount, greaterThanOrEqualTo(1));
    });

    test('020 pre-invocation without record/output → notApplicable', () {
      final result = PlayAuthorizedLocalExecutionResult(
        status: PlayAuthorizedLocalExecutionStatus.consentRequired,
        observation: _empty024Obs(),
      );
      final context = PlayModelOutputIntegrityExpectedContext(
        planId: _planId('pre'),
        messageId: 'm-pre',
        requestContentDigest: playAuthorizedLocalStableDigest('req|pre'),
        promptScalarCount: 0,
      );
      final reviewed =
          LocalPlayModelOutputIntegrityFacade(
            canPlayModelOutputIntegrity: true,
          ).review(
            PlayModelOutputIntegrityInput(
              messageKey: playModelOutputIntegrityMessageKey('m-pre'),
              executionStatus: result.status,
              projectionOutcome:
                  const PlayModelOutputIntegrityProjectionAdapter().adapt(
                    messageId: 'm-pre',
                    execution: result,
                    context: context,
                  ),
            ),
          );
      expect(reviewed.status, PlayModelOutputIntegrityStatus.notApplicable);
      expect(reviewed.review, isNotNull);
    });

    test('021 debug VM never has displayText field usage', () {
      final fx = _completedFixture(seed: 'dbg');
      final reviewed =
          LocalPlayModelOutputIntegrityFacade(
            canPlayModelOutputIntegrity: true,
          ).review(
            PlayModelOutputIntegrityInput(
              messageKey: playModelOutputIntegrityMessageKey(fx.messageId),
              executionStatus: fx.result.status,
              hasRecord: true,
              hasOutput: true,
              projectionOutcome:
                  const PlayModelOutputIntegrityProjectionAdapter().adapt(
                    messageId: fx.messageId,
                    execution: fx.result,
                    context: fx.context,
                  ),
            ),
          );
      final debug = PlayModelOutputIntegrityDebugViewModel.fromResult(
        reviewed,
        enabled: true,
      );
      final map = debug.toDeterministicMap();
      expect(map.containsKey('displayText'), isFalse);
      expect(map.toString().contains(fx.result.output!.text), isFalse);
    });

    test('022 result matrix: rejected requires review with errors', () {
      expect(
        () => PlayModelOutputIntegrityResult(
          status: PlayModelOutputIntegrityStatus.rejected,
          observation: const PlayModelOutputIntegrityObservation(
            outputIntegrityReviewsCompleted: 0,
            outputIntegrityVerified: 0,
            outputIntegrityVerifiedWithCaution: 0,
            outputIntegrityRejected: 0,
            outputIntegrityNotApplicable: 0,
            outputIntegrityPrerequisitesUnavailable: 0,
            outputIntegrityCapabilityDisabled: 0,
            outputIntegrityFallbacks: 0,
            outputIntegrityOutputsSuppressed: 0,
          ),
        ),
        throwsArgumentError,
      );
    });

    test('023 status counter exclusivity on one review', () {
      final fx = _completedFixture(seed: 'one');
      final facade = LocalPlayModelOutputIntegrityFacade(
        canPlayModelOutputIntegrity: true,
      );
      final obs = facade
          .review(
            PlayModelOutputIntegrityInput(
              messageKey: playModelOutputIntegrityMessageKey(fx.messageId),
              executionStatus: fx.result.status,
              hasRecord: true,
              hasOutput: true,
              projectionOutcome:
                  const PlayModelOutputIntegrityProjectionAdapter().adapt(
                    messageId: fx.messageId,
                    execution: fx.result,
                    context: fx.context,
                  ),
            ),
          )
          .observation;
      final statusHits = [
        obs.outputIntegrityVerified,
        obs.outputIntegrityVerifiedWithCaution,
        obs.outputIntegrityRejected,
        obs.outputIntegrityNotApplicable,
        obs.outputIntegrityPrerequisitesUnavailable,
        obs.outputIntegrityCapabilityDisabled,
        obs.outputIntegrityFallbacks,
      ].where((v) => v > 0).length;
      expect(statusHits, 1);
    });
  });

  group('FEATURE-025 controller integration', () {
    test('024 patch associates 024+025 atomically on completed', () async {
      final caps = AssistantCapabilities.localPlayUi().copyWith(
        canPlayAuthorizedLocalModelExecution: true,
        canPlayModelOutputIntegrity: true,
      );
      final c = PlayConversationController(
        capabilities: caps,
        pipeline: _Pipe025(capabilities: caps),
        authorizedExecutionPort: LocalMockPlayAuthorizedExecutionAdapter(),
        clock: () => DateTime.utc(2026, 7, 25),
      );
      await c.send('seed');
      final id = c.messages.lastWhere((m) => m.role == PlayMessageRole.play).id;
      c.grantAiConsentOnce(messageId: id);
      c.prepareConsentedAiRequest(messageId: id);
      await c.executeAuthorizedLocalModel(messageId: id);
      final msg = c.messages.firstWhere((m) => m.id == id);
      expect(msg.authorizedLocalExecution, isNotNull);
      expect(msg.modelOutputIntegrity, isNotNull);
      expect(
        msg.authorizedLocalExecution!.status,
        PlayAuthorizedLocalExecutionStatus.completed,
      );
      expect(
        msg.modelOutputIntegrity!.status,
        PlayModelOutputIntegrityStatus.verified,
      );
      expect(msg.authorizedLocalExecution!.output, isNotNull);
      expect(
        c.modelOutputIntegrityFacade
            .snapshotObservation()
            .outputIntegrityReviewsCompleted,
        1,
      );
      c.dispose();
    });

    test('025 facade once per associated terminal', () async {
      final caps = AssistantCapabilities.localPlayUi().copyWith(
        canPlayAuthorizedLocalModelExecution: true,
        canPlayModelOutputIntegrity: true,
      );
      final facade = LocalPlayModelOutputIntegrityFacade(
        canPlayModelOutputIntegrity: true,
      );
      final c = PlayConversationController(
        capabilities: caps,
        pipeline: _Pipe025(capabilities: caps),
        authorizedExecutionPort: LocalMockPlayAuthorizedExecutionAdapter(),
        modelOutputIntegrityFacade: facade,
        clock: () => DateTime.utc(2026, 7, 25),
      );
      await c.send('seed');
      final id = c.messages.lastWhere((m) => m.role == PlayMessageRole.play).id;
      c.grantAiConsentOnce(messageId: id);
      c.prepareConsentedAiRequest(messageId: id);
      await c.executeAuthorizedLocalModel(messageId: id);
      expect(facade.snapshotObservation().outputIntegrityVerified, 1);
      expect(facade.snapshotObservation().outputIntegrityReviewsCompleted, 1);
      c.dispose();
    });

    test(
      '026 clear before commit yields zero association for stale flight',
      () async {
        final caps = AssistantCapabilities.localPlayUi().copyWith(
          canPlayAuthorizedLocalModelExecution: true,
          canPlayModelOutputIntegrity: true,
        );
        final facade = LocalPlayModelOutputIntegrityFacade(
          canPlayModelOutputIntegrity: true,
        );
        final gate = Completer<void>();
        final port = _DelayedHealthPort(gate);
        final c = PlayConversationController(
          capabilities: caps,
          pipeline: _Pipe025(capabilities: caps),
          authorizedExecutionPort: port,
          modelOutputIntegrityFacade: facade,
          clock: () => DateTime.utc(2026, 7, 25),
        );
        await c.send('seed');
        final id = c.messages
            .lastWhere((m) => m.role == PlayMessageRole.play)
            .id;
        c.grantAiConsentOnce(messageId: id);
        c.prepareConsentedAiRequest(messageId: id);
        final future = c.executeAuthorizedLocalModel(messageId: id);
        c.clearConversation();
        gate.complete();
        await future;
        expect(facade.snapshotObservation().outputIntegrityReviewsCompleted, 0);
        expect(c.messages.any((m) => m.modelOutputIntegrity != null), isFalse);
        c.dispose();
      },
    );

    test('027 message copyWith retain keeps integrity unless replaced', () {
      final fx = _completedFixture(seed: 'retain');
      final integrity =
          LocalPlayModelOutputIntegrityFacade(
            canPlayModelOutputIntegrity: true,
          ).review(
            PlayModelOutputIntegrityInput(
              messageKey: playModelOutputIntegrityMessageKey(fx.messageId),
              executionStatus: fx.result.status,
              hasRecord: true,
              hasOutput: true,
              projectionOutcome:
                  const PlayModelOutputIntegrityProjectionAdapter().adapt(
                    messageId: fx.messageId,
                    execution: fx.result,
                    context: fx.context,
                  ),
            ),
          );
      final msg = PlayMessageViewModel(
        id: fx.messageId,
        role: PlayMessageRole.play,
        text: 't',
        createdAt: DateTime.utc(2026, 7, 25),
        authorizedLocalExecution: fx.result,
        modelOutputIntegrity: integrity,
      );
      final retained = msg.copyWith(text: 't2');
      expect(identical(retained.modelOutputIntegrity, integrity), isTrue);
      expect(identical(retained.authorizedLocalExecution, fx.result), isTrue);
      final cleared = msg.copyWith(clearModelOutputIntegrity: true);
      expect(cleared.modelOutputIntegrity, isNull);
      expect(cleared.authorizedLocalExecution, isNotNull);
    });

    test('028 controller never fabricates prerequisites without facade', () {
      // Facade is the only producer of prerequisitesUnavailable.
      final facade = LocalPlayModelOutputIntegrityFacade(
        canPlayModelOutputIntegrity: true,
      );
      final r = facade.review(
        PlayModelOutputIntegrityInput(
          messageKey: playModelOutputIntegrityMessageKey('m'),
          executionStatus: PlayAuthorizedLocalExecutionStatus.completed,
          projectionOutcome: PlayModelOutputIntegrityProjectionUnavailable(),
        ),
      );
      expect(r.status, PlayModelOutputIntegrityStatus.prerequisitesUnavailable);
    });

    test(
      '041 pre-execution terminal → facade 1× prerequisitesUnavailable atomic',
      () async {
        final caps = AssistantCapabilities.localPlayUi().copyWith(
          canPlayAuthorizedLocalModelExecution: true,
          canPlayModelOutputIntegrity: true,
        );
        final integrityFacade = LocalPlayModelOutputIntegrityFacade(
          canPlayModelOutputIntegrity: true,
        );
        final c = PlayConversationController(
          capabilities: caps,
          pipeline: _Pipe025(capabilities: caps),
          authorizedExecutionPort: LocalMockPlayAuthorizedExecutionAdapter(),
          authorizedExecutionFacade: _ForcedNotReady024Facade(),
          modelOutputIntegrityFacade: integrityFacade,
          clock: () => DateTime.utc(2026, 7, 25),
        );
        await c.send('seed');
        final id = c.messages
            .lastWhere((m) => m.role == PlayMessageRole.play)
            .id;
        c.grantAiConsentOnce(messageId: id);
        c.prepareConsentedAiRequest(messageId: id);
        await c.executeAuthorizedLocalModel(messageId: id);
        final msg = c.messages.firstWhere((m) => m.id == id);
        expect(msg.authorizedLocalExecution, isNotNull);
        expect(msg.modelOutputIntegrity, isNotNull);
        expect(
          msg.modelOutputIntegrity!.status,
          PlayModelOutputIntegrityStatus.prerequisitesUnavailable,
        );
        expect(msg.modelOutputIntegrity!.review, isNull);
        expect(
          integrityFacade
              .snapshotObservation()
              .outputIntegrityPrerequisitesUnavailable,
          1,
        );
        expect(
          integrityFacade.snapshotObservation().outputIntegrityReviewsCompleted,
          0,
        );
        c.dispose();
      },
    );

    test('042 concurrent pre-exec — late A must not overwrite B', () async {
      final caps = AssistantCapabilities.localPlayUi().copyWith(
        canPlayAuthorizedLocalModelExecution: true,
        canPlayModelOutputIntegrity: true,
      );
      final integrityFacade = LocalPlayModelOutputIntegrityFacade(
        canPlayModelOutputIntegrity: true,
      );
      final executionFacade = _ForcedNotReady024Facade();
      late final PlayConversationController c;
      late Future<void> futureB;
      var reentrantCalls = 0;
      c = PlayConversationController(
        capabilities: caps,
        pipeline: _Pipe025(capabilities: caps),
        authorizedExecutionPort: LocalMockPlayAuthorizedExecutionAdapter(),
        authorizedExecutionFacade: executionFacade,
        modelOutputIntegrityFacade: integrityFacade,
        clock: () => DateTime.utc(2026, 7, 25),
      );
      await c.send('seed');
      final id = c.messages.lastWhere((m) => m.role == PlayMessageRole.play).id;
      c.grantAiConsentOnce(messageId: id);
      c.prepareConsentedAiRequest(messageId: id);

      // A enters prepare. The test fake re-enters the controller and completes B
      // before A returns, without any test hook in production code.
      executionFacade.onFirstPrepare = () {
        reentrantCalls++;
        c.grantAiConsentOnce(messageId: id);
        c.prepareConsentedAiRequest(messageId: id);
        futureB = c.executeAuthorizedLocalModel(messageId: id);
      };
      final futureA = c.executeAuthorizedLocalModel(messageId: id);
      await futureB;
      await futureA;
      expect(reentrantCalls, 1);

      final afterB = c.messages.firstWhere((m) => m.id == id);
      expect(afterB.authorizedLocalExecution, isNotNull);
      expect(afterB.modelOutputIntegrity, isNotNull);
      expect(
        afterB.modelOutputIntegrity!.status,
        PlayModelOutputIntegrityStatus.prerequisitesUnavailable,
      );
      expect(
        afterB.authorizedLocalExecution!.status,
        PlayAuthorizedLocalExecutionStatus.prerequisitesUnavailable,
      );
      final b024Status = afterB.authorizedLocalExecution!.status;
      final b025Status = afterB.modelOutputIntegrity!.status;
      final b025Error = afterB.modelOutputIntegrity!.errorLabel;
      final metricsAfterB = integrityFacade.snapshotObservation();
      expect(metricsAfterB.outputIntegrityPrerequisitesUnavailable, 1);
      expect(metricsAfterB.outputIntegrityReviewsCompleted, 0);

      // A resumed after B, but its stale association must not mutate B.
      final afterLateA = c.messages.firstWhere((m) => m.id == id);
      expect(afterLateA.authorizedLocalExecution, isNotNull);
      expect(afterLateA.authorizedLocalExecution!.status, b024Status);
      expect(afterLateA.modelOutputIntegrity, isNotNull);
      expect(afterLateA.modelOutputIntegrity!.status, b025Status);
      expect(afterLateA.modelOutputIntegrity!.errorLabel, b025Error);
      final metricsAfterA = integrityFacade.snapshotObservation();
      expect(
        metricsAfterA.outputIntegrityPrerequisitesUnavailable,
        metricsAfterB.outputIntegrityPrerequisitesUnavailable,
      );
      expect(
        metricsAfterA.outputIntegrityReviewsCompleted,
        metricsAfterB.outputIntegrityReviewsCompleted,
      );
      expect(
        metricsAfterA.outputIntegrityFallbacks,
        metricsAfterB.outputIntegrityFallbacks,
      );
      expect(afterLateA.id, id);
      expect(afterLateA.text, afterB.text);
      c.dispose();
    });

    test('043 execution without ExpectedContext → unavailable fail-closed', () {
      final fx = _completedFixture(seed: 'noctx');
      final outcome = const PlayModelOutputIntegrityProjectionAdapter().adapt(
        messageId: fx.messageId,
        execution: fx.result,
        context: null,
      );
      expect(outcome, isA<PlayModelOutputIntegrityProjectionUnavailable>());
      final reviewed =
          LocalPlayModelOutputIntegrityFacade(
            canPlayModelOutputIntegrity: true,
          ).review(
            PlayModelOutputIntegrityInput(
              messageKey: playModelOutputIntegrityMessageKey(fx.messageId),
              executionStatus: fx.result.status,
              hasRecord: true,
              hasOutput: true,
              projectionOutcome: outcome,
            ),
          );
      expect(
        reviewed.status,
        PlayModelOutputIntegrityStatus.prerequisitesUnavailable,
      );
      expect(fx.result.output, isNotNull);
    });

    test('044 maps without paep/paer/paeo/paic or raw messageId/text', () {
      final fx = _completedFixture(seed: 'leak');
      final outcome =
          const PlayModelOutputIntegrityProjectionAdapter().adapt(
                messageId: fx.messageId,
                execution: fx.result,
                context: fx.context,
              )
              as PlayModelOutputIntegrityProjectionAvailable;
      final reviewed =
          LocalPlayModelOutputIntegrityFacade(
            canPlayModelOutputIntegrity: true,
          ).review(
            PlayModelOutputIntegrityInput(
              messageKey: playModelOutputIntegrityMessageKey(fx.messageId),
              correlationKey: playModelOutputIntegrityCorrelationKey(
                'corr-raw-secret',
              ),
              executionStatus: fx.result.status,
              hasRecord: true,
              hasOutput: true,
              projectionOutcome: outcome,
            ),
          );
      final blob = [
        outcome.projection.toDeterministicMap().toString(),
        reviewed.toDeterministicMap().toString(),
        reviewed.review!.toDeterministicMap().toString(),
        for (final c in reviewed.review!.checks)
          c.toDeterministicMap().toString(),
      ].join('|');
      expect(blob.contains('paep|'), isFalse);
      expect(blob.contains('paer|'), isFalse);
      expect(blob.contains('paeo|'), isFalse);
      expect(blob.contains('paic|'), isFalse);
      expect(blob.contains(fx.messageId), isFalse);
      expect(blob.contains('corr-raw-secret'), isFalse);
      expect(blob.contains(fx.result.output!.text), isFalse);
    });

    test('045 pmor| stable on retry; changes when opaque identity changes', () {
      final fx = _completedFixture(seed: 'pmor');
      PlayModelOutputIntegrityResult once() {
        final outcome = const PlayModelOutputIntegrityProjectionAdapter().adapt(
          messageId: fx.messageId,
          execution: fx.result,
          context: fx.context,
        );
        return LocalPlayModelOutputIntegrityFacade(
          canPlayModelOutputIntegrity: true,
        ).review(
          PlayModelOutputIntegrityInput(
            messageKey: playModelOutputIntegrityMessageKey(fx.messageId),
            executionStatus: fx.result.status,
            hasRecord: true,
            hasOutput: true,
            projectionOutcome: outcome,
          ),
        );
      }

      final a = once();
      final b = once();
      expect(a.review!.id, b.review!.id);
      expect(a.review!.id.startsWith('pmor|'), isTrue);
      final other = _completedFixture(seed: 'pmor-other');
      final outcome = const PlayModelOutputIntegrityProjectionAdapter().adapt(
        messageId: other.messageId,
        execution: other.result,
        context: other.context,
      );
      final c =
          LocalPlayModelOutputIntegrityFacade(
            canPlayModelOutputIntegrity: true,
          ).review(
            PlayModelOutputIntegrityInput(
              messageKey: playModelOutputIntegrityMessageKey(other.messageId),
              executionStatus: other.result.status,
              hasRecord: true,
              hasOutput: true,
              projectionOutcome: outcome,
            ),
          );
      expect(c.review!.id, isNot(a.review!.id));
    });

    test(
      '046 cap off pre-execução → facade 0× legacy 024 patch only',
      () async {
        final caps = AssistantCapabilities.localPlayUi().copyWith(
          canPlayAuthorizedLocalModelExecution: true,
          canPlayModelOutputIntegrity: false,
        );
        final integrityFacade = LocalPlayModelOutputIntegrityFacade(
          canPlayModelOutputIntegrity: false,
        );
        final c = PlayConversationController(
          capabilities: caps,
          pipeline: _Pipe025(capabilities: caps),
          authorizedExecutionPort: LocalMockPlayAuthorizedExecutionAdapter(),
          authorizedExecutionFacade: _ForcedNotReady024Facade(),
          modelOutputIntegrityFacade: integrityFacade,
          clock: () => DateTime.utc(2026, 7, 25),
        );
        await c.send('seed');
        final id = c.messages
            .lastWhere((m) => m.role == PlayMessageRole.play)
            .id;
        c.grantAiConsentOnce(messageId: id);
        c.prepareConsentedAiRequest(messageId: id);
        await c.executeAuthorizedLocalModel(messageId: id);
        final msg = c.messages.firstWhere((m) => m.id == id);
        expect(msg.authorizedLocalExecution, isNotNull);
        expect(msg.modelOutputIntegrity, isNull);
        expect(
          integrityFacade.snapshotObservation().outputIntegrityReviewsCompleted,
          0,
        );
        expect(
          integrityFacade
              .snapshotObservation()
              .outputIntegrityPrerequisitesUnavailable,
          0,
        );
        expect(
          integrityFacade
              .snapshotObservation()
              .outputIntegrityCapabilityDisabled,
          0,
        );
        c.dispose();
      },
    );

    test(
      '047 cap on + integrity null → output.text suppressed (fail-closed)',
      () {
        const secret = 'SECRET_MISSING_INTEGRITY_025';
        final fx = _completedFixture(seed: 'miss', text: secret);
        final presentation = PlayModelOutputPresentationViewModel.fromResults(
          execution024: fx.result,
          integrity025: null,
          integrityCapEnabled: true,
        );
        expect(presentation.displayText, isNull);
        expect(presentation.displayAllowed, isFalse);
        expect(presentation.showBlockedNotice, isTrue);
        expect(fx.result.output!.text, secret);
      },
    );
  });
}

PlayGroundedContextPackResult _gready025(String messageId) {
  final identity = playGroundedOpaqueSourceIdentity('025|$messageId');
  final ref = PlayGroundedContextSourceRef(
    sourceKind: PlayGroundedContextSourceKind.response,
    associationKind: PlayGroundedContextAssociationKind.none,
    opaqueSourceIdentity: identity,
    opaqueEvidenceKeys: const [],
    consulted: false,
  );
  final pack = PlayGroundedContextPack(
    playMessageId: messageId,
    correlationId: 'c1',
    integrityReportId:
        'ptir|${playGroundedContextStableDigest('025|ptir|$messageId')}',
    entries: [
      PlayGroundedContextEntry(
        kind: PlayGroundedContextEntryKind.responseFact,
        support: PlayGroundedContextSupport.supported,
        text: 'alpha fact 025',
        truncated: false,
        opaqueSourceKeys: [ref.opaqueKey],
        opaqueEvidenceKeys: const [],
      ),
    ],
    sources: [PlayGroundedContextSource(ref: ref)],
    truncatedEntries: 0,
    truncatedByBudget: 0,
    materialSanitizations: 0,
    duplicatesCollapsed: 0,
    continuityRejected: 0,
    sourcesExcludedByBudget: 0,
  );
  return PlayGroundedContextPackResult(
    status: PlayGroundedContextPackStatus.ready,
    pack: pack,
    observation: const PlayGroundedContextPackObservation(
      packsBuilt: 1,
      entriesBuilt: 1,
      scalarsTotal: 1,
      truncatedEntries: 0,
      truncatedByBudget: 0,
      duplicatesCollapsed: 0,
      continuityRejected: 0,
      materialSanitizations: 0,
      sourcesIncluded: 1,
      sourcesExcludedByBudget: 0,
      integrityBlocked: 0,
      prerequisitesBlocked: 0,
      fallbacks: 0,
    ),
  );
}

class _Pipe025 extends PlayLocalPipeline {
  _Pipe025({required super.capabilities});

  @override
  Future<PlayPipelineResult> process(
    String rawText, {
    String? playMessageId,
    String? userMessageId,
    PlayFollowUpAnchor? followUpAnchor,
    PlayFollowUpOriginState? originState,
  }) async {
    final id = playMessageId ?? 'p-1';
    final pack = _gready025(id);
    final proj = const PlayAiConsentPackProjectionAdapter().project(
      pack,
      playMessageId: id,
      correlationId: 'c1',
    );
    final ai =
        LocalPlayAiConsentFacade(
          canPlayAiConsent: capabilities.canPlayAiConsent,
        ).prepareDisclosure(
          PlayAiConsentPrepareInput(
            playMessageId: id,
            correlationId: 'c1',
            projection: proj,
            destination: PlayAiConsentDestination.localMock(),
          ),
        );
    return PlayPipelineResult(
      replyText: 'ok-play-reply',
      intentType: AssistantIntentType.unknown,
      toolId: 'none',
      correlationId: 'c1',
      groundedContextPack: pack,
      aiConsent: ai,
    );
  }
}

class _ForcedNotReady024Facade extends LocalPlayAuthorizedLocalExecutionFacade {
  _ForcedNotReady024Facade()
    : super(canPlayAuthorizedLocalModelExecution: true);

  void Function()? onFirstPrepare;
  bool _didCallFirstPrepare = false;

  @override
  PlayAuthorizedLocalEngineBuild prepare(
    PlayAuthorizedLocalExecutionInput input,
  ) {
    if (!_didCallFirstPrepare) {
      _didCallFirstPrepare = true;
      onFirstPrepare?.call();
    }
    return const PlayAuthorizedLocalEngineBuild(
      status: PlayAuthorizedLocalExecutionStatus.prerequisitesUnavailable,
    );
  }
}

class _DelayedHealthPort implements PlayAuthorizedLocalExecutionPort {
  _DelayedHealthPort(this.gate);

  final Completer<void> gate;

  @override
  Future<PlayAuthorizedLocalProviderHealth> health() async {
    await gate.future;
    return PlayAuthorizedLocalProviderHealth.ready;
  }

  @override
  Future<PlayAuthorizedLocalExecutionPortOutcome> execute({
    required PlayAuthorizedLocalExecutionPayload payload,
    required int executionSeq,
    required PlayAuthorizedLocalInvocationAuthorization? Function(
      PlayAuthorizedLocalAuthorizeInvocationContext context,
    )
    authorizeInvocation,
    void Function()? onProviderInvocationStarted,
  }) async {
    return PlayAuthorizedLocalExecutionPortOutcome(
      kind: PlayAuthorizedLocalPortOutcomeKind.authorizationDenied,
    );
  }
}
