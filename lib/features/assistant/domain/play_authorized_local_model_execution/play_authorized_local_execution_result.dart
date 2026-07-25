import 'play_authorized_local_execution_observation.dart';
import 'play_authorized_local_execution_output.dart';
import 'play_authorized_local_execution_record.dart';
import 'play_authorized_local_execution_types.dart';

/// FEATURE-024 — terminal result with status × payload invariants.
class PlayAuthorizedLocalExecutionResult {
  factory PlayAuthorizedLocalExecutionResult({
    required PlayAuthorizedLocalExecutionStatus status,
    PlayAuthorizedLocalExecutionRecord? record,
    PlayAuthorizedLocalExecutionOutput? output,
    required PlayAuthorizedLocalExecutionObservation observation,
    String? errorLabel,
  }) {
    switch (status) {
      case PlayAuthorizedLocalExecutionStatus.completed:
        if (record == null || output == null) {
          throw ArgumentError('completed requires record+output');
        }
      case PlayAuthorizedLocalExecutionStatus.providerFailure:
      case PlayAuthorizedLocalExecutionStatus.timedOut:
        if (record == null || output != null) {
          throw ArgumentError('$status requires record without output');
        }
      case PlayAuthorizedLocalExecutionStatus.capabilityDisabled:
      case PlayAuthorizedLocalExecutionStatus.prerequisitesUnavailable:
      case PlayAuthorizedLocalExecutionStatus.consentRequired:
      case PlayAuthorizedLocalExecutionStatus.destinationUnsupported:
      case PlayAuthorizedLocalExecutionStatus.promptBudgetExceeded:
      case PlayAuthorizedLocalExecutionStatus.requestBuildFailed:
      case PlayAuthorizedLocalExecutionStatus.providerUnavailable:
      case PlayAuthorizedLocalExecutionStatus.staleDiscarded:
      case PlayAuthorizedLocalExecutionStatus.internalFallback:
        if (record != null || output != null) {
          throw ArgumentError('$status must not carry record/output');
        }
    }
    return PlayAuthorizedLocalExecutionResult._(
      status: status,
      record: record,
      output: output,
      observation: observation,
      errorLabel: errorLabel,
    );
  }

  const PlayAuthorizedLocalExecutionResult._({
    required this.status,
    required this.record,
    required this.output,
    required this.observation,
    this.errorLabel,
  });

  final PlayAuthorizedLocalExecutionStatus status;
  final PlayAuthorizedLocalExecutionRecord? record;
  final PlayAuthorizedLocalExecutionOutput? output;
  final PlayAuthorizedLocalExecutionObservation observation;
  final String? errorLabel;

  bool get hasUntrustedOutput =>
      status == PlayAuthorizedLocalExecutionStatus.completed && output != null;

  Map<String, Object?> toDeterministicMap() => {
    'status': status.name,
    'hasRecord': record != null,
    'hasOutput': output != null,
    'record': record?.toDeterministicMap(),
    'output': output?.toDeterministicMap(),
    'observation': observation.toDeterministicMap(),
    'hasErrorLabel': errorLabel != null,
    'causesTransmission': false,
    'persistsOutput': false,
    'contentIsUntrustedModelOutput': true,
    'altersReply': false,
  };
}
