/// Result of a pure field validation (shared by all lot validators).
class LotValidationResult {
  const LotValidationResult({this.errors = const []});

  final List<String> errors;

  bool get isValid => errors.isEmpty;
}
