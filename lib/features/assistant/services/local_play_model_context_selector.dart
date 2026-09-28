import '../domain/context_memory/context_memory.dart';
import '../domain/play_model_context/play_model_context.dart';
import '../domain/play_module_query/play_module_query.dart';
import '../domain/play_query_planner/play_query_planner.dart';

/// C5.3 — deterministic context selector.
///
/// Applies the allowlist policy, per-module record cap and character bound.
/// Never selects PII attributes and never fabricates missing values.
class LocalPlayModelContextSelector implements PlayModelContextSelector {
  const LocalPlayModelContextSelector();

  @override
  PlayModelContextSelection select({
    required PlayQueryPlannerExecutionResult? execution,
    required ConversationContext context,
    required String sourceText,
  }) {
    if (execution == null || !execution.executed) {
      return const PlayModelContextSelection(emptyResults: {});
    }

    final entries = <PlayModelContextEntry>[];
    var filteredPii = 0;
    var truncatedRecords = false;
    final emptyResults = <String>{};
    final moduleStates = <PlayModelContextModuleState>[];

    for (final module in PlayModule.values) {
      final result = execution.results[module.name];
      if (result == null) {
        // A module the planner considered but could not execute → the
        // structured read capability is not available for it.
        if (execution.plan.candidateModules.contains(module.name)) {
          moduleStates.add(
            PlayModelContextModuleState(
              module: module,
              state: PlayModuleQuerySemanticState.capabilityMissing,
            ),
          );
        }
        continue;
      }
      switch (result.kind) {
        case PlayModuleQueryResultKind.found:
          moduleStates.add(
            PlayModelContextModuleState(
              module: module,
              state: PlayModuleQuerySemanticState.queriedFound,
              records: result.totalMatched > 0
                  ? result.totalMatched
                  : result.records.length,
              windowFrom: execution.plan.dateFrom,
              windowTo: execution.plan.dateTo,
            ),
          );
        case PlayModuleQueryResultKind.notFound:
          emptyResults.add(module.name);
          moduleStates.add(
            PlayModelContextModuleState(
              module: module,
              state: PlayModuleQuerySemanticState.queriedEmpty,
              windowFrom: execution.plan.dateFrom,
              windowTo: execution.plan.dateTo,
            ),
          );
        case PlayModuleQueryResultKind.capabilityDisabled:
          moduleStates.add(
            PlayModelContextModuleState(
              module: module,
              state: PlayModuleQuerySemanticState.capabilityMissing,
            ),
          );
        case PlayModuleQueryResultKind.internalFallback:
        case PlayModuleQueryResultKind.invalidRequest:
          moduleStates.add(
            PlayModelContextModuleState(
              module: module,
              state: PlayModuleQuerySemanticState.queryError,
            ),
          );
      }
      if (result.kind != PlayModuleQueryResultKind.found) continue;

      final allowed = PlayModelContextPolicy.attributesFor(module);
      var count = 0;
      for (final record in result.records) {
        if (count >= PlayModelContextPolicy.maxRecordsPerModule) {
          truncatedRecords = true;
          break;
        }
        final attributes = <String, String>{};
        for (final key in record.attributes.keys) {
          if (allowed.contains(key)) {
            attributes[key] = record.attributes[key]!;
          } else {
            filteredPii++;
          }
        }
        entries.add(
          PlayModelContextEntry(
            module: module,
            displayName: record.displayName,
            attributes: attributes,
          ),
        );
        count++;
      }
    }

    var truncatedChars = false;
    if (entries.length > 1 || entries.isNotEmpty) {
      final cap = PlayModelContextPolicy.maxContextChars;
      var total = 0;
      final kept = <PlayModelContextEntry>[];
      for (final entry in entries) {
        final estimated =
            entry.displayName.length + entry.attributes.length * 24;
        if (kept.isNotEmpty && total + estimated > cap) {
          truncatedChars = true;
          break;
        }
        total += estimated;
        kept.add(entry);
      }
      if (kept.length != entries.length) truncatedChars = true;
      entries.clear();
      entries.addAll(kept);
    }

    return PlayModelContextSelection(
      entries: List.unmodifiable(entries),
      moduleStates: List.unmodifiable(moduleStates),
      truncatedRecords: truncatedRecords,
      truncatedChars: truncatedChars,
      filteredPiiAttributes: filteredPii,
      emptyResults: Set.unmodifiable(emptyResults),
      windowFrom: execution.plan.dateFrom,
      windowTo: execution.plan.dateTo,
      queryLabel: execution.plan.dateLabel,
    );
  }
}
