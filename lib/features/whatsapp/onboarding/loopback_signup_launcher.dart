import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'whatsapp_signup_launcher.dart';

/// D1.2/D1.3 — abre o Embedded Signup no navegador do sistema e recebe o
/// retorno num servidor local de uso único.
///
/// ## Por que existe
///
/// O OPPER PRO é distribuído para **macOS desktop**. `webview_flutter` não
/// suporta macOS, e `flutter_inappwebview` adicionaria uma dependência de
/// plataforma pesada a um código congelado. O retorno por `127.0.0.1` é o fluxo
/// OAuth oficialmente recomendado para desktop.
///
/// ## O problema do `session_info` (B2)
///
/// A Meta entrega `code` pelo redirect OAuth, mas `waba_id` e
/// `phone_number_id` só chegam por `postMessage` do JS SDK. Um redirect não
/// carrega `postMessage`. A solução é uma **página estática HTTPS** que roda o
/// SDK, recebe o `postMessage` e repassa os dois dados para cá.
///
/// ## Ciclo de vida (B3)
///
/// A porta do loopback não existe antes do `bind`, e a página de retorno é
/// estática (a mesma para toda instalação). Por isso o ciclo é:
///
///   1. `prepare()`  → bind em porta efêmera, devolve a porta;
///   2. o fluxo embute a porta no `state` (ver `WhatsAppSignupState`);
///   3. `launch(url)` → abre o navegador e espera o relay;
///   4. a página estática faz `POST /callback` com `state` + `code` +
///      `session_info`.
///
/// ## Garantias de segurança
///
/// * escuta apenas em `127.0.0.1`, nunca `0.0.0.0`;
/// * porta efêmera (o SO escolhe), um único retorno por tentativa;
/// * recusa `Origin` diferente da página de retorno configurada;
/// * recusa `state` divergente **sem** concluir a espera (defesa em
///   profundidade: o fluxo valida de novo);
/// * limita o corpo a [maxBodyBytes] e o tipo a JSON/texto;
/// * não loga, não grava em disco, não devolve dado nenhum ao navegador;
/// * fecha o socket em qualquer caminho, inclusive timeout.
class LoopbackSignupLauncher implements WhatsAppSignupLauncher {
  LoopbackSignupLauncher({
    this.timeout = const Duration(minutes: 10),
    Future<void> Function(Uri url)? openBrowser,
    this.allowedRelayOrigin,
  }) : _openBrowser = openBrowser ?? _defaultOpenBrowser;

  final Duration timeout;
  final Future<void> Function(Uri url) _openBrowser;

  /// Origem exata (`https://host[:porta]`) da página estática de retorno.
  ///
  /// Quando informada, todo relay com `Origin` diferente é recusado com 403.
  /// Quando `null`, só é aceito relay **sem** cabeçalho `Origin` (requisição
  /// não-navegador, usada nos testes) — página web sempre envia `Origin`.
  final String? allowedRelayOrigin;

  /// Corpo máximo do relay: o payload real tem poucas centenas de bytes.
  static const maxBodyBytes = 16 * 1024;

  /// Tempo máximo para ler o corpo de uma requisição.
  static const _bodyTimeout = Duration(seconds: 5);

  HttpServer? _server;
  StreamSubscription<HttpRequest>? _subscription;
  Completer<WhatsAppSignupCallback>? _callback;
  String? _expectedState;

  /// Porta efêmera em uso — exposta **somente** para teste.
  int? get debugPort => _server?.port;

  /// Abre no navegador padrão do sistema. `open`/`xdg-open` são nativos.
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
  Future<int?> prepare() async {
    final existing = _server;
    if (existing != null) return existing.port;

    final HttpServer server;
    try {
      // `loopbackIPv4` = 127.0.0.1 apenas. Porta 0 = efêmera.
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    } on SocketException {
      throw const WhatsAppSignupLaunchError('port_bind_failed');
    }
    _server = server;
    // Um cliente que abre conexão e trava não pode segurar a porta.
    server.idleTimeout = const Duration(seconds: 20);
    _callback = Completer<WhatsAppSignupCallback>();
    _subscription = server.listen(
      _handle,
      onError: (_) {
        final completer = _callback;
        if (completer != null && !completer.isCompleted) {
          completer.completeError(
            const WhatsAppSignupLaunchError('listen_error'),
          );
        }
      },
    );
    return server.port;
  }

  @override
  Future<WhatsAppSignupCallback> launch(Uri authorizationUrl) async {
    final state = authorizationUrl.queryParameters['state'];
    if (state == null || state.isEmpty) {
      throw const WhatsAppSignupLaunchError('missing_state');
    }
    _expectedState = state;

    await prepare();
    final completer = _callback!;
    try {
      await _openBrowser(authorizationUrl);
      return await completer.future.timeout(
        timeout,
        onTimeout: () => throw const WhatsAppSignupTimeout(),
      );
    } finally {
      await _stop();
    }
  }

  Future<void> _handle(HttpRequest request) async {
    try {
      await _dispatch(request);
    } catch (_) {
      // Nada de detalhe para o navegador: só fecha, sem derrubar o servidor.
      try {
        request.response.statusCode = HttpStatus.internalServerError;
        await request.response.close();
      } catch (_) {
        /* socket já fechado */
      }
    }
  }

  Future<void> _dispatch(HttpRequest request) async {
    final completer = _callback;

    if (request.uri.path != '/callback') {
      await _reply(request, HttpStatus.notFound, '');
      return;
    }
    if (completer == null) {
      await _reply(request, HttpStatus.serviceUnavailable, '');
      return;
    }

    // Preflight do navegador (inclusive Private Network Access do Chrome).
    if (request.method == 'OPTIONS') {
      final origin = request.headers.value('origin');
      final allowed = _isOriginAllowed(origin);
      request.response.statusCode = allowed
          ? HttpStatus.noContent
          : HttpStatus.forbidden;
      _applyCors(request.response, origin);
      if (allowed) {
        request.response.headers.set(
          'access-control-allow-methods',
          'POST, GET, OPTIONS',
        );
        request.response.headers.set(
          'access-control-allow-headers',
          'content-type',
        );
        // Necessário quando a página pública chama 127.0.0.1.
        request.response.headers.set(
          'access-control-allow-private-network',
          'true',
        );
        request.response.headers.set('access-control-max-age', '60');
      }
      await request.response.close();
      return;
    }

    final origin = request.headers.value('origin');
    if (!_isOriginAllowed(origin)) {
      // Origem estranha: 403 sem detalhe e sem concluir a tentativa.
      await _reply(request, HttpStatus.forbidden, '');
      return;
    }

    final Map<String, String> fields;
    if (request.method == 'POST') {
      fields = await _readJsonBody(request);
      if (fields.isEmpty) {
        await _reply(request, HttpStatus.badRequest, 'invalid_body');
        return;
      }
    } else if (request.method == 'GET') {
      fields = request.uri.queryParameters;
    } else {
      await _reply(request, HttpStatus.methodNotAllowed, '');
      return;
    }

    final returnedState = fields['state'] ?? '';
    if (_expectedState == null || returnedState != _expectedState) {
      // Não conclui: o retorno legítimo ainda pode chegar até o timeout.
      await _reply(request, HttpStatus.badRequest, 'invalid_state');
      return;
    }
    if (completer.isCompleted) {
      await _reply(request, HttpStatus.conflict, 'already_received');
      return;
    }

    final callback = WhatsAppSignupCallback(
      // Vai como veio; o fluxo valida de novo (nonce + porta + expiração).
      state: returnedState,
      code: fields['code'],
      rawSessionInfo: fields['sessionInfo'] ?? fields['session_info'] ?? '',
      error: fields['error'],
      errorDescription:
          fields['errorDescription'] ?? fields['error_description'],
    );

    // Resposta antes de completar: o navegador não pode ver dado nenhum.
    await _reply(request, HttpStatus.ok, 'received');
    if (!completer.isCompleted) completer.complete(callback);
  }

  /// `true` quando a origem pode falar com este loopback.
  bool _isOriginAllowed(String? origin) {
    final allowed = allowedRelayOrigin;
    if (allowed == null || allowed.isEmpty) {
      // Sem origem configurada: aceita só requisição sem `Origin` (não-web).
      return origin == null;
    }
    return origin != null && origin == allowed;
  }

  Future<Map<String, String>> _readJsonBody(HttpRequest request) async {
    final contentType = request.headers.contentType;
    final isJson =
        contentType == null ||
        contentType.mimeType == 'application/json' ||
        contentType.mimeType == 'text/plain';
    if (!isJson) return const {};

    final bytes = <int>[];
    try {
      await for (final chunk in request.timeout(_bodyTimeout)) {
        bytes.addAll(chunk);
        if (bytes.length > maxBodyBytes) return const {};
      }
    } on TimeoutException {
      return const {};
    }

    Object? decoded;
    try {
      decoded = jsonDecode(utf8.decode(bytes));
    } on FormatException {
      // Formulário urlencoded é aceito como fallback mínimo.
      try {
        return Uri.splitQueryString(utf8.decode(bytes));
      } on FormatException {
        return const {};
      }
    }
    if (decoded is! Map) return const {};

    final result = <String, String>{};
    for (final entry in decoded.entries) {
      final key = entry.key;
      if (key is! String) continue;
      final value = entry.value;
      if (value == null) continue;
      result[key] = value is String ? value : jsonEncode(value);
    }
    return result;
  }

  Future<void> _reply(HttpRequest request, int status, String body) async {
    final response = request.response;
    response.statusCode = status;
    _applyCors(response, request.headers.value('origin'));
    // Sempre o mesmo HTML/JSON curto: nada sobre a tentativa vaza para a aba.
    response.headers.contentType = ContentType.json;
    response.write(body.isEmpty ? '{}' : '{"result":"$body"}');
    await response.close();
  }

  void _applyCors(HttpResponse response, String? origin) {
    if (origin == null || !_isOriginAllowed(origin)) return;
    response.headers.set('access-control-allow-origin', origin);
    response.headers.set('vary', 'origin');
    response.headers.set('cache-control', 'no-store');
  }

  Future<void> _stop() async {
    final subscription = _subscription;
    _subscription = null;
    final server = _server;
    _server = null;
    _callback = null;
    _expectedState = null;
    if (subscription != null) await subscription.cancel();
    if (server != null) await server.close(force: true);
  }

  @override
  Future<void> dispose() => _stop();
}
