/// FASE 1 — whether an Agent Core tool observes the ERP or changes it.
///
/// Mirrors the product rule already encoded in `PlayToolKind`: reads may run
/// directly, writes must be confirmed and then verified by a read-back.
enum AgentToolKind {
  read,
  write;

  bool get isWrite => this == AgentToolKind.write;
}

/// FASE 1 — one tool the Agent Core reasoner may call.
///
/// Built from the single source of truth (`PlayToolRegistry`), never from a
/// second catalogue. The JSON Schema is the one already declared there.
class AgentTool {
  const AgentTool({
    required this.name,
    required this.description,
    required this.kind,
    this.parameters = const {},
    this.catalogId = '',
  });

  /// Snake-case wire name the model calls (`create_event`).
  final String name;

  /// Internal catalogue id (`agenda.createEvent`), for traceability.
  final String catalogId;

  final String description;
  final AgentToolKind kind;

  /// JSON-schema shaped parameters, exactly as declared in the catalogue.
  final Map<String, Object?> parameters;

  /// OpenAI-compatible function definition sent to the provider.
  Map<String, Object?> toFunctionSchema() => {
    'type': 'function',
    'function': {
      'name': name,
      'description': description,
      'parameters': parameters.isEmpty
          ? {'type': 'object', 'properties': const {}}
          : parameters,
    },
  };

  Map<String, Object?> toDeterministicMap() => {
    'name': name,
    'catalogId': catalogId,
    'kind': kind.name,
    'description': description,
    'parameterKeys':
        ((parameters['properties'] as Map?)?.keys.toList() ?? const <String>[])
          ..sort(),
  };
}
