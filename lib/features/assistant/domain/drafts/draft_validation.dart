import 'draft_types.dart';

/// CP-5 — validation outcome for a draft (no side effects).
class DraftValidationResult {
  const DraftValidationResult({
    required this.severity,
    this.messages = const [],
    this.missingFields = const [],
  });

  final DraftValidationSeverity severity;
  final List<String> messages;
  final List<String> missingFields;

  bool get isOk => severity == DraftValidationSeverity.ok;
  bool get hasError => severity == DraftValidationSeverity.error;
  bool get hasWarning => severity == DraftValidationSeverity.warning;

  Map<String, Object?> toDeterministicMap() => {
    'severity': severity.labelPt,
    'messages': messages,
    'missingFields': missingFields,
    'executes': false,
  };
}
