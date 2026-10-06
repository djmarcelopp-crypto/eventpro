import 'dart:convert';

/// FASE 1 — Agent Core tool call, as produced by the reasoner.
///
/// Carries the wire name the model called plus the already-decoded arguments.
/// It is a pure value: holding it executes nothing.
class AgentToolCall {
  const AgentToolCall({
    required this.id,
    required this.name,
    this.arguments = const {},
  });

  /// Provider-side identifier, echoed back on the tool result message.
  final String id;

  /// Snake-case wire name (`create_event`), matching [AgentTool.name].
  final String name;

  /// Decoded JSON arguments.
  final Map<String, Object?> arguments;

  String? stringArg(String key) {
    final value = arguments[key];
    if (value == null) return null;
    final text = value.toString().trim();
    return text.isEmpty ? null : text;
  }

  /// Reads an integer argument the provider may have sent as a number or as a
  /// numeric string ("5"). Returns null when absent or not a whole number, so a
  /// malformed value never becomes a silent zero.
  int? intArg(String key) {
    final value = arguments[key];
    if (value is int) return value;
    if (value is num) {
      return value == value.roundToDouble() ? value.toInt() : null;
    }
    if (value is String) {
      final parsed = int.tryParse(value.trim());
      if (parsed != null) return parsed;
      final asDouble = double.tryParse(value.trim());
      if (asDouble != null && asDouble == asDouble.roundToDouble()) {
        return asDouble.toInt();
      }
    }
    return null;
  }

  /// Parses the OpenAI-compatible `tool_calls[i]` shape used by the secure
  /// backend: `{ id, type, function: { name, arguments } }`, where
  /// `arguments` is a JSON **string**.
  static AgentToolCall? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final map = raw.cast<String, Object?>();
    final function = map['function'];
    if (function is! Map) return null;
    final fn = function.cast<String, Object?>();
    final name = (fn['name'] as String?)?.trim();
    if (name == null || name.isEmpty) return null;
    final id = (map['id'] as String?)?.trim();
    return AgentToolCall(
      id: (id == null || id.isEmpty) ? 'call-$name' : id,
      name: name,
      arguments: decodeArguments(fn['arguments']),
    );
  }

  /// Decodes an arguments payload that may arrive as a JSON string (the
  /// vendor shape), as an already-decoded map (local reasoners / tests), or
  /// absent (a tool with no parameters).
  static Map<String, Object?> decodeArguments(Object? raw) {
    if (raw == null) return const {};
    if (raw is Map) return raw.cast<String, Object?>();
    if (raw is String) {
      final trimmed = raw.trim();
      if (trimmed.isEmpty) return const {};
      try {
        final decoded = jsonDecode(trimmed);
        if (decoded is Map) return decoded.cast<String, Object?>();
      } catch (_) {
        return const {};
      }
    }
    return const {};
  }

  /// The vendor shape (`OpenAI`/`DeepSeek`): `function.arguments` is a JSON
  /// **string**, not an object. The assistant message that carries the tool call
  /// is echoed back to the provider on the follow-up request, so it has to be
  /// byte-identical to what the API accepts — an object is rejected as an
  /// invalid request, which would abort the loop before the tool result ever
  /// reaches the model. [decodeArguments] already reads both shapes, so the
  /// round-trip stays lossless.
  Map<String, Object?> toOpenAiMap() => {
    'id': id,
    'type': 'function',
    'function': {'name': name, 'arguments': jsonEncode(arguments)},
  };

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'name': name,
    'argumentKeys': arguments.keys.toList()..sort(),
  };
}
