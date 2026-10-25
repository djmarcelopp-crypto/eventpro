/// D1.2 — retorno do diálogo de Embedded Signup, independente de como ele foi
/// aberto (WebView com JS SDK ou navegador do sistema com callback local).
///
/// A UI nunca fala com a Meta diretamente: só recebe este objeto e o entrega ao
/// fluxo, que valida `state`/`code`/`sessionInfo` antes de qualquer chamada.
class WhatsAppSignupCallback {
  const WhatsAppSignupCallback({
    required this.state,
    required this.code,
    required this.rawSessionInfo,
    this.error,
    this.errorDescription,
  });

  final String state;
  final String? code;

  /// JSON do `sessionInfo` (postMessage no WebView ou `session_info` no
  /// callback local). String crua: o parser é quem decide se serve.
  final String rawSessionInfo;

  /// `error` devolvido pelo diálogo (ex.: `access_denied` quando o usuário
  /// cancela). Nunca tratado como sucesso.
  final String? error;
  final String? errorDescription;

  bool get wasCancelled =>
      error == 'access_denied' || error == 'user_cancelled';
}

/// D1.2 — como o diálogo de Embedded Signup é aberto.
///
/// Existe para separar "abrir a janela" (depende de plataforma) de "validar o
/// retorno" (puro e testável). A implementação para desktop usa o navegador do
/// sistema com callback em `127.0.0.1`; a versão WebView/JS SDK entra atrás da
/// mesma interface quando a dependência for aprovada.
abstract class WhatsAppSignupLauncher {
  /// Reserva o recurso local **antes** de montar a URL do diálogo (B3).
  ///
  /// A ordem importa: a página de retorno precisa saber a porta do loopback, e
  /// a porta só existe depois do `bind`. Chamar isto primeiro e usar o valor
  /// devolvido em `WhatsAppEmbeddedSignupFlow.begin(loopbackPort:)` é o que
  /// evita porta fixa, colisão e `redirect_uri` desatualizada.
  ///
  /// Devolve `null` quando a implementação não usa loopback (WebView/JS SDK).
  /// Idempotente: chamar duas vezes devolve a mesma porta.
  Future<int?> prepare();

  /// Abre o diálogo e espera o retorno. Deve lançar [WhatsAppSignupLaunchError]
  /// quando não for possível abrir, e [WhatsAppSignupTimeout] quando o usuário
  /// não concluir dentro do prazo.
  Future<WhatsAppSignupCallback> launch(Uri authorizationUrl);

  /// Encerra qualquer recurso aberto (servidor local, janela).
  Future<void> dispose();
}

/// D1.2 — falha ao abrir o diálogo (navegador ausente, porta ocupada...).
class WhatsAppSignupLaunchError implements Exception {
  const WhatsAppSignupLaunchError(this.reason);

  final String reason;

  @override
  String toString() => 'WhatsAppSignupLaunchError($reason)';
}

/// D1.2 — o retorno não chegou no prazo.
class WhatsAppSignupTimeout implements Exception {
  const WhatsAppSignupTimeout();

  @override
  String toString() => 'WhatsAppSignupTimeout';
}
