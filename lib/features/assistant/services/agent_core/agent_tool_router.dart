import '../../domain/agent_core/agent_core.dart';

/// FASE 1 — routes a tool call to its real implementation.
///
/// Exactly one handler per wire name. A name with no handler is reported as
/// `tool_not_available` instead of being silently ignored, so the reasoner can
/// never believe an unimplemented action succeeded.
class AgentToolRouter implements AgentToolExecutor {
  AgentToolRouter(List<AgentToolHandler> handlers) {
    for (final handler in handlers) {
      _handlers[handler.name] = handler;
    }
  }

  final Map<String, AgentToolHandler> _handlers = {};

  List<String> get registeredTools => _handlers.keys.toList()..sort();

  AgentToolHandler? handlerFor(String name) => _handlers[name];

  @override
  bool hasHandler(String name) => _handlers.containsKey(name);

  @override
  AgentWriteToolHandler? writeHandlerFor(String name) {
    final handler = _handlers[name];
    if (handler is AgentWriteToolHandler) return handler;
    return null;
  }

  @override
  Future<AgentToolResult> execute(
    AgentToolCall call,
    AgentToolContext context,
  ) async {
    final handler = _handlers[call.name];
    if (handler == null) {
      return AgentToolResult.failure(
        callId: call.id,
        name: call.name,
        error: 'tool_not_available',
      );
    }
    return handler.handle(call, context);
  }
}
