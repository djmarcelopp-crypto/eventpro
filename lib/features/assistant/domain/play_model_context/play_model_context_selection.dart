import '../play_module_query/play_module.dart';
import 'play_model_context_module_state.dart';

/// C5.3 — one allowlisted record selected for the LLM.
class PlayModelContextEntry {
  const PlayModelContextEntry({
    required this.module,
    required this.displayName,
    required this.attributes,
  });

  final PlayModule module;
  final String displayName;

  /// Already allowlisted (PII-free) attributes.
  final Map<String, String> attributes;

  Map<String, Object?> toDeterministicMap() {
    final keys = attributes.keys.toList()..sort();
    return {
      'module': module.name,
      'displayName': displayName,
      'attributes': {for (final k in keys) k: attributes[k]},
    };
  }
}

/// C5.3 — structured context selection for one model turn.
///
/// Only modules the C3 planner queried and that returned records are present
/// in [entries]. The [moduleStates] carry the semantic outcome of each queried
/// module (found / empty / capability missing / error) so the LLM knows what
/// OPPER PRO actually did. Truncation and PII filtering are surfaced
/// deterministically.
class PlayModelContextSelection {
  const PlayModelContextSelection({
    this.entries = const [],
    this.moduleStates = const [],
    this.truncatedRecords = false,
    this.truncatedChars = false,
    this.filteredPiiAttributes = 0,
    this.emptyResults = const {},
    this.windowFrom,
    this.windowTo,
    this.queryLabel,
  });

  final List<PlayModelContextEntry> entries;

  /// C5.9 — semantic outcome per module (queried/found, queried/empty,
  /// capability missing, error). Present even when no record was selected.
  final List<PlayModelContextModuleState> moduleStates;

  final bool truncatedRecords;
  final bool truncatedChars;

  /// Number of attributes dropped because they are outside the allowlist.
  final int filteredPiiAttributes;

  /// Module names that were queried but returned no records (kept truthful).
  final Set<String> emptyResults;

  /// C1 window facts for the turn (kept for the serialized context).
  final DateTime? windowFrom;
  final DateTime? windowTo;

  /// Human-friendly window label from C1 (e.g. "esta semana"), when present.
  final String? queryLabel;

  bool get isEmpty => entries.isEmpty;

  bool get hasSemanticStates => moduleStates.isNotEmpty;

  int get totalChars => entries.fold<int>(
    0,
    (sum, e) => sum + e.displayName.length + e.attributes.length * 24,
  );

  Map<String, Object?> toDeterministicMap() => {
    'entryCount': entries.length,
    'truncatedRecords': truncatedRecords,
    'truncatedChars': truncatedChars,
    'filteredPiiAttributes': filteredPiiAttributes,
    'emptyResults': emptyResults.toList()..sort(),
    'queryLabel': queryLabel,
    'moduleStates': moduleStates
        .map(
          (s) => {
            'module': s.module.name,
            'state': s.state.name,
            'records': s.records,
            'windowFrom': s.windowFrom?.toIso8601String(),
            'windowTo': s.windowTo?.toIso8601String(),
          },
        )
        .toList(),
    'entries': entries.map((e) => e.toDeterministicMap()).toList(),
  };
}
