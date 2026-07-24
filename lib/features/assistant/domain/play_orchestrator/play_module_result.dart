import 'play_module_id.dart';

/// FEATURE-010 — read-only result of one module consultation.
class PlayModuleResult {
  const PlayModuleResult({
    required this.module,
    required this.ok,
    required this.durationMs,
    this.summary,
    this.detailLines = const [],
    this.errorLabel,
  });

  final PlayModuleId module;
  final bool ok;
  final int durationMs;
  final String? summary;
  final List<String> detailLines;
  final String? errorLabel;

  Map<String, Object?> toDeterministicMap() => {
    'module': module.id,
    'ok': ok,
    'durationMs': durationMs,
    'summary': summary,
    'detailCount': detailLines.length,
    'errorLabel': errorLabel,
    'altersErp': false,
    'executes': false,
  };
}
