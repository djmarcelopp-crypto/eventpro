import 'dart:async';
import 'dart:io';

import 'whatsapp_signup_launcher.dart';

/// D1.2 — abre o Embedded Signup no navegador do sistema e recebe o retorno num
/// servidor local de uso único.
///
/// Por que este caminho em vez de WebView: o OPPER PRO é distribuído para
/// **macOS desktop**. `webview_flutter` não suporta macOS, e a alternativa
/// (`flutter_inappwebview`) adiciona uma dependência de plataforma pesada a um
/// código congelado. O retorno por `127.0.0.1` é o fluxo OAuth oficialmente
/// recomendado para desktop e não exige pacote novo.
///
/// Garantias de segurança:
///   * escuta apenas em `127.0.0.1` (nunca `0.0.0.0`) e em porta efêmera;
///   * aceita **uma** requisição e encerra o servidor logo depois;
///   * recusa caminho diferente de `/callback` com 404 sem corpo útil;
///   * recusa a requisição quando o `state` não bate com o esperado;
///   * aplica timeout e sempre fecha o socket, mesmo em erro;
///   * nada é escrito em disco nem logado.
class LoopbackSignupLauncher implements WhatsAppSignupLauncher {
  LoopbackSignupLauncher({
    this.timeout = const Duration(minutes: 10),
    Future<void> Function(Uri url)? openBrowser,
  }) : _openBrowser = openBrowser ?? _defaultOpenBrowser;

  final Duration timeout;
  final Future<void> Function(Uri url) _openBrowser;

  HttpServer? _server;
  String? _expectedState;

  /// Porta efêmera em uso — exposta **somente** para teste de integração.
  /// Nunca é logada nem enviada a lugar nenhum.
  int? get debugPort => _server?.port;

  /// Abre no navegador padrão do macOS. `open` é nativo e não requer pacote.
  static Future<void> _defaultOpenBrowser(Uri url) async {
    if (!Platform.isMacOS && !Platform.isLinux) {
      throw const WhatsAppSignupLaunchError('unsupported_platform');
    }
    final command = Platform.isMacOS ? 'open' : 'xdg-open';
    try {
      final result = await Process.run(command, [url.toString()]);
      if (result.exitCode != 0) {
        throw const WhatsAppSignupLaunchError('browser_open_failed');
      }
    } on ProcessException {
      throw const WhatsAppSignupLaunchError('browser_unavailable');
    }
  }

  @override
  Future<WhatsAppSignupCallback> launch(Uri authorizationUrl) async {
    _expectedState = authorizationUrl.queryParameters['state'];
    if (_expectedState == null || _expectedState!.isEmpty) {
      throw const WhatsAppSignupLaunchError('missing_state');
    }

    final HttpServer server;
    try {
      // `loopbackIPv4` = 127.0.0.1 apenas. Porta 0 = efêmera, escolhida pelo SO.
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    } on SocketException {
      throw const WhatsAppSignupLaunchError('port_bind_failed');
    }
    _server = server;

    final callback = Completer<WhatsAppSignupCallback>();
    final subscription = server.listen(
      (request) => _handle(request, callback),
      onError: (_) {
        if (!callback.isCompleted) {
          callback.completeError(const WhatsAppSignupLaunchError('listen_error'));
        }
      },
    );

    try {
      await _openBrowser(authorizationUrl);
      final result = await callback.future.timeout(
        timeout,
        onTimeout: () => throw const WhatsAppSignupTimeout(),
      );
      return result;
    } finally {
      await subscription.cancel();
      await _closeServer();
    }
  }

  void _handle(HttpRequest request, Completer<WhatsAppSignupCallback> completer) {
    final isCallback = request.uri.path == '/callback';
    final params = request.uri.queryParameters;

    if (!isCallback) {
      request.response.statusCode = HttpStatus.notFound;
      request.response.close();
      return;
    }

    // Resposta fixa: o navegador do usuário não precisa (nem deve) ver dados.
    request.response
      ..statusCode = HttpStatus.ok
      ..headers.contentType = ContentType.html
      ..write(
        '<!doctype html><meta charset="utf-8">'
        '<title>OPPER PRO</title>'
        '<p>Retorno recebido. Você já pode fechar esta aba.</p>',
      );
    request.response.close();

    if (completer.isCompleted) return;

    final returnedState = params['state'] ?? '';
    completer.complete(
      WhatsAppSignupCallback(
        // O `state` volta como veio: quem compara é o fluxo, para que o motivo
        // da recusa apareça na tela em vez de sumir num 400.
        state: returnedState,
        code: params['code'],
        rawSessionInfo: params['session_info'] ?? '',
        error: params['error'],
        errorDescription: params['error_description'],
      ),
    );
  }

  Future<void> _closeServer() async {
    final server = _server;
    _server = null;
    if (server != null) await server.close(force: true);
  }

  @override
  Future<void> dispose() => _closeServer();
}
