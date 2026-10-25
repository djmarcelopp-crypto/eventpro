/// D1.2 — configuração do Embedded Signup v4 (Coexistence) da Meta.
///
/// Nada aqui é segredo: `appId` é público, `configId` é o identificador da
/// configuração de login criada no App Dashboard. O `APP_SECRET` **nunca**
/// chega ao aplicativo — a troca de `code` por token acontece na Edge Function
/// `whatsapp-onboarding`.
///
/// `featureType: whatsapp_business_app_onboarding` é o que liga o fluxo de
/// **Coexistence**: o número continua funcionando no WhatsApp Business App do
/// celular e passa a existir também na Cloud API.
class WhatsAppSignupConfig {
  const WhatsAppSignupConfig({
    required this.appId,
    required this.configId,
    this.graphVersion = 'v26.0',
    this.featureType = coexistenceFeatureType,
    this.sessionInfoVersion = '3',
    this.redirectUri,
  });

  /// Feature type oficial para Coexistence com o WhatsApp Business App.
  static const coexistenceFeatureType = 'whatsapp_business_app_onboarding';

  /// Meta App ID (público — aparece na URL de autorização).
  final String appId;

  /// `config_id` da configuração de login com a variação WhatsApp Embedded
  /// Signup. Sem ele a Meta não abre o fluxo de onboarding.
  final String configId;

  final String graphVersion;
  final String featureType;
  final String sessionInfoVersion;
  final String? redirectUri;

  /// `true` quando há o mínimo para abrir o diálogo da Meta.
  bool get isReady => appId.trim().isNotEmpty && configId.trim().isNotEmpty;

  /// URL do diálogo de autorização do Facebook (`FB.login` no JS SDK usa os
  /// mesmos parâmetros quando aberto fora do SDK).
  ///
  /// [state] é obrigatório: protege contra resposta forjada/CSRF. O chamador
  /// deve gerar um valor imprevisível e comparar na volta.
  Uri authorizationUrl({required String state}) {
    final extras = '{"featureType":"$featureType",'
        '"sessionInfoVersion":"$sessionInfoVersion"}';
    return Uri.https('www.facebook.com', '/dialog/oauth', {
      'client_id': appId,
      'config_id': configId,
      'response_type': 'code',
      'override_default_response_type': 'true',
      'extras': extras,
      'state': state,
      if (redirectUri != null && redirectUri!.isNotEmpty)
        'redirect_uri': redirectUri!,
    });
  }
}
