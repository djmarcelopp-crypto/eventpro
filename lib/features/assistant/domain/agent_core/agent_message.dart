import 'dart:convert';

import 'agent_role.dart';
import 'agent_tool_call.dart';

/// FASE 1 — one message of the Agent Core reasoning loop.
///
/// The shape is intentionally OpenAI-compatible: the same value is serialized
/// to the secure backend and kept in the local test doubles, so the loop is
/// identical with or without a real model.
class AgentMessage {
  const AgentMessage({
    required this.role,
    this.content = '',
    this.toolCalls = const [],
    this.toolCallId,
    this.name,
  });

  final AgentRole role;
  final String content;

  /// Present on assistant messages that requested tools.
  final List<AgentToolCall> toolCalls;

  /// Present on tool messages: which call this is the result of.
  final String? toolCallId;

  /// Tool wire name on tool messages.
  final String? name;

  factory AgentMessage.system(String content) =>
      AgentMessage(role: AgentRole.system, content: content);

  factory AgentMessage.user(String content) =>
      AgentMessage(role: AgentRole.user, content: content);

  factory AgentMessage.assistant({
    String content = '',
    List<AgentToolCall> toolCalls = const [],
  }) => AgentMessage(
    role: AgentRole.assistant,
    content: content,
    toolCalls: toolCalls,
  );

  /// Structured tool observation. [data] is already a plain JSON value, so the
  /// reasoner receives data — not pre-rendered prose.
  factory AgentMessage.tool({
    required String toolCallId,
    required String name,
    required Object? data,
  }) => AgentMessage(
    role: AgentRole.tool,
    content: jsonEncode(data),
    toolCallId: toolCallId,
    name: name,
  );

  Map<String, Object?> toOpenAiMap() => {
    'role': role.name,
    'content': content,
    if (toolCalls.isNotEmpty)
      'tool_calls': [for (final call in toolCalls) call.toOpenAiMap()],
    if (toolCallId != null) 'tool_call_id': toolCallId,
    if (name != null && role.isTool) 'name': name,
  };

  Map<String, Object?> toDeterministicMap() => {
    'role': role.name,
    'contentLength': content.length,
    'toolCalls': [for (final call in toolCalls) call.toDeterministicMap()],
    'toolCallId': toolCallId,
    'name': name,
  };
}
