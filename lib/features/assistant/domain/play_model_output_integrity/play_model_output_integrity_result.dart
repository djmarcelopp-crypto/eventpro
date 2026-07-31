import 'play_model_output_integrity_observation.dart';
import 'play_model_output_integrity_review.dart';
import 'play_model_output_integrity_types.dart';

/// FEATURE-025 — typed facade result (status × review matrix).
class PlayModelOutputIntegrityResult {
  factory PlayModelOutputIntegrityResult({
    required PlayModelOutputIntegrityStatus status,
    required PlayModelOutputIntegrityObservation observation,
    PlayModelOutputIntegrityReview? review,
    String? errorLabel,
  }) {
    if (status.requiresReview) {
      if (review == null) {
        throw ArgumentError('$status requires review');
      }
      if (status == PlayModelOutputIntegrityStatus.rejected &&
          review.errorCount < 1) {
        throw ArgumentError('rejected requires at least one error check');
      }
      if (status == PlayModelOutputIntegrityStatus.verified &&
          (review.errorCount > 0 || review.warningCount > 0)) {
        throw ArgumentError('verified requires review without errors/warnings');
      }
      if (status == PlayModelOutputIntegrityStatus.verifiedWithCaution &&
          (review.errorCount > 0 || review.warningCount < 1)) {
        throw ArgumentError(
          'verifiedWithCaution requires warnings and no errors',
        );
      }
    } else if (review != null) {
      throw ArgumentError('$status must not carry review');
    }
    return PlayModelOutputIntegrityResult._(
      status: status,
      review: review,
      observation: observation,
      errorLabel: errorLabel,
    );
  }

  const PlayModelOutputIntegrityResult._({
    required this.status,
    required this.review,
    required this.observation,
    this.errorLabel,
  });

  final PlayModelOutputIntegrityStatus status;
  final PlayModelOutputIntegrityReview? review;
  final PlayModelOutputIntegrityObservation observation;
  final String? errorLabel;

  bool get displayAllowed =>
      status == PlayModelOutputIntegrityStatus.verified ||
      status == PlayModelOutputIntegrityStatus.verifiedWithCaution;

  bool get displayWithCaution =>
      status == PlayModelOutputIntegrityStatus.verifiedWithCaution;

  Map<String, Object?> toDeterministicMap() => {
    'status': status.name,
    'hasReview': review != null,
    'review': review?.toDeterministicMap(),
    'observation': observation.toDeterministicMap(),
    'hasErrorLabel': errorLabel != null,
    'displayAllowed': displayAllowed,
    'causesTransmission': false,
    'rewritesContent': false,
    'persistsOutput': false,
  };
}
