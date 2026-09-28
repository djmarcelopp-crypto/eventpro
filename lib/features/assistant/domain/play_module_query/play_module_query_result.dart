import 'play_module.dart';
import 'play_module_query_analysis.dart';
import 'play_module_query_result_kind.dart';

/// Allowlisted row returned to PLAY. Never exposes the underlying ERP id.
class PlayModuleQueryRecord {
  const PlayModuleQueryRecord({
    required this.displayName,
    this.attributes = const {},
  });

  final String displayName;
  final Map<String, String> attributes;

  Map<String, Object?> toDeterministicMap() {
    final keys = attributes.keys.toList()..sort();
    return {
      'displayName': displayName,
      'attributes': {for (final k in keys) k: attributes[k]},
    };
  }
}

/// Result of a [PlayModuleQueryPort] call.
class PlayModuleQueryResult {
  const PlayModuleQueryResult({
    required this.module,
    required this.kind,
    this.records = const [],
    this.totalMatched = 0,
    this.scannedCount = 0,
    this.scanCapped = false,
    this.warnings = const [],
    this.failureMessage,
    this.analysis,
  });

  final PlayModule module;
  final PlayModuleQueryResultKind kind;
  final List<PlayModuleQueryRecord> records;
  final int totalMatched;
  final int scannedCount;
  final bool scanCapped;
  final List<String> warnings;
  final String? failureMessage;

  /// FEATURE-025 — derived analysis of this query (availability, conflicts).
  /// Null when the module/query has no analysis to offer.
  final PlayModuleQueryAnalysis? analysis;

  bool get isFound => kind == PlayModuleQueryResultKind.found;

  Map<String, Object?> toDeterministicMap() => {
    'module': module.name,
    'kind': kind.name,
    'totalMatched': totalMatched,
    'scannedCount': scannedCount,
    'scanCapped': scanCapped,
    'warnings': warnings,
    'failureMessage': failureMessage,
    if (analysis != null) 'analysis': analysis!.toDeterministicMap(),
    'records': records.map((r) => r.toDeterministicMap()).toList(),
  };
}
