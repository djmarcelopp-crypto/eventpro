/// FASE 1 — Agent Core role of one message in the reasoning loop.
///
/// Mirrors the OpenAI-compatible chat roles the secure backend already
/// understands, so the same normalized shape can cross the Edge Function
/// without a second contract.
enum AgentRole {
  system,
  user,
  assistant,
  tool;

  bool get isTool => this == AgentRole.tool;
}
