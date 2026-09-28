import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:eventpro/features/assistant/domain/play_synthesis/play_synthesis.dart';
import 'package:eventpro/features/assistant/services/local_play_synthesis_orchestrator.dart';

/// App composition root for the C4 synthesis layer.
///
/// Pure local synthesis — no external model is called. The orchestrator and
/// the engine are stateless, so a single instance is shared app-wide.
final playSynthesisFacadeProvider = Provider<LocalPlaySynthesisFacade>((ref) {
  return LocalPlaySynthesisFacade(
    canPlaySynthesis: true,
    engine: const LocalPlaySynthesisEngine(),
    renderer: const LocalPlaySynthesisTextRenderer(),
  );
});

/// C4 — deterministic orchestrator from pipeline structured results to a
/// natural reply input.
final playSynthesisOrchestratorProvider =
    Provider<LocalPlaySynthesisOrchestrator>((ref) {
      return const LocalPlaySynthesisOrchestrator();
    });
