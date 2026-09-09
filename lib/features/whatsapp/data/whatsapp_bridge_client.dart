import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/whatsapp_inbound_message.dart';
import '../models/whatsapp_inbox_page.dart';
import '../models/whatsapp_reply_result.dart';
import 'whatsapp_bridge_exception.dart';

/// D1 — cliente HTTP do relé WhatsApp (`whatsapp-bridge`).
///
/// Fala somente com as rotas autenticadas do bridge (inbox/reply/processed)
/// usando `Authorization: Bearer <BRIDGE_API_KEY>`. Nunca recebe tokens da
/// Meta nem a service_role do Supabase.
class WhatsAppBridgeClient {
  WhatsAppBridgeClient({
    required this._http,
    required String endpoint,
    required this._apiKey,
    this.requestTimeout = const Duration(seconds: 15),
  }) : _baseUrl = _normalize(endpoint);

  final http.Client _http;
  final String _baseUrl;
  final String _apiKey;
  final Duration requestTimeout;

  static String _normalize(String endpoint) {
    final trimmed = endpoint.trim();
    while (trimmed.endsWith('/')) {
      return trimmed.substring(0, trimmed.length - 1);
    }
    return trimmed;
  }

  bool get isConfigured => _baseUrl.isNotEmpty && _apiKey.isNotEmpty;

  /// Busca mensagens inbound pendentes no relé.
  Future<WhatsAppInboxPage> fetchInbox({int limit = 20}) async {
    final uri = Uri.parse('$_baseUrl/inbox?limit=${limit.clamp(1, 50)}');
    final response = await _send(
      () => _http.get(uri, headers: _headers()).timeout(requestTimeout),
    );

    final decoded = _decodeJson(response);
    final rawMessages = decoded['messages'];
    if (rawMessages is! List) {
      throw const WhatsAppBridgeException(WhatsAppBridgeFailure.unknown);
    }
    final messages = rawMessages
        .whereType<Map<String, dynamic>>()
        .map(
          (m) => WhatsAppInboundMessage(
            id: _asString(m['id']),
            wamid: _asString(m['wamid']),
            conversationId: _asString(m['conversationId']),
            from: _asString(m['from']),
            messageType: _asString(m['messageType']),
            content: m['content'] as String?,
            timestamp: m['timestamp'] as int?,
          ),
        )
        .toList(growable: false);
    return WhatsAppInboxPage(messages: messages, count: messages.length);
  }

  /// Envia uma resposta pela Meta (via bridge).
  Future<WhatsAppReplyResult> sendReply({
    required String to,
    required String text,
  }) async {
    final uri = Uri.parse('$_baseUrl/reply');
    final response = await _send(
      () => _http
          .post(
            uri,
            headers: _headers(),
            body: jsonEncode({'to': to, 'text': text}),
          )
          .timeout(requestTimeout),
    );

    final decoded = _decodeJson(response);
    final sent = decoded['sent'] == true;
    return WhatsAppReplyResult(
      sent: sent,
      errorCode: sent ? null : _extractErrorCode(decoded),
    );
  }

  /// Marca mensagens inbound como processadas no relé.
  Future<void> markProcessed(List<String> messageIds) async {
    if (messageIds.isEmpty) return;
    final uri = Uri.parse('$_baseUrl/processed');
    await _send(
      () => _http
          .post(
            uri,
            headers: _headers(),
            body: jsonEncode({'messageIds': messageIds}),
          )
          .timeout(requestTimeout),
    );
  }

  Map<String, String> _headers() {
    return {
      'Authorization': 'Bearer $_apiKey',
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
  }

  Future<http.Response> _send(Future<http.Response> Function() request) async {
    try {
      return await request();
    } on TimeoutException {
      throw const WhatsAppBridgeException(
        WhatsAppBridgeFailure.unavailable,
        message: 'timeout',
      );
    } on http.ClientException {
      throw const WhatsAppBridgeException(
        WhatsAppBridgeFailure.unavailable,
        message: 'client_error',
      );
    }
  }

  Map<String, dynamic> _decodeJson(http.Response response) {
    if (response.statusCode == 401 || response.statusCode == 403) {
      throw const WhatsAppBridgeException(WhatsAppBridgeFailure.unauthorized);
    }
    if (response.statusCode == 503) {
      throw const WhatsAppBridgeException(WhatsAppBridgeFailure.notConfigured);
    }
    if (response.statusCode == 429) {
      throw const WhatsAppBridgeException(WhatsAppBridgeFailure.rateLimited);
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw WhatsAppBridgeException(
        WhatsAppBridgeFailure.provider,
        message: 'bridge_http_${response.statusCode}',
      );
    }
    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      return decoded is Map<String, dynamic> ? decoded : const {};
    } on FormatException {
      throw const WhatsAppBridgeException(WhatsAppBridgeFailure.unknown);
    }
  }

  String? _extractErrorCode(Map<String, dynamic> decoded) {
    final error = decoded['error'];
    if (error is Map<String, dynamic> && error['code'] is String) {
      return error['code'] as String;
    }
    return null;
  }

  static String _asString(Object? value) => value?.toString() ?? '';
}
