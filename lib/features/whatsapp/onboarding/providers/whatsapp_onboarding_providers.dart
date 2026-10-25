import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../data/whatsapp_onboarding_client.dart';
import '../models/whatsapp_onboarding_state.dart';
import '../models/whatsapp_signup_config.dart';
import '../whatsapp_embedded_signup_flow.dart';
import '../whatsapp_onboarding_controller.dart';
import '../whatsapp_registration_guard.dart';
import '../loopback_signup_launcher.dart';
import '../whatsapp_signup_launcher.dart';

/// D1.2 — configuração pública do Embedded Signup (nada secreto).
///
/// `APP_ID` é público. `CONFIG_ID` precisa ser criado no App Dashboard na
/// variação WhatsApp Embedded Signup. Sem ele a tela informa que falta
/// configuração em vez de abrir um diálogo que a Meta recusaria.
const String _signupAppId = String.fromEnvironment('WHATSAPP_SIGNUP_APP_ID');
const String _signupConfigId = String.fromEnvironment(
  'WHATSAPP_SIGNUP_CONFIG_ID',
);

/// URL de retorno **registrada no App Dashboard** em *Valid OAuth Redirect
/// URIs*. Sem ela o diálogo OAuth da Meta recusa a requisição: `redirect_uri`
/// não é opcional no fluxo por navegador (só é dispensado quando se usa o JS
/// SDK com `FB.login`, que não é o caso desta build).
const String _signupRedirectUri = String.fromEnvironment(
  'WHATSAPP_SIGNUP_REDIRECT_URI',
);

/// D1.3 — URL **HTTPS** da página estática de retorno (B2).
///
/// É essa página que roda o JS SDK, captura o `session_info` por
/// `postMessage` e repassa `state` + `code` + `session_info` ao loopback local.
/// Sem ela só o `code` chega e o onboarding não tem `waba_id`/
/// `phone_number_id`.
const String _signupReturnPageUrl = String.fromEnvironment(
  'WHATSAPP_SIGNUP_RETURN_PAGE_URL',
);
const String _onboardingEndpoint = String.fromEnvironment(
  'WHATSAPP_ONBOARDING_ENDPOINT',
);
const String _onboardingKey = String.fromEnvironment('WHATSAPP_ONBOARDING_KEY');
const String _expectedPhoneNumberId = String.fromEnvironment(
  'WHATSAPP_PHONE_NUMBER_ID',
);

final whatsappSignupConfigProvider = Provider<WhatsAppSignupConfig>((ref) {
  return WhatsAppSignupConfig(
    appId: _signupAppId,
    configId: _signupConfigId,
    redirectUri: _signupRedirectUri.isEmpty ? null : _signupRedirectUri,
    returnPageUrl: _signupReturnPageUrl.isEmpty ? null : _signupReturnPageUrl,
  );
});

final whatsappRegistrationGuardProvider = Provider<WhatsAppRegistrationGuard>(
  (ref) => WhatsAppRegistrationGuard.fromBuild(
    expectedPhoneNumberId: _expectedPhoneNumberId,
  ),
);

final whatsappOnboardingClientProvider = Provider<WhatsAppOnboardingClient>((
  ref,
) {
  final client = http.Client();
  ref.onDispose(client.close);
  return WhatsAppOnboardingClient(
    httpClient: client,
    endpoint: _onboardingEndpoint,
    apiKey: _onboardingKey,
  );
});

/// Estado da tela + controller. `autoDispose` para que sair da tela descarte a
/// tentativa em andamento em vez de manter um `state` de CSRF antigo vivo.
final whatsappOnboardingControllerProvider =
    NotifierProvider.autoDispose<
      WhatsAppOnboardingNotifier,
      WhatsAppOnboardingState
    >(WhatsAppOnboardingNotifier.new);

class WhatsAppOnboardingNotifier extends Notifier<WhatsAppOnboardingState> {
  late final WhatsAppOnboardingController _controller;
  WhatsAppSignupLauncher? _launcher;

  @override
  WhatsAppOnboardingState build() {
    final config = ref.watch(whatsappSignupConfigProvider);
    // A origem da página de retorno é o único host autorizado a falar com o
    // loopback — o relay de qualquer outra origem é recusado com 403.
    final returnOrigin = config.returnPageUrl == null
        ? null
        : Uri.parse(config.returnPageUrl!).origin;
    final launcher = LoopbackSignupLauncher(allowedRelayOrigin: returnOrigin);
    _launcher = launcher;
    _controller = WhatsAppOnboardingController(
      flow: WhatsAppEmbeddedSignupFlow(config: config),
      launcher: launcher,
      client: ref.watch(whatsappOnboardingClientProvider),
      guard: ref.watch(whatsappRegistrationGuardProvider),
      onStateChanged: (next) => state = next,
    );
    ref.onDispose(() {
      launcher.dispose();
    });
    return const WhatsAppOnboardingState();
  }

  Future<void> start() => _controller.start();

  Future<void> requestPlan({required String pin}) =>
      _controller.requestPlan(pin: pin);

  void updateConfirmation(String typed) =>
      _controller.updateConfirmation(typed);

  Future<bool> registerRealtime({
    required String typedConfirmation,
    required String pin,
  }) => _controller.registerRealtime(
    typedConfirmation: typedConfirmation,
    pin: pin,
  );

  Future<void> reset() => _controller.reset();

  /// Exposto para o teste de integração do launcher não recriar o objeto.
  WhatsAppSignupLauncher? get launcher => _launcher;
}
