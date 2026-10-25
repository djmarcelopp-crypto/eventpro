import 'whatsapp_signup_state.dart';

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
    this.returnPageUrl,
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

  /// `redirect_uri` do fluxo OAuth por redirect. Precisa estar registrada em
  /// *Valid OAuth Redirect URIs* no App Dashboard.
  final String? redirectUri;

  /// URL **HTTPS** da página estática de retorno (B2).
  ///
  /// É essa página que roda o JS SDK, recebe o `session_info` por
  /// `postMessage` — dado que a Meta **não** entrega por redirect — e o
  /// repassa ao loopback local. Sem ela só o `code` chega, e o onboarding não
  /// tem `waba_id`/`phone_number_id`.
  final String? returnPageUrl;

  /// `true` quando há o mínimo para abrir o diálogo da Meta.
  bool get isReady => appId.trim().isNotEmpty && configId.trim().isNotEmpty;

  /// `true` quando o retorno completo (com `session_info`) é possível.
  bool get canReceiveSessionInfo =>
      isReady && (returnPageUrl ?? '').trim().isNotEmpty;

  /// `redirect_uri` efetivamente usado.
  ///
  /// Quando só a página de retorno é informada, ela **é** o `redirect_uri`: a
  /// Meta volta para a mesma URL, sem query extra. Isso reduz a configuração a
  /// **uma** URL registrada — e evita o erro clássico de `redirect_uri`
  /// divergente, que a Meta recusa com "URL Blocked".
  ///
  /// Precisa ser a URL **sem** query string: a Meta anexa `?code=...` e uma
  /// query pré-existente produziria URL inválida.
  String? get effectiveRedirectUri {
    final explicit = (redirectUri ?? '').trim();
    if (explicit.isNotEmpty) return explicit;
    final page = (returnPageUrl ?? '').trim();
    return page.isEmpty ? null : page;
  }

  /// URL do diálogo de autorização do Facebook.
  ///
  /// [state] é obrigatório: protege contra resposta forjada/CSRF. O chamador
  /// deve gerar um valor imprevisível e comparar na volta.
  Uri authorizationUrl({required String state}) {
    final redirect = effectiveRedirectUri;
    return Uri.https('www.facebook.com', '/dialog/oauth', {
      'client_id': appId,
      'config_id': configId,
      'response_type': 'code',
      'override_default_response_type': 'true',
      'extras': extrasJson,
      'state': state,
      'redirect_uri': ?redirect,
    });
  }

  /// `extras` do diálogo, em JSON compacto (como a Meta espera).
  String get extrasJson =>
      '{"featureType":"$featureType",'
      '"sessionInfoVersion":"$sessionInfoVersion"}';

  /// URL da página de retorno com os parâmetros que ela precisa.
  ///
  /// Nada secreto viaja aqui: `app_id` e `config_id` são públicos, o `state` é
  /// opaco e a porta do loopback não é segredo (quem autentica o retorno é o
  /// `nonce` dentro do `state`, comparado dos dois lados).
  Uri returnPageUri({required String state}) {
    final base = Uri.parse(returnPageUrl!.trim());
    final port = WhatsAppSignupState.tryDecode(state)?.loopbackPort;
    final redirect = effectiveRedirectUri;
    return base.replace(
      queryParameters: {
        ...base.queryParameters,
        'app_id': appId,
        'config_id': configId,
        'state': state,
        'api_version': graphVersion,
        if (port != null) 'loopback_port': '$port',
        'feature_type': featureType,
        'session_info_version': sessionInfoVersion,
        // Sem isto o `FB.login` usaria a URL atual (com query) como
        // `redirect_uri`, e a Meta recusaria por não bater com a registrada.
        'redirect_uri': ?redirect,
      },
    );
  }
}
