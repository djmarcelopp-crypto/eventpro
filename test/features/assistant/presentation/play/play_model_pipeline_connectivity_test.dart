import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'package:eventpro/features/assistant/domain/model_provider/assistant_model.dart';
import 'package:eventpro/features/assistant/domain/model_provider/assistant_model_provider_port.dart';
import 'package:eventpro/features/assistant/domain/play_module_query/play_module_query.dart';
import 'package:eventpro/features/assistant/presentation/play/play_local_pipeline.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:eventpro/features/assistant/services/deepseek_assistant_model_provider.dart';
import 'package:eventpro/features/assistant/services/local_assistant_secret_provider.dart';
import 'package:eventpro/features/assistant/services/local_play_model_orchestrator.dart';

// C5.4 — real connectivity probe for the PLAY pipeline with the REAL LLM
// reply active (canPlayModelContext). Runs only when the secure backend
// environment is prepared, e.g.:
//
//   flutter test test/features/assistant/presentation/play/play_model_pipeline_connectivity_test.dart \
//     --dart-define=DJPROAI_SECRET=... \
//     --dart-define=DJPROAI_TEST_ENDPOINT=https://<project-ref>.supabase.co/functions/v1/djproai-model
//
// It proves, through the full PLAY pipeline:
//   1. "Olá" is answered naturally by the real DeepSeek (no mock echo).
//   2. "Quais compromissos tenho amanhã?" uses the allowlisted SYNTHETIC
//      OPPER PRO context (no real ERP data, no PII) on the wire.
// All records below are fictional — never real ERP data.

class _SyntheticModuleQueryPort implements PlayModuleQueryPort {
  final List<PlayModuleQueryRequest> requests = [];

  @override
  Future<PlayModuleQueryResult> query({
    required PlayModuleQueryRequest request,
    required AssistantCapabilities capabilities,
  }) async {
    requests.add(request);
    switch (request.module) {
      case PlayModule.agenda:
        return PlayModuleQueryResult(
          module: PlayModule.agenda,
          kind: PlayModuleQueryResultKind.found,
          records: const [
            PlayModuleQueryRecord(
              displayName: 'Festa Sintética Alfa',
              attributes: {
                'title': 'Festa Sintética Alfa',
                'kind': 'festa',
                'startIso': '2026-08-24T20:00:00',
                // PII-like — must never be selected nor transmitted.
                'localAddress': 'Av. Fictícia, 123',
                'notes': 'nota interna sintética',
              },
            ),
          ],
        );
      case PlayModule.quote:
        return PlayModuleQueryResult(
          module: PlayModule.quote,
          kind: PlayModuleQueryResultKind.found,
          records: const [
            PlayModuleQueryRecord(
              displayName: 'ORC-SINT-0001',
              attributes: {
                'number': 'ORC-SINT-0001',
                'status': 'draft',
                'clientDisplayName': 'Cliente Fictício',
                'eventName': 'Festa Sintética Alfa',
                'eventDateIso': '2026-08-24',
                'totalCents': '1250000',
                'supplierName': 'Fornecedor Fictício',
              },
            ),
          ],
        );
      default:
        return PlayModuleQueryResult(
          module: request.module,
          kind: PlayModuleQueryResultKind.notFound,
        );
    }
  }
}

/// Decorator that records the exact request handed to the wire.
class _RecordingPort implements AssistantModelProviderPort {
  _RecordingPort(this._inner);

  final AssistantModelProviderPort _inner;
  AssistantModelRequest? lastRequest;

  @override
  Future<AssistantModelResponse> complete(AssistantModelRequest request) async {
    lastRequest = request;
    return _inner.complete(request);
  }

  @override
  Stream<AssistantModelResponse> stream(AssistantModelRequest request) =>
      _inner.stream(request);

  @override
  Future<int> countTokens(AssistantModelRequest request) =>
      _inner.countTokens(request);

  @override
  bool supportsVision() => _inner.supportsVision();

  @override
  bool supportsAudio() => _inner.supportsAudio();

  @override
  bool supportsTools() => _inner.supportsTools();

  @override
  bool supportsJson() => _inner.supportsJson();

  @override
  Future<AssistantModelProviderHealth> health() => _inner.health();
}

void main() {
  final caps = AssistantCapabilities.localPlayUi(
    demoFriendly: true,
  ).copyWith(canPlayModelContext: true);

  test(
    'PLAY real: "Olá" respondido pelo DeepSeek no chatbox (sem eco local)',
    () async {
      const endpoint = _testEndpoint;
      final recording = _RecordingPort(
        DeepSeekAssistantModelProvider(
          client: http.Client(),
          endpointUrl: endpoint,
          secretProvider: const LocalAssistantSecretProvider(),
        ),
      );
      final modulePort = _SyntheticModuleQueryPort();
      final result = await PlayLocalPipeline(
        capabilities: caps,
        moduleQueryPort: modulePort,
        modelOrchestrator: LocalPlayModelOrchestrator(
          port: recording,
          moduleQueryPort: modulePort,
        ),
        clock: () => DateTime(2026, 8, 23, 12),
      ).process('Olá');

      expect(
        result.modelReplyUsed,
        isTrue,
        reason: 'a resposta real do modelo deveria assumir o turno',
      );
      expect(result.replyText, isNotEmpty);
      expect(
        result.replyText,
        isNot(startsWith('mock:')),
        reason: 'a resposta não pode ser um eco local',
      );
      // Sem diagnóstico técnico na resposta que chega ao chatbox.
      for (final term in [
        'DeepSeek',
        'provider',
        'HTTP',
        'timeout',
        'latency',
        'token',
        'Bearer',
        'Exception',
      ]) {
        expect(result.replyText, isNot(contains(term)));
      }
      expect(recording.lastRequest, isNotNull);
      expect(recording.lastRequest!.messages, isNotEmpty);
    },
    skip: _environmentPrepared()
        ? false
        : 'Ambiente sem endpoint/credencial de teste — não executado por '
              'configuração, não é falha.',
  );

  test(
    'PLAY real: "Quais compromissos tenho amanhã?" usa o contexto sintético '
    'allowlisted (sem PII no request)',
    () async {
      const endpoint = _testEndpoint;
      final recording = _RecordingPort(
        DeepSeekAssistantModelProvider(
          client: http.Client(),
          endpointUrl: endpoint,
          secretProvider: const LocalAssistantSecretProvider(),
        ),
      );
      final modulePort = _SyntheticModuleQueryPort();
      final result = await PlayLocalPipeline(
        capabilities: caps,
        moduleQueryPort: modulePort,
        modelOrchestrator: LocalPlayModelOrchestrator(
          port: recording,
          moduleQueryPort: modulePort,
        ),
        clock: () => DateTime(2026, 8, 23, 12),
      ).process('Quais compromissos tenho amanhã?');

      expect(
        result.modelReplyUsed,
        isTrue,
        reason: 'a resposta real do modelo deveria assumir o turno',
      );
      expect(result.replyText, isNotEmpty);
      expect(
        result.replyText,
        isNot(startsWith('mock:')),
        reason: 'a resposta não pode ser um eco local',
      );

      // C1 resolveu a data natural.
      expect(result.dateResolution, isNotNull);
      expect(result.dateResolution!.resolved, isTrue);
      expect(result.dateResolution!.label, contains('24/08/2026'));

      // O contexto sintético allowlisted alimentou o turno (a frase planeja
      // consulta de agenda; o registro de orçamento fica como prova de que
      // dados não-planejados nunca são enviados).
      final selection = result.modelSelection;
      expect(selection, isNotNull);
      expect(selection!.entries, isNotEmpty);
      expect(
        selection.entries.map((e) => e.displayName),
        contains('Festa Sintética Alfa'),
      );
      expect(selection.filteredPiiAttributes, greaterThan(0));

      // A requisição no fio carrega o contexto e nenhum atributo PII-like.
      final request = recording.lastRequest;
      expect(request, isNotNull);
      final serialized = request!.messages.map((m) => m.content).join('\n');
      expect(serialized, contains('Festa Sintética Alfa'));
      for (final pii in [
        'Av. Fictícia',
        'nota interna sintética',
        'Fornecedor Fictício',
        'Cliente Fictício',
      ]) {
        expect(serialized, isNot(contains(pii)));
      }

      // Sem diagnóstico técnico na resposta que chega ao chatbox.
      for (final term in [
        'DeepSeek',
        'provider',
        'HTTP',
        'timeout',
        'latency',
        'Bearer',
        'Exception',
      ]) {
        expect(result.replyText, isNot(contains(term)));
      }
    },
    skip: _environmentPrepared()
        ? false
        : 'Ambiente sem endpoint/credencial de teste — não executado por '
              'configuração, não é falha.',
  );
}

/// Endpoint da Edge Function `djproai-model` usado pelos testes de rede.
///
/// O nome dedicado (`DJPROAI_TEST_ENDPOINT`) continua valendo; o fallback
/// cobre o nome já adotado pela configuração local (`env.beta.json` →
/// `DJPROAI_ENDPOINT`). Sem o fallback, estes testes ficavam permanentemente
/// "skipados" por configuração — aparência de cobertura sem executar nada.
const String _testEndpoint = String.fromEnvironment(
  'DJPROAI_TEST_ENDPOINT',
  defaultValue: String.fromEnvironment('DJPROAI_ENDPOINT'),
);

bool _environmentPrepared() {
  const secret = String.fromEnvironment('DJPROAI_SECRET');
  return _testEndpoint.isNotEmpty && secret.isNotEmpty;
}
