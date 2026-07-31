import '../play_authorized_local_model_execution/play_authorized_local_model_execution.dart';
import 'play_model_output_integrity_projection.dart';
import 'play_model_output_integrity_stable_digest.dart';

/// FEATURE-025 — expected context from the 024 payload/plan when available.
///
/// Raw IDs live only on this controller/adapter frontier object — never on
/// facade input, review, maps, or debug models.
class PlayModelOutputIntegrityExpectedContext {
  const PlayModelOutputIntegrityExpectedContext({
    required this.planId,
    required this.messageId,
    required this.requestContentDigest,
    required this.promptScalarCount,
    this.consumedReceiptKey,
  });

  final String planId;
  final String messageId;
  final String requestContentDigest;
  final int promptScalarCount;
  final String? consumedReceiptKey;
}

/// Typed projection outcome — facade always receives one of these.
sealed class PlayModelOutputIntegrityProjectionOutcome {
  const PlayModelOutputIntegrityProjectionOutcome();
}

final class PlayModelOutputIntegrityProjectionAvailable
    extends PlayModelOutputIntegrityProjectionOutcome {
  const PlayModelOutputIntegrityProjectionAvailable(this.projection);

  final PlayModelOutputIntegrityProjection projection;
}

final class PlayModelOutputIntegrityProjectionUnavailable
    extends PlayModelOutputIntegrityProjectionOutcome {
  const PlayModelOutputIntegrityProjectionUnavailable({this.reasonLabel});

  final String? reasonLabel;
}

/// Facade input — opaque keys only (no raw messageId / correlationId).
class PlayModelOutputIntegrityInput {
  factory PlayModelOutputIntegrityInput({
    required String messageKey,
    required PlayAuthorizedLocalExecutionStatus executionStatus,
    required PlayModelOutputIntegrityProjectionOutcome projectionOutcome,
    String correlationKey = '',
    bool hasRecord = false,
    bool hasOutput = false,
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
    return PlayModelOutputIntegrityInput._(
      messageKey: messageKey,
      correlationKey: correlationKey,
      executionStatus: executionStatus,
      hasRecord: hasRecord,
      hasOutput: hasOutput,
      projectionOutcome: projectionOutcome,
    );
  }

  const PlayModelOutputIntegrityInput._({
    required this.messageKey,
    required this.correlationKey,
    required this.executionStatus,
    required this.hasRecord,
    required this.hasOutput,
    required this.projectionOutcome,
  });

  final String messageKey;
  final String correlationKey;
  final PlayAuthorizedLocalExecutionStatus executionStatus;
  final bool hasRecord;
  final bool hasOutput;
  final PlayModelOutputIntegrityProjectionOutcome projectionOutcome;
}
