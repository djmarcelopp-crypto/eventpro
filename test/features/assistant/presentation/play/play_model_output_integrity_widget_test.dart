// FEATURE-025 widget tests (honest).
// physical_tests=13
// Combined with unit file (35) → 48 physical cases.

import 'dart:io';

import 'package:eventpro/features/assistant/domain/play_authorized_local_model_execution/play_authorized_local_model_execution.dart';
import 'package:eventpro/features/assistant/domain/play_model_output_integrity/play_model_output_integrity.dart';
import 'package:eventpro/features/assistant/presentation/play/play_view_models.dart';
import 'package:eventpro/features/assistant/presentation/play/play_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

PlayAuthorizedLocalExecutionObservation _obs() =>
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

PlayModelOutputIntegrityObservation _oiObs({
  int suppressed = 0,
  int rejected = 0,
  int verified = 0,
  int caution = 0,
}) => PlayModelOutputIntegrityObservation(
  outputIntegrityReviewsCompleted: verified + rejected + caution > 0 ? 1 : 0,
  outputIntegrityVerified: verified,
  outputIntegrityVerifiedWithCaution: caution,
  outputIntegrityRejected: rejected,
  outputIntegrityNotApplicable: 0,
  outputIntegrityPrerequisitesUnavailable: 0,
  outputIntegrityCapabilityDisabled: 0,
  outputIntegrityFallbacks: 0,
  outputIntegrityOutputsSuppressed: suppressed,
);

String _plan(String s) => 'paep|${playAuthorizedLocalStableDigest(s)}';

PlayAuthorizedLocalExecutionResult _completed(String secret) {
  final planId = _plan('w');
  final req = playAuthorizedLocalStableDigest('req-w');
  final key = playAuthorizedLocalStableDigest('key-w');
  final output = PlayAuthorizedLocalExecutionOutput(
    rawContent: secret,
    planId: planId,
    requestContentDigest: req,
  );
  final record = PlayAuthorizedLocalExecutionRecord(
    planId: planId,
    messageId: 'm-w',
    requestContentDigest: req,
    promptScalarCount: 4,
    outcomeKind: PlayAuthorizedLocalPortOutcomeKind.completed,
    consentConsumed: true,
    providerInvoked: true,
    timeout: false,
    consumedReceiptKey: key,
    outputId: output.id,
  );
  return PlayAuthorizedLocalExecutionResult(
    status: PlayAuthorizedLocalExecutionStatus.completed,
    record: record,
    output: output,
    observation: _obs(),
  );
}

PlayModelOutputIntegrityReview _reviewFor(
  PlayAuthorizedLocalExecutionResult e,
) {
  return PlayModelOutputIntegrityReview(
    messageKey: playModelOutputIntegrityMessageKey('m-w'),
    correlationKey: '',
    planKey: playModelOutputIntegrityPlanKey(e.record!.planId),
    recordKey: playModelOutputIntegrityRecordKey(e.record!.id),
    outputKey: playModelOutputIntegrityOutputKey(e.output!.id),
    checks: const [],
  );
}

void main() {
  testWidgets('W01 rejected → secret text not in tree', (tester) async {
    const secret = 'SECRET_REJECTED_025';
    final execution = _completed(secret);
    final integrity = PlayModelOutputIntegrityResult(
      status: PlayModelOutputIntegrityStatus.rejected,
      review: PlayModelOutputIntegrityReview(
        messageKey: playModelOutputIntegrityMessageKey('m-w'),
        correlationKey: '',
        planKey: playModelOutputIntegrityPlanKey(execution.record!.planId),
        recordKey: playModelOutputIntegrityRecordKey(execution.record!.id),
        outputKey: playModelOutputIntegrityOutputKey(execution.output!.id),
        checks: [
          PlayModelOutputIntegrityCheck(
            checkCode: PlayModelOutputIntegrityCheckCode.planIdMismatch,
            relatedArtifactKey: playModelOutputIntegrityPlanKey(
              execution.record!.planId,
            ),
            expectedDigest: playModelOutputIntegrityValueDigest('a'),
            actualDigest: playModelOutputIntegrityValueDigest('b'),
          ),
        ],
      ),
      observation: _oiObs(rejected: 1, suppressed: 1),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PlayAuthorizedLocalExecutionOutputPanel(
            result: execution,
            integrity: integrity,
            integrityCapEnabled: true,
          ),
        ),
      ),
    );
    expect(find.text(secret), findsNothing);
    expect(
      find.text(PlayAuthorizedLocalExecutionOutputPanel.blockedNoticePt),
      findsOneWidget,
    );
    expect(
      find.text(PlayAuthorizedLocalExecutionOutputPanel.badgeLabelPt),
      findsOneWidget,
    );
  });

  testWidgets('W02 internalFallback → secret text not in tree', (tester) async {
    const secret = 'SECRET_FALLBACK_025';
    final execution = _completed(secret);
    final integrity = PlayModelOutputIntegrityResult(
      status: PlayModelOutputIntegrityStatus.internalFallback,
      observation: _oiObs(suppressed: 1),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PlayAuthorizedLocalExecutionOutputPanel(
            result: execution,
            integrity: integrity,
            integrityCapEnabled: true,
          ),
        ),
      ),
    );
    expect(find.text(secret), findsNothing);
  });

  testWidgets('W03 cap off preserves legacy completed text', (tester) async {
    const secret = 'LEGACY_CAP_OFF_025';
    final execution = _completed(secret);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PlayAuthorizedLocalExecutionOutputPanel(
            result: execution,
            integrity: null,
            integrityCapEnabled: false,
          ),
        ),
      ),
    );
    expect(find.text(secret), findsOneWidget);
    expect(
      find.text(PlayAuthorizedLocalExecutionOutputPanel.badgeLabelPt),
      findsOneWidget,
    );
  });

  testWidgets('W04 verified shows text via presentation VM', (tester) async {
    const secret = 'VERIFIED_TEXT_025';
    final execution = _completed(secret);
    final integrity = PlayModelOutputIntegrityResult(
      status: PlayModelOutputIntegrityStatus.verified,
      review: _reviewFor(execution),
      observation: _oiObs(verified: 1),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PlayAuthorizedLocalExecutionOutputPanel(
            result: execution,
            integrity: integrity,
            integrityCapEnabled: true,
          ),
        ),
      ),
    );
    expect(find.text(secret), findsOneWidget);
  });

  testWidgets('W05 verifiedWithCaution shows text + caution', (tester) async {
    const secret = 'CAUTION_TEXT_025';
    final execution = _completed(secret);
    final integrity = PlayModelOutputIntegrityResult(
      status: PlayModelOutputIntegrityStatus.verifiedWithCaution,
      review: PlayModelOutputIntegrityReview(
        messageKey: playModelOutputIntegrityMessageKey('m-w'),
        correlationKey: '',
        planKey: playModelOutputIntegrityPlanKey(execution.record!.planId),
        recordKey: playModelOutputIntegrityRecordKey(execution.record!.id),
        outputKey: playModelOutputIntegrityOutputKey(execution.output!.id),
        checks: [
          PlayModelOutputIntegrityCheck(
            checkCode: PlayModelOutputIntegrityCheckCode.outputTruncated,
            relatedArtifactKey: playModelOutputIntegrityOutputKey(
              execution.output!.id,
            ),
            expectedDigest: playModelOutputIntegrityFlagDigest(
              'truncated',
              false,
            ),
            actualDigest: playModelOutputIntegrityFlagDigest('truncated', true),
          ),
        ],
      ),
      observation: _oiObs(caution: 1),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PlayAuthorizedLocalExecutionOutputPanel(
            result: execution,
            integrity: integrity,
            integrityCapEnabled: true,
          ),
        ),
      ),
    );
    expect(find.text(secret), findsOneWidget);
    expect(
      find.text(PlayAuthorizedLocalExecutionOutputPanel.cautionDisclaimerPt),
      findsOneWidget,
    );
  });

  testWidgets('W06 presentation VM blocks without widget reading output.text', (
    tester,
  ) async {
    const secret = 'BLOCKED_PRESENTATION_025';
    final execution = _completed(secret);
    final integrity = PlayModelOutputIntegrityResult(
      status: PlayModelOutputIntegrityStatus.prerequisitesUnavailable,
      observation: _oiObs(),
    );
    final presentation = PlayModelOutputPresentationViewModel.fromResults(
      execution024: execution,
      integrity025: integrity,
      integrityCapEnabled: true,
    );
    expect(presentation.displayText, isNull);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: Text(presentation.displayText ?? 'no-text')),
      ),
    );
    expect(find.text(secret), findsNothing);
    expect(find.text('no-text'), findsOneWidget);
  });

  testWidgets('W07 notApplicable presents no output text', (tester) async {
    const secret = 'N_A_TEXT_025';
    final execution = _completed(secret);
    final integrity = PlayModelOutputIntegrityResult(
      status: PlayModelOutputIntegrityStatus.notApplicable,
      review: _reviewFor(execution),
      observation: _oiObs(suppressed: 1),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PlayAuthorizedLocalExecutionOutputPanel(
            result: execution,
            integrity: integrity,
            integrityCapEnabled: true,
          ),
        ),
      ),
    );
    expect(find.text(secret), findsNothing);
  });

  testWidgets('W08 debug panel off when capability disabled', (tester) async {
    final model = PlayModelOutputIntegrityDebugViewModel.fromResult(
      null,
      enabled: false,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: PlayModelOutputIntegrityDebugPanel(model: model)),
      ),
    );
    expect(
      find.textContaining('PLAY Model Output Integrity Debug'),
      findsNothing,
    );
  });

  testWidgets('W09 debug panel shows opaque status without displayText', (
    tester,
  ) async {
    final execution = _completed('dbg');
    final integrity = PlayModelOutputIntegrityResult(
      status: PlayModelOutputIntegrityStatus.verified,
      review: _reviewFor(execution),
      observation: _oiObs(verified: 1),
    );
    final model = PlayModelOutputIntegrityDebugViewModel.fromResult(
      integrity,
      enabled: true,
    );
    expect(model.toDeterministicMap().containsKey('displayText'), isFalse);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: PlayModelOutputIntegrityDebugPanel(model: model)),
      ),
    );
    expect(find.textContaining('Status: verified'), findsOneWidget);
    expect(find.text('dbg'), findsNothing);
  });

  testWidgets('W10 MOCK badge present whenever panel renders output area', (
    tester,
  ) async {
    final execution = _completed('mock-badge');
    final integrity = PlayModelOutputIntegrityResult(
      status: PlayModelOutputIntegrityStatus.verified,
      review: _reviewFor(execution),
      observation: _oiObs(verified: 1),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PlayAuthorizedLocalExecutionOutputPanel(
            result: execution,
            integrity: integrity,
            integrityCapEnabled: true,
          ),
        ),
      ),
    );
    expect(
      find.text(PlayAuthorizedLocalExecutionOutputPanel.badgeLabelPt),
      findsOneWidget,
    );
  });

  testWidgets('W11 multimodal CTA strings preserved in play_widgets source', (
    tester,
  ) async {
    final src = await tester.runAsync(() async {
      return File(
        'lib/features/assistant/presentation/play/play_widgets.dart',
      ).readAsString();
    });
    expect(src, isNotNull);
    expect(src!.contains("'Anexar foto'"), isTrue);
    expect(src.contains("'Falar com o DJ PRO AI'"), isTrue);
    // 025 must not reintroduce a technical multimodal dropdown.
    expect(src.contains('DropdownButton<MultimodalInputType>'), isFalse);
  });

  testWidgets(
    'W12 presentation map has hasDisplayText only — no raw text key',
    (tester) async {
      final execution = _completed('map-secret');
      final integrity = PlayModelOutputIntegrityResult(
        status: PlayModelOutputIntegrityStatus.verified,
        review: _reviewFor(execution),
        observation: _oiObs(verified: 1),
      );
      final presentation = PlayModelOutputPresentationViewModel.fromResults(
        execution024: execution,
        integrity025: integrity,
        integrityCapEnabled: true,
      );
      final map = presentation.toDeterministicMap();
      expect(map.containsKey('displayText'), isFalse);
      expect(map['hasDisplayText'], isTrue);
      expect(map.toString().contains('map-secret'), isFalse);
    },
  );

  testWidgets('W13 cap on + integrity null → secret absent from tree', (
    tester,
  ) async {
    const secret = 'SECRET_NULL_INTEGRITY_TREE_025';
    final execution = _completed(secret);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PlayAuthorizedLocalExecutionOutputPanel(
            result: execution,
            integrity: null,
            integrityCapEnabled: true,
          ),
        ),
      ),
    );
    expect(find.text(secret), findsNothing);
    expect(
      find.text(PlayAuthorizedLocalExecutionOutputPanel.blockedNoticePt),
      findsOneWidget,
    );
  });
}
