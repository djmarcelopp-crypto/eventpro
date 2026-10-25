/// C5.3 — PLAY model context: deterministic selection and serialization of
/// real OPPER PRO context for the LLM (AI Orchestrator bridge).
///
/// Pure domain, no HTTP, no repositories, no widgets. Reuses the structured
/// output already produced by C1–C4. Never selects PII; never fabricates data.
library;

export 'play_model_context_module_state.dart';
export 'play_model_context_policy.dart';
export 'play_model_context_selection.dart';
export 'play_model_context_selector.dart';
export 'play_model_request_builder.dart';
