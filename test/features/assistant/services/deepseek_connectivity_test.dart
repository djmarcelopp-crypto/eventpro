import 'package:eventpro/features/assistant/domain/model_provider/assistant_model.dart';
import 'package:eventpro/features/assistant/domain/model_provider/assistant_model_message.dart';
import 'package:eventpro/features/assistant/domain/model_provider/assistant_model_role.dart';
import 'package:eventpro/features/assistant/services/deepseek_assistant_model_provider.dart';
import 'package:eventpro/features/assistant/services/local_assistant_secret_provider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

// C5.2 — real connectivity probe against the secure OPPER PRO backend (Edge
// Function `djproai-model`), which owns the DeepSeek key. This test is
// intentionally separate from the deterministic suite and never depends on a
// versioned credential.
//
// It proves the first REAL conversation:
//   1. "Olá" → textual response
//   2. "Explique em uma frase o que você é." → different textual response
// A mock/local provider would answer both with the same deterministic echo.
//
// Run only when the environment is prepared, e.g.:
//   flutter test test/features/assistant/services/deepseek_connectivity_test.dart \
//     --dart-define=DJPROAI_SECRET=... \
//     --dart-define=DJPROAI_TEST_ENDPOINT=https://<project-ref>.supabase.co/functions/v1/djproai-model
void main() {
  test(
    'conversa real DeepSeek via backend seguro (2 mensagens sintéticas)',
    () async {
      const endpoint = _testEndpoint;

      final port = DeepSeekAssistantModelProvider(
        client: http.Client(),
        endpointUrl: endpoint,
        secretProvider: const LocalAssistantSecretProvider(),
      );

      final first = await port.complete(
        const AssistantModelRequest(
          messages: [
            AssistantModelMessage(
              role: AssistantModelRole.user,
              content: 'Olá',
            ),
          ],
        ),
      );
      expect(
        first.isSuccess,
        isTrue,
        reason:
            'erro estruturado: ${first.error?.code} '
            '— ${first.error?.message}',
      );
      expect(first.content, isNotEmpty);
      expect(
        first.content,
        isNot(startsWith('mock:')),
        reason: 'a resposta não pode ser um eco local',
      );

      final second = await port.complete(
        const AssistantModelRequest(
          messages: [
            AssistantModelMessage(
              role: AssistantModelRole.user,
              content: 'Olá',
            ),
            AssistantModelMessage(
              role: AssistantModelRole.user,
              content: 'Explique em uma frase o que você é.',
            ),
          ],
        ),
      );
      expect(
        second.isSuccess,
        isTrue,
        reason:
            'erro estruturado: ${second.error?.code} '
            '— ${second.error?.message}',
      );
      expect(second.content, isNotEmpty);
      expect(
        second.content,
        isNot(first.content),
        reason: 'as duas perguntas devem gerar respostas distintas',
      );
      expect(second.usage.totalTokens, greaterThan(0));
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
