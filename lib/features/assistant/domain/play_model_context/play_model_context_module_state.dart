import '../play_module_query/play_module.dart';

/// C5.9 — semantic state of one module query for the model context.
///
/// Distinct states let the LLM know exactly what OPPER PRO did this turn:
/// 1. queried + found records;
/// 2. queried + no records;
/// 3. capability not available;
/// 4. query error.
enum PlayModuleQuerySemanticState {
  queriedFound,
  queriedEmpty,
  capabilityMissing,
  queryError,
}

/// C5.9 — per-module facts forwarded to the LLM in the serialized context.
///
/// Only deterministic facts about what OPPER PRO actually executed. Never
/// exposes internal details (provider, HTTP, stack trace, tokens or secrets).
class PlayModelContextModuleState {
  const PlayModelContextModuleState({
    required this.module,
    required this.state,
    this.records = 0,
    this.windowFrom,
    this.windowTo,
  });

  final PlayModule module;
  final PlayModuleQuerySemanticState state;

  /// Number of matched records (before context truncation).
  final int records;

  final DateTime? windowFrom;
  final DateTime? windowTo;
}
