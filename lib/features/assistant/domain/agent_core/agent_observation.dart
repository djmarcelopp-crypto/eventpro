/// FASE 4C — one compact, model-facing observation kept from an earlier turn.
///
/// A follow-up like "e os equipamentos dele?" must resolve to the record the
/// previous turn discovered, without the user typing the public number again.
/// The full tool payload is not kept: only a small, scalar-only projection, so
/// the conversation prompt never grows with the record set.
///
/// This holds no business rule and selects nothing: it is a faithful, bounded
/// projection of what a tool already returned.
class AgentObservation {
  const AgentObservation({required this.tool, required this.summary});

  /// Tool wire name that produced the observation (`find_quote`).
  final String tool;

  /// Scalar-only projection of the tool payload. Nested maps are flattened with
  /// dotted keys; lists keep at most [_maxListItems] entries.
  final Map<String, Object?> summary;

  static const int _maxListItems = 4;
  static const int _maxKeys = 12;
  static const int _maxDepth = 4;

  factory AgentObservation.fromToolResult({
    required String tool,
    required Object? data,
  }) {
    final summary = <String, Object?>{};
    if (data != null) _collect(data, '', summary, 0);
    return AgentObservation(tool: tool, summary: summary);
  }

  static void _collect(
    Object? value,
    String prefix,
    Map<String, Object?> out,
    int depth,
  ) {
    if (value == null) return;
    if (value is num || value is bool) {
      if (prefix.isNotEmpty) out[prefix] = value;
      return;
    }
    if (value is String) {
      final trimmed = value.trim();
      if (prefix.isNotEmpty && trimmed.isNotEmpty) out[prefix] = trimmed;
      return;
    }
    if (depth >= _maxDepth) return;
    if (value is Map) {
      for (final entry in value.entries) {
        if (out.length >= _maxKeys) return;
        final key = prefix.isEmpty
            ? entry.key.toString()
            : '$prefix.${entry.key}';
        _collect(entry.value, key, out, depth + 1);
      }
      return;
    }
    if (value is List) {
      final items = <Map<String, Object?>>[];
      for (final raw in value.take(_maxListItems)) {
        final item = <String, Object?>{};
        _collect(raw, '', item, depth + 1);
        if (item.isNotEmpty) items.add(item);
      }
      if (items.isNotEmpty && prefix.isNotEmpty) out[prefix] = items;
    }
  }

  Map<String, Object?> toDeterministicMap() => {'tool': tool, ...summary};
}
