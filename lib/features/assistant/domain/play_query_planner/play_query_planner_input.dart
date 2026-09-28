import '../../services/assistant_capabilities.dart';
import '../play_date_resolution/play_date_resolution.dart';

/// Input contract for the C3 query planner.
///
/// Carries only what upstream stages (Context Memory / C1 Date Resolution /
/// intent classifier) already produced — never repositories or ERP access.
class PlayQueryPlannerInput {
  const PlayQueryPlannerInput({
    required this.sourceText,
    required this.intentTypeName,
    this.fields = const {},
    this.dateResolution,
    required this.capabilities,
  });

  /// Effective text after context-memory enrichment (C1 input).
  final String sourceText;

  /// Classified intent type name (e.g. `checkSchedule`, `searchClient`).
  final String intentTypeName;

  /// Enriched fields from Context Memory + C1 (`client`, `event`, `dateFrom`…).
  final Map<String, Object?> fields;

  /// C1 deterministic date resolution (already resolved date window).
  final PlayDateResolution? dateResolution;

  /// Capabilities — the planner respects them and never queries a disabled
  /// module (it records the capability as unavailable in the plan).
  final AssistantCapabilities capabilities;
}
