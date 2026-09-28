import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:eventpro/features/assistant/services/local_play_model_orchestrator.dart';
import 'package:eventpro/features/assistant/services/play_model_orchestrator.dart';

import 'ai_model_provider_provider.dart';
import 'play_module_query_provider.dart';

/// C5.3/C5.4 — composition root for the context-aware LLM orchestrator.
///
/// Uses the AI-025 DeepSeek adapter (secure backend, key server-side) as the
/// single model port for the PLAY visual pipeline (PO decision for C5.4) and
/// reuses the C2 [playModuleQueryPortProvider]. The orchestrator is isolated
/// from the deterministic local synthesis — it drives the real LLM reply and
/// silently falls back to C4 when the provider fails.
final playModelOrchestratorProvider = Provider<PlayModelOrchestrator>((ref) {
  return LocalPlayModelOrchestrator(
    port: ref.watch(deepSeekModelProvider),
    moduleQueryPort: ref.watch(playModuleQueryPortProvider),
  );
});
