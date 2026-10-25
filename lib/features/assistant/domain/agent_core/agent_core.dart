/// FASE 1 — Agent Core.
///
/// The reasoning loop that replaces "Dart determinístico + keywords + LLM
/// redator" with a real agent:
///
///   LINGUAGEM NATURAL → CONTEXTO → REASONER → TOOL CALLING → EXECUÇÃO →
///   RESULTADO → AVALIAÇÃO → PRÓXIMA TOOL → VERIFICAÇÃO → RESPOSTA FINAL.
///
/// The tool catalogue stays a single source of truth ([AgentToolRegistry] is an
/// adapter over `PlayToolRegistry`), the deterministic safety rules are kept as
/// policy (Write Guard) and the old pipeline remains untouched while this new
/// path is validated.
library;

export 'agent_core_engine.dart';
export 'agent_intent_memory.dart';
export 'agent_mission.dart';
export 'agent_mission_conclusion_builder.dart';
export 'agent_mission_fact_consolidator.dart';
export 'agent_message.dart';
export 'agent_observation.dart';
export 'agent_policy.dart';
export 'agent_reasoner.dart';
export 'agent_role.dart';
export 'agent_run_result.dart';
export 'agent_session.dart';
export 'agent_tool.dart';
export 'agent_tool_call.dart';
export 'agent_tool_executor.dart';
export 'agent_tool_registry.dart';
export 'agent_tool_result.dart';
export 'agent_turn.dart';
export 'agent_write_port.dart';
export 'agent_write_preview.dart';
export 'verified_write_reconciliation.dart';
