import '../play_module_query/play_module_query.dart';
import '../play_query_planner/play_query_planner_execution.dart';

/// FEATURE-024 — one record the previous turn actually presented to the user.
///
/// [placeLabel] and [location] exist for LOCAL deterministic replies only. They
/// are never serialized into a model request: the C5.3 allowlist
/// (`PlayModelContextPolicy`) stays exactly as it is.
class PlayFollowUpItem {
  const PlayFollowUpItem({
    required this.title,
    this.start,
    this.end,
    this.venue,
    this.location,
  });

  final String title;
  final DateTime? start;
  final DateTime? end;
  final String? venue;

  /// Street address from the agenda record. Local replies only.
  final String? location;

  bool get hasPlace =>
      _clean(venue) != null || _clean(location) != null;

  String? get placeLabel => _clean(venue) ?? _clean(location);

  static String? _clean(String? value) {
    final trimmed = value?.trim();
    return (trimmed == null || trimmed.isEmpty) ? null : trimmed;
  }

  Map<String, Object?> toDeterministicMap() => {
    'titleLength': title.length,
    'hasStart': start != null,
    'hasEnd': end != null,
    'hasPlace': hasPlace,
    'goesToModel': false,
  };
}

/// FEATURE-024 — snapshot of the records presented in the previous turn.
///
/// Built from the deterministic execution (C2 results) instead of from whichever
/// component wrote the reply. That distinction is the whole point: when the real
/// model answers, C4 synthesis never runs, so the previously presented items were
/// lost and anaphoric follow-ups ("qual é o primeiro?", "onde é o aniversário?")
/// fell back to a generic clarification question.
class PlayFollowUpContext {
  const PlayFollowUpContext({
    this.items = const [],
    this.moduleId,
    this.moduleLabelPt,
    this.dateLabel,
    this.lastReferencedIndex,
    this.resolvedAnswer,
  });

  final List<PlayFollowUpItem> items;

  /// Module of the presented records, e.g. `agenda`.
  final String? moduleId;
  final String? moduleLabelPt;

  /// Human window the records belong to, e.g. `hoje`.
  final String? dateLabel;

  /// Item the conversation is currently about (set when a follow-up resolves an
  /// ordinal). Enables "que horas termina?" right after "qual é o primeiro?".
  final int? lastReferencedIndex;

  /// FEATURE-025 — a deterministic answer produced by the caller after querying
  /// the agenda tools (used by the "what comes after this event?" follow-up,
  /// which cannot be answered from the presented page alone).
  final String? resolvedAnswer;

  bool get isEmpty => items.isEmpty;

  PlayFollowUpItem? itemAt(int index) {
    if (index < 0 || index >= items.length) return null;
    return items[index];
  }

  PlayFollowUpItem? get lastReferenced => lastReferencedIndex == null
      ? null
      : itemAt(lastReferencedIndex!);

  PlayFollowUpContext withLastReferenced(int index) => PlayFollowUpContext(
    items: items,
    moduleId: moduleId,
    moduleLabelPt: moduleLabelPt,
    dateLabel: dateLabel,
    lastReferencedIndex: index,
    resolvedAnswer: resolvedAnswer,
  );

  /// FEATURE-025 — carries the tool-grounded answer for this turn only.
  PlayFollowUpContext withResolvedAnswer(String answer) => PlayFollowUpContext(
    items: items,
    moduleId: moduleId,
    moduleLabelPt: moduleLabelPt,
    dateLabel: dateLabel,
    lastReferencedIndex: lastReferencedIndex,
    resolvedAnswer: answer,
  );

  /// Deterministic projection of the executed query. Null when the turn
  /// presented no real record (nothing to follow up on).
  static PlayFollowUpContext? fromExecution(
    PlayQueryPlannerExecutionResult? execution,
  ) {
    if (execution == null || !execution.executed) return null;

    final items = <PlayFollowUpItem>[];
    String? moduleId;
    for (final moduleName in execution.sequence) {
      final result = execution.results[moduleName];
      if (result == null || result.kind != PlayModuleQueryResultKind.found) {
        continue;
      }
      if (result.records.isEmpty) continue;
      moduleId ??= moduleName;
      for (final record in result.records) {
        items.add(_itemFor(moduleName, record));
      }
    }
    if (items.isEmpty) return null;

    return PlayFollowUpContext(
      items: List.unmodifiable(items),
      moduleId: moduleId,
      moduleLabelPt: _labelFor(moduleId),
      dateLabel: execution.plan.dateLabel,
    );
  }

  static PlayFollowUpItem _itemFor(
    String moduleName,
    PlayModuleQueryRecord record,
  ) {
    return PlayFollowUpItem(
      title: record.displayName,
      start: _date(record.attributes['startIso']),
      end: _date(record.attributes['endIso']),
      venue: record.attributes['venue'],
      location: record.attributes['localAddress'],
    );
  }

  static String? _labelFor(String? moduleId) {
    if (moduleId == null) return null;
    for (final module in PlayModule.values) {
      if (module.name == moduleId) return module.labelPt;
    }
    return null;
  }

  static DateTime? _date(String? iso) {
    if (iso == null || iso.trim().isEmpty) return null;
    return DateTime.tryParse(iso.trim());
  }
}
