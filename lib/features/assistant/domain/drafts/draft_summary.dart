import 'draft_types.dart';
import 'draft_validation.dart';

/// CP-4 — preview surface for a draft (fields + validations).
class DraftPreview {
  const DraftPreview({
    required this.draftId,
    required this.type,
    required this.newFields,
    required this.changedFields,
    required this.missingRequiredFields,
    required this.validation,
  });

  final String draftId;
  final DraftType type;
  final Map<String, Object?> newFields;
  final Map<String, Object?> changedFields;
  final List<String> missingRequiredFields;
  final DraftValidationResult validation;

  Map<String, Object?> toDeterministicMap() => {
    'draftId': draftId,
    'type': type.name,
    'newFields': newFields,
    'changedFields': changedFields,
    'missingRequiredFields': missingRequiredFields,
    'validation': validation.toDeterministicMap(),
    'executes': false,
  };
}

/// Compact human-readable summary of a draft proposal.
class DraftSummary {
  const DraftSummary({
    required this.headline,
    required this.typeLabel,
    required this.fieldCount,
    required this.missingCount,
    required this.validationLabel,
    this.confirmationRequired = true,
  });

  final String headline;
  final String typeLabel;
  final int fieldCount;
  final int missingCount;
  final String validationLabel;
  final bool confirmationRequired;

  Map<String, Object?> toDeterministicMap() => {
    'headline': headline,
    'type': typeLabel,
    'fieldCount': fieldCount,
    'missingCount': missingCount,
    'validation': validationLabel,
    'confirmationRequired': confirmationRequired,
    'executes': false,
  };
}
