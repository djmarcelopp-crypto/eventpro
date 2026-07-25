import 'play_authorized_local_execution_output.dart';
import 'play_authorized_local_execution_payload.dart';
import 'play_authorized_local_execution_record.dart';
import 'play_authorized_local_execution_stable_digest.dart';
import 'play_authorized_local_execution_types.dart';

/// Opaque authorization token returned by the sync authorize callback.
///
/// Carries only the digested [consumedReceiptKey] (hex16) — never a raw
/// FEATURE-022 receipt id (`paic|…`).
class PlayAuthorizedLocalInvocationAuthorization {
  PlayAuthorizedLocalInvocationAuthorization({
    required this.consumedReceiptKey,
  }) {
    if (!isPlayAuthorizedLocalHex16(consumedReceiptKey)) {
      throw ArgumentError.value(
        consumedReceiptKey,
        'consumedReceiptKey',
        'must be hex16',
      );
    }
  }

  final String consumedReceiptKey;

  Map<String, Object?> toDeterministicMap() => {
    'consumedReceiptKey': consumedReceiptKey,
  };
}

/// Context passed to the synchronous authorize callback (no prompt text).
///
/// No secondary callbacks — the controller returns a typed token or null.
class PlayAuthorizedLocalAuthorizeInvocationContext {
  const PlayAuthorizedLocalAuthorizeInvocationContext({
    required this.planId,
    required this.messageId,
    required this.promptScalarCount,
    required this.messageCount,
    required this.providerId,
    required this.modelId,
    required this.requestContentDigest,
    required this.executionPolicyVersion,
    required this.requestAdapterVersion,
    required this.executionSeq,
  });

  final String planId;
  final String messageId;
  final int promptScalarCount;
  final int messageCount;
  final String providerId;
  final String modelId;
  final String requestContentDigest;
  final int executionPolicyVersion;
  final int requestAdapterVersion;
  final int executionSeq;

  Map<String, Object?> toDeterministicMap() => {
    'planId': planId,
    'hasMessageId': true,
    'promptScalarCount': promptScalarCount,
    'messageCount': messageCount,
    'providerId': providerId,
    'modelId': modelId,
    'requestContentDigest': requestContentDigest,
    'executionPolicyVersion': executionPolicyVersion,
    'requestAdapterVersion': requestAdapterVersion,
    'executionSeq': executionSeq,
  };
}

/// Outcome of [PlayAuthorizedLocalExecutionPort.execute] (adapter-level).
///
/// Validated factory — kind × record × output matrix is enforced.
class PlayAuthorizedLocalExecutionPortOutcome {
  factory PlayAuthorizedLocalExecutionPortOutcome({
    required PlayAuthorizedLocalPortOutcomeKind kind,
    PlayAuthorizedLocalExecutionRecord? record,
    PlayAuthorizedLocalExecutionOutput? output,
    String? errorLabel,
    bool lateCompletionDiscarded = false,
  }) {
    switch (kind) {
      case PlayAuthorizedLocalPortOutcomeKind.completed:
        if (record == null || output == null) {
          throw ArgumentError('completed requires record+output');
        }
        if (record.outcomeKind != kind) {
          throw ArgumentError('record.outcomeKind must match completed');
        }
        if (record.outputId != output.id) {
          throw ArgumentError('record.outputId must equal output.id');
        }
        if (record.consumedReceiptKey == null ||
            !isPlayAuthorizedLocalHex16(record.consumedReceiptKey!)) {
          throw ArgumentError('completed requires consumedReceiptKey');
        }
        if (!record.providerInvoked) {
          throw ArgumentError('completed requires providerInvoked=true');
        }
        if (lateCompletionDiscarded) {
          throw ArgumentError('lateCompletionDiscarded only on timedOut');
        }
      case PlayAuthorizedLocalPortOutcomeKind.providerFailure:
        if (record == null || output != null) {
          throw ArgumentError('providerFailure requires record without output');
        }
        if (record.outcomeKind != kind) {
          throw ArgumentError('record.outcomeKind must match providerFailure');
        }
        if (record.consumedReceiptKey == null ||
            !isPlayAuthorizedLocalHex16(record.consumedReceiptKey!)) {
          throw ArgumentError('providerFailure requires consumedReceiptKey');
        }
        if (lateCompletionDiscarded) {
          throw ArgumentError('lateCompletionDiscarded only on timedOut');
        }
      case PlayAuthorizedLocalPortOutcomeKind.timedOut:
        if (record == null || output != null) {
          throw ArgumentError('timedOut requires record without output');
        }
        if (record.outcomeKind != kind) {
          throw ArgumentError('record.outcomeKind must match timedOut');
        }
        if (record.consumedReceiptKey == null ||
            !isPlayAuthorizedLocalHex16(record.consumedReceiptKey!)) {
          throw ArgumentError('timedOut requires consumedReceiptKey');
        }
        if (!record.providerInvoked) {
          throw ArgumentError('timedOut requires providerInvoked=true');
        }
      case PlayAuthorizedLocalPortOutcomeKind.authorizationDenied:
      case PlayAuthorizedLocalPortOutcomeKind.promptBudgetExceeded:
      case PlayAuthorizedLocalPortOutcomeKind.requestBuildFailed:
        if (record != null || output != null) {
          throw ArgumentError('$kind must not carry record/output');
        }
        if (lateCompletionDiscarded) {
          throw ArgumentError('lateCompletionDiscarded only on timedOut');
        }
    }
    return PlayAuthorizedLocalExecutionPortOutcome._(
      kind: kind,
      record: record,
      output: output,
      errorLabel: errorLabel,
      lateCompletionDiscarded: lateCompletionDiscarded,
    );
  }

  const PlayAuthorizedLocalExecutionPortOutcome._({
    required this.kind,
    this.record,
    this.output,
    this.errorLabel,
    this.lateCompletionDiscarded = false,
  });

  final PlayAuthorizedLocalPortOutcomeKind kind;
  final PlayAuthorizedLocalExecutionRecord? record;
  final PlayAuthorizedLocalExecutionOutput? output;
  final String? errorLabel;
  final bool lateCompletionDiscarded;

  Map<String, Object?> toDeterministicMap() => {
    'kind': kind.name,
    'hasRecord': record != null,
    'hasOutput': output != null,
    'hasErrorLabel': errorLabel != null,
    'lateCompletionDiscarded': lateCompletionDiscarded,
    'record': record?.toDeterministicMap(),
    'output': output?.toDeterministicMap(),
  };
}

/// FEATURE-024 — domain port (NO model_provider imports).
abstract class PlayAuthorizedLocalExecutionPort {
  /// Health of the local provider. Never consumes consent / never completes.
  Future<PlayAuthorizedLocalProviderHealth> health();

  /// Build request fully, authorize once synchronously, then complete once.
  ///
  /// [authorizeInvocation] returns a typed token (consumed) or `null` (denied).
  Future<PlayAuthorizedLocalExecutionPortOutcome> execute({
    required PlayAuthorizedLocalExecutionPayload payload,
    required int executionSeq,
    required PlayAuthorizedLocalInvocationAuthorization? Function(
      PlayAuthorizedLocalAuthorizeInvocationContext context,
    )
    authorizeInvocation,
    void Function()? onProviderInvocationStarted,
  });
}
