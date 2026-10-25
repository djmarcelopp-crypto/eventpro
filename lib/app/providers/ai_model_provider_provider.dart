import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:eventpro/core/lookup/providers/http_client_provider.dart';
import 'package:eventpro/features/assistant/domain/model_provider/assistant_model_provider_port.dart';
import 'package:eventpro/features/assistant/domain/model_provider/assistant_provider_registry.dart';
import 'package:eventpro/features/assistant/services/deepseek_assistant_model_provider.dart';
import 'package:eventpro/features/assistant/services/local_assistant_provider_registry.dart';
import 'package:eventpro/features/assistant/services/local_assistant_secret_provider.dart';
import 'package:eventpro/features/assistant/services/local_mock_model_provider.dart';

/// C5.1 — composition root for the AI model provider layer.
///
/// The registry defaults to the deterministic local mock so the app stays
/// fully functional while no secure backend is configured. The DeepSeek
/// adapter is intentionally NOT registered by default in C5.1: no secure
/// backend/credential exists yet, and wiring it would surface structured
/// errors on every call. Registration happens in C5.2 (first real
/// conversation) behind the same [AssistantProviderRegistry] contract.
final assistantModelRegistryProvider = Provider<AssistantProviderRegistry>((
  ref,
) {
  final registry = LocalAssistantProviderRegistry();
  registry.register(LocalMockProvider.registration());
  return registry;
});

/// C5.4 — runtime endpoint for the DeepSeek Edge Function `djproai-model`.
///
/// Read from `--dart-define=DJPROAI_ENDPOINT=...` at compile time. The URL is
/// the public Supabase Edge Function; it is not a secret — the function
/// authorizes with the server-side `DEEPSEEK_API_KEY` plus the
/// `DJPROAI_SECRET` bearer token (which itself never enters the source).
/// No default is hardcoded so the app fails closed (`missing_endpoint`) when
/// a deployment does not configure it — same deterministic contract the tests
/// exercise. `DJPROAI_SECRET` stays exclusively in the secret provider.
const String _deepSeekEndpointUrl = String.fromEnvironment('DJPROAI_ENDPOINT');

/// DeepSeek adapter ready for C5.2 registration. Talks to the secure
/// OPPER PRO backend endpoint; the key lives server-side, never in the app.
final deepSeekModelProvider = Provider<AssistantModelProviderPort>((ref) {
  return DeepSeekAssistantModelProvider(
    client: ref.watch(httpClientProvider),
    secretProvider: const LocalAssistantSecretProvider(),
    endpointUrl: _deepSeekEndpointUrl,
  );
});
