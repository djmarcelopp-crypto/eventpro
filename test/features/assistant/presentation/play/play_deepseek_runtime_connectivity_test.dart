import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:eventpro/app/providers/ai_model_provider_provider.dart';
import 'package:eventpro/app/providers/play_model_context_provider.dart';
import 'package:eventpro/app/providers/play_module_query_provider.dart';
import 'package:eventpro/features/assistant/domain/play_module_query/play_module_query.dart';
import 'package:eventpro/features/assistant/presentation/play/play_local_pipeline.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:eventpro/features/assistant/services/deepseek_assistant_model_provider.dart';
import 'package:eventpro/features/assistant/services/local_play_model_orchestrator.dart';

// C5.4 — real runtime validation of the DeepSeek endpoint wiring. Unlike the
// older connectivity probes (which inject `DJPROAI_TEST_ENDPOINT` straight
// into the adapter), this test exercises the ACTUAL app composition:
//
//   deepSeekModelProvider (DJPROAI_ENDPOINT + DJPROAI_SECRET via
//   --dart-define) → playModelOrchestratorProvider → PlayLocalPipeline.
//
// It runs only when the runtime configuration is prepared, e.g.:
//
//   flutter test test/features/assistant/presentation/play/play_deepseek_runtime_connectivity_test.dart \
//     --dart-define=DJPROAI_ENDPOINT=https://<project-ref>.supabase.co/functions/v1/djproai-model \
//     --dart-define=DJPROAI_SECRET=...
//
// The C2 module port is a no-op: a casual message must not touch the ERP.

class _NoOpModuleQueryPort implements PlayModuleQueryPort {
  @override
  Future<PlayModuleQueryResult> query({
    required PlayModuleQueryRequest request,
    required AssistantCapabilities capabilities,
  }) async {
    return PlayModuleQueryResult(
      module: request.module,
      kind: PlayModuleQueryResultKind.notFound,
    );
  }
}

bool _runtimePrepared() {
  const endpoint = String.fromEnvironment('DJPROAI_ENDPOINT');
  const secret = String.fromEnvironment('DJPROAI_SECRET');
  return endpoint.trim().isNotEmpty && secret.trim().isNotEmpty;
}

void main() {
  final caps = AssistantCapabilities.localPlayUi(
    demoFriendly: true,
  ).copyWith(canPlayModelContext: true, canPlayDiagnosticSurfaces: false);

  test(
    'C5.4 runtime real: "Olá, boa noite" respondido pelo DeepSeek através da '
    'composição real (sem fallback C4, sem diagnóstico técnico)',
    () async {
      final container = ProviderContainer(
        overrides: [
          playModuleQueryPortProvider.overrideWithValue(_NoOpModuleQueryPort()),
        ],
      );
      addTearDown(container.dispose);

      // A composição de runtime real: o orquestrador e o port são os mesmos
      // usados pelo app (nada de mock/registry).
      final orchestrator = container.read(playModelOrchestratorProvider);
      final deepSeek = container.read(deepSeekModelProvider);
      expect(deepSeek, isA<DeepSeekAssistantModelProvider>());
      final localOrchestrator = orchestrator as LocalPlayModelOrchestrator;
      expect(localOrchestrator.port, isA<DeepSeekAssistantModelProvider>());

      final result = await PlayLocalPipeline(
        capabilities: caps,
        moduleQueryPort: _NoOpModuleQueryPort(),
        modelOrchestrator: orchestrator,
      ).process('Olá, boa noite');

      expect(
        result.modelReplyUsed,
        isTrue,
        reason: 'a resposta real do DeepSeek deveria assumir o turno casual',
      );
      expect(result.replyText, isNotEmpty);
      expect(
        result.replyText,
        isNot(startsWith('mock:')),
        reason: 'a resposta não pode ser um eco local',
      );
      // O modelo assumiu: a síntese local (C4) permanece vazia.
      expect(result.synthesis, isNotNull);
      expect(result.synthesis!.empty, isTrue);
      expect(result.altersErp, isFalse);
      expect(result.executes, isFalse);
      // Nenhuma informação técnica chega ao chatbox.
      for (final term in [
        'DeepSeek',
        'provider',
        'HTTP',
        'http',
        'timeout',
        'latency',
        'token',
        'Bearer',
        'Exception',
        'status:',
        'missing_',
        'Interpretei como intenção',
      ]) {
        expect(
          result.replyText,
          isNot(contains(term)),
          reason: 'diagnóstico técnico não pode aparecer: "$term"',
        );
      }
    },
    skip: _runtimePrepared()
        ? false
        : 'Ambiente sem DJPROAI_ENDPOINT/DJPROAI_SECRET — não executado por '
              'configuração, não é falha.',
  );

  test(
    'C5.7 runtime real: "bom dia" respondido pelo DeepSeek sem fallback C4',
    () async {
      final container = ProviderContainer(
        overrides: [
          playModuleQueryPortProvider.overrideWithValue(_NoOpModuleQueryPort()),
        ],
      );
      addTearDown(container.dispose);

      final orchestrator = container.read(playModelOrchestratorProvider);
      final result = await PlayLocalPipeline(
        capabilities: caps,
        moduleQueryPort: _NoOpModuleQueryPort(),
        modelOrchestrator: orchestrator,
      ).process('bom dia');

      expect(
        result.modelReplyUsed,
        isTrue,
        reason: 'o DeepSeek real deve assumir o turno casual "bom dia"',
      );
      expect(result.replyText, isNotEmpty);
      expect(
        result.replyText,
        isNot(startsWith('mock:')),
        reason: 'a resposta não pode ser um eco local',
      );
      // A síntese local (C4) permanece vazia: o modelo assumiu o turno.
      expect(result.synthesis, isNotNull);
      expect(result.synthesis!.empty, isTrue);
      expect(result.altersErp, isFalse);
      expect(result.executes, isFalse);
      // Nunca as mensagens internas do fallback C4 nem diagnóstico técnico.
      for (final term in [
        'Interpretei como intenção',
        'Limitações de contexto',
        'Fontes presentes',
        'Nenhuma ação automática',
        'DeepSeek',
        'provider',
        'HTTP',
        'http',
        'timeout',
        'latency',
        'token',
        'Bearer',
        'Exception',
        'missing_',
      ]) {
        expect(
          result.replyText,
          isNot(contains(term)),
          reason: 'não pode exibir: "$term"',
        );
      }
    },
    skip: _runtimePrepared()
        ? false
        : 'Ambiente sem DJPROAI_ENDPOINT/DJPROAI_SECRET — não executado por '
              'configuração, não é falha.',
  );
}
