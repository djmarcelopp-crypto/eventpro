import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'package:eventpro/features/assistant/domain/context_memory/context_history.dart';
import 'package:eventpro/features/assistant/domain/context_memory/conversation_context.dart';
import 'package:eventpro/features/assistant/domain/context_memory/session_context.dart';
import 'package:eventpro/features/assistant/domain/model_provider/assistant_model.dart';
import 'package:eventpro/features/assistant/domain/model_provider/assistant_model_provider_port.dart';
import 'package:eventpro/features/assistant/domain/play_module_query/play_module_query.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:eventpro/features/assistant/services/deepseek_assistant_model_provider.dart';
import 'package:eventpro/features/assistant/services/local_assistant_secret_provider.dart';
import 'package:eventpro/features/assistant/services/local_play_model_orchestrator.dart';

// C5.3 — real connectivity probe for the AI Orchestrator with SYNTHETIC
// OPPER PRO context (no real ERP data and no PII). Runs only when the secure
// backend environment is prepared, e.g.:
//
//   flutter test test/features/assistant/services/play_model_context_connectivity_test.dart \
//     --dart-define=DJPROAI_SECRET=... \
//     --dart-define=DJPROAI_TEST_ENDPOINT=https://<project-ref>.supabase.co/functions/v1/djproai-model
//
// It proves: (1) the C1→C3→C2→selector→builder→DeepSeek chain works end to
// end, (2) the request sent to the backend carries the allowlisted context and
// (3) no PII-like attribute reaches the wire.

/// Synthetic read-only C2 port — fictional records only, never real ERP data.
class _SyntheticModuleQueryPort implements PlayModuleQueryPort {
  @override
  Future<PlayModuleQueryResult> query({
    required PlayModuleQueryRequest request,
    required AssistantCapabilities capabilities,
  }) async {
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
                // PII-like fields that must NEVER be selected.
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
  test(
    'orquestrador envia contexto sintético allowlisted ao DeepSeek real '
    '(sem PII na requisição)',
    () async {
      const endpoint = _testEndpoint;

      final recording = _RecordingPort(
        DeepSeekAssistantModelProvider(
          client: http.Client(),
          endpointUrl: endpoint,
          secretProvider: const LocalAssistantSecretProvider(),
        ),
      );
      final orchestrator = LocalPlayModelOrchestrator(
        port: recording,
        moduleQueryPort: _SyntheticModuleQueryPort(),
        clock: () => DateTime(2026, 8, 23, 12),
      );

      final turn = await orchestrator.run(
        sourceText:
            'Quais são os compromissos da agenda amanhã e qual o total do '
            'orçamento associado?',
        capabilities: AssistantCapabilities.localPlayUi(),
        context: ConversationContext(
          session: SessionContext(
            sessionId: 'c5.3-synthetic',
            updatedAt: DateTime.utc(2026, 8, 23, 12),
          ),
          history: const ContextHistory(),
        ),
        intentTypeName: 'checkSchedule',
      );

      expect(
        turn.response.isSuccess,
        isTrue,
        reason:
            'erro estruturado: ${turn.response.error?.code} '
            '— ${turn.response.error?.message}',
      );
      expect(turn.response.content, isNotEmpty);
      expect(
        turn.response.content,
        isNot(startsWith('mock:')),
        reason: 'a resposta não pode ser um eco local',
      );

      // O contexto selecionado contém os registros sintéticos allowlisted.
      expect(turn.selection.entries, isNotEmpty);
      expect(
        turn.selection.entries.map((e) => e.displayName),
        contains('Festa Sintética Alfa'),
      );
      expect(
        turn.selection.entries.map((e) => e.displayName),
        contains('ORC-SINT-0001'),
      );

      // Nenhum atributo PII-like foi selecionado.
      expect(turn.selection.filteredPiiAttributes, greaterThan(0));
      for (final entry in turn.selection.entries) {
        for (final pii in ['localAddress', 'notes', 'supplierName']) {
          expect(
            entry.attributes.keys,
            isNot(contains(pii)),
            reason: 'atributo $pii não pode ser selecionado',
          );
        }
      }

      // A requisição no fio também não carrega PII-like.
      final request = recording.lastRequest;
      expect(request, isNotNull);
      final serialized = request!.messages.map((m) => m.content).join('\n');
      expect(serialized, contains('Festa Sintética Alfa'));
      for (final pii in [
        'Av. Fictícia',
        'nota interna sintética',
        'Fornecedor Fictício',
      ]) {
        expect(serialized, isNot(contains(pii)));
      }

      expect(turn.response.usage.totalTokens, greaterThan(0));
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
/// `DJPROAI_ENDPOINT`). Sem o fallback, este teste ficava permanentemente
/// "skipado" por configuração — aparência de cobertura sem executar nada.
const String _testEndpoint = String.fromEnvironment(
  'DJPROAI_TEST_ENDPOINT',
  defaultValue: String.fromEnvironment('DJPROAI_ENDPOINT'),
);

bool _environmentPrepared() {
  const secret = String.fromEnvironment('DJPROAI_SECRET');
  return _testEndpoint.isNotEmpty && secret.isNotEmpty;
}
