import '../../services/assistant_capabilities.dart';
import '../tool_registry/play_tool_definition.dart';
import '../tool_registry/play_tool_registry.dart';
import 'agent_tool.dart';

/// FASE 1 — Agent Core view of the tool catalogue.
///
/// This is an **adapter**, not a second catalogue: `PlayToolRegistry` remains
/// the single source of truth for what the DJ can do, and the JSON Schemas the
/// reasoner receives are the ones already declared there. Nothing is added,
/// renamed or duplicated here — a tool that is not in the catalogue cannot be
/// offered to the model.
class AgentToolRegistry {
  const AgentToolRegistry({this.catalogue = const PlayToolRegistry()});

  final PlayToolRegistry catalogue;

  /// Tools currently enabled by the capability switches, as agent tools.
  List<AgentTool> enabled({
    required AssistantCapabilities capabilities,
  }) => [
    for (final definition in catalogue.enabledFor(capabilities))
      fromDefinition(definition),
  ];

  /// Every catalogue tool, regardless of capability (for debug/tests).
  List<AgentTool> all() => [
    for (final definition in PlayToolRegistry.tools) fromDefinition(definition),
  ];

  AgentTool? byName(String name) {
    for (final definition in PlayToolRegistry.tools) {
      if (definition.wireName == name) return fromDefinition(definition);
    }
    return null;
  }

  bool isWrite(String name) {
    for (final definition in PlayToolRegistry.tools) {
      if (definition.wireName == name) return definition.kind.isWrite;
    }
    return false;
  }

  static AgentTool fromDefinition(PlayToolDefinition definition) => AgentTool(
    name: definition.wireName,
    catalogId: definition.id,
    description: definition.description,
    kind: definition.kind.isWrite ? AgentToolKind.write : AgentToolKind.read,
    parameters: definition.parameters,
  );
}
