/// CP-1 — the DJ PRO AI's real capability catalogue.
///
/// Separate from the AI-028 tool framework (which holds the tool-calling
/// contracts with a mock executor). This layer describes **what the assistant
/// can actually do today**, so the conversation never has to guess: the
/// fallback, the debug surfaces and — later — a tool-calling loop all read from
/// the same registry.
library;

export 'play_conversational_fallback.dart';
export 'play_tool_definition.dart';
export 'play_tool_registry.dart';
