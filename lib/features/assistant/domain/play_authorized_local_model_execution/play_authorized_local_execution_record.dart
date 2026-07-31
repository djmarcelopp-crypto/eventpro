import 'play_authorized_local_execution_policy.dart';
import 'play_authorized_local_execution_stable_digest.dart';
import 'play_authorized_local_execution_types.dart';

/// FEATURE-024 — execution record (no timestamps / no output text / no raw
/// upstream receipt ids).
///
/// Canonical public material:
/// planId, consumedReceiptKey, outcomeKind, outputId|'', providerInvoked,
/// consentConsumed, timeout.
class PlayAuthorizedLocalExecutionRecord {
  factory PlayAuthorizedLocalExecutionRecord({
    required String planId,
    required String messageId,
    required String requestContentDigest,
    required int promptScalarCount,
    required PlayAuthorizedLocalPortOutcomeKind outcomeKind,
    required bool consentConsumed,
    required bool providerInvoked,
    required bool timeout,
    String? consumedReceiptKey,
    String? outputId,
  }) {
    if (consentConsumed) {
      if (consumedReceiptKey == null ||
          !isPlayAuthorizedLocalHex16(consumedReceiptKey)) {
        throw ArgumentError.value(
          consumedReceiptKey,
          'consumedReceiptKey',
          'consentConsumed requires opaque hex16 key',
        );
      }
    } else if (consumedReceiptKey != null) {
      throw ArgumentError(
        'consumedReceiptKey only allowed when consentConsumed',
      );
    }

    final isCompleted =
        outcomeKind == PlayAuthorizedLocalPortOutcomeKind.completed;
    if (isCompleted) {
      if (outputId == null ||
          !outputId.startsWith('paeo|') ||
          !isPlayAuthorizedLocalHex16(outputId.substring(5))) {
        throw ArgumentError.value(
          outputId,
          'outputId',
          'completed requires opaque paeo|<hex16>',
        );
      }
    } else if (outputId != null) {
      throw ArgumentError('outputId only allowed when outcome is completed');
    }

    final expectsTimeout =
        outcomeKind == PlayAuthorizedLocalPortOutcomeKind.timedOut;
    if (timeout != expectsTimeout) {
      throw ArgumentError('timeout flag must match outcomeKind.timedOut');
    }

    return PlayAuthorizedLocalExecutionRecord._(
      id: computeId(
        planId: planId,
        messageId: messageId,
        requestContentDigest: requestContentDigest,
        promptScalarCount: promptScalarCount,
        outcomeKind: outcomeKind,
        consentConsumed: consentConsumed,
        providerInvoked: providerInvoked,
        timeout: timeout,
        consumedReceiptKey: consumedReceiptKey,
        outputId: outputId,
      ),
      planId: planId,
      outcomeKind: outcomeKind,
      consentConsumed: consentConsumed,
      providerInvoked: providerInvoked,
      timeout: timeout,
      consumedReceiptKey: consumedReceiptKey,
      outputId: outputId,
    );
  }

  const PlayAuthorizedLocalExecutionRecord._({
    required this.id,
    required this.planId,
    required this.outcomeKind,
    required this.consentConsumed,
    required this.providerInvoked,
    required this.timeout,
    required this.consumedReceiptKey,
    required this.outputId,
  });

  final String id;
  final String planId;
  final PlayAuthorizedLocalPortOutcomeKind outcomeKind;
  final bool consentConsumed;
  final bool providerInvoked;
  final bool timeout;
  final String? consumedReceiptKey;
  final String? outputId;

  /// Canonical material for `paer|<hex16>` (no output text).
  static String computeCanonicalMaterial({
    required String planId,
    required String messageId,
    required String requestContentDigest,
    required int promptScalarCount,
    required PlayAuthorizedLocalPortOutcomeKind outcomeKind,
    required bool consentConsumed,
    required bool providerInvoked,
    required bool timeout,
    String? consumedReceiptKey,
    String? outputId,
  }) =>
      '$planId|$messageId|$requestContentDigest|$promptScalarCount|'
      '${outcomeKind.name}|${consentConsumed ? 1 : 0}|'
      '${consumedReceiptKey ?? ''}|${outputId ?? ''}|'
      '${providerInvoked ? 1 : 0}|${timeout ? 1 : 0}|'
      '${PlayAuthorizedLocalExecutionPolicy.providerId}|'
      '${PlayAuthorizedLocalExecutionPolicy.modelId}|'
      '${PlayAuthorizedLocalExecutionPolicy.executionPolicyVersion}';

  /// Stable `paer|<hex16>` from canonical fields (FEATURE-025 recompute).
  static String computeId({
    required String planId,
    required String messageId,
    required String requestContentDigest,
    required int promptScalarCount,
    required PlayAuthorizedLocalPortOutcomeKind outcomeKind,
    required bool consentConsumed,
    required bool providerInvoked,
    required bool timeout,
    String? consumedReceiptKey,
    String? outputId,
  }) =>
      'paer|${playAuthorizedLocalStableDigest(computeCanonicalMaterial(
        planId: planId,
        messageId: messageId,
        requestContentDigest: requestContentDigest,
        promptScalarCount: promptScalarCount,
        outcomeKind: outcomeKind,
        consentConsumed: consentConsumed,
        providerInvoked: providerInvoked,
        timeout: timeout,
        consumedReceiptKey: consumedReceiptKey,
        outputId: outputId,
      ))}';

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'planId': planId,
    'consumedReceiptKey': consumedReceiptKey ?? '',
    'outcomeKind': outcomeKind.name,
    'outputId': outputId ?? '',
    'providerInvoked': providerInvoked,
    'consentConsumed': consentConsumed,
    'timeout': timeout,
  };
}
