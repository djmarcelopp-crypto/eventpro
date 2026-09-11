import 'package:eventpro/features/whatsapp/data/whatsapp_bridge_client.dart';
import 'package:eventpro/features/whatsapp/models/whatsapp_inbound_message.dart';
import 'package:eventpro/features/whatsapp/models/whatsapp_inbox_page.dart';
import 'package:eventpro/features/whatsapp/models/whatsapp_reply_result.dart';

/// D1 — fake do relé WhatsApp para testes do fluxo local (sem rede).
class FakeWhatsAppBridgeClient implements WhatsAppBridgeClient {
  FakeWhatsAppBridgeClient({
    List<WhatsAppInboundMessage> inbox = const [],
    this.replyResult = const WhatsAppReplyResult(sent: true),
    this.fetchError,
    this.replyError,
    this.processedError,
  }) : inbox = List.of(inbox);

  final List<WhatsAppInboundMessage> inbox;
  WhatsAppReplyResult replyResult;
  Object? fetchError;
  Object? replyError;
  Object? processedError;

  int fetchCalls = 0;
  final List<({String to, String text})> replyCalls = [];
  final List<List<String>> processedCalls = [];

  @override
  Duration get requestTimeout => const Duration(seconds: 5);

  @override
  bool get isConfigured => true;

  @override
  Future<WhatsAppInboxPage> fetchInbox({int limit = 20}) async {
    fetchCalls++;
    if (fetchError case final Object error) throw error;
    return WhatsAppInboxPage(messages: inbox, count: inbox.length);
  }

  @override
  Future<WhatsAppReplyResult> sendReply({
    required String to,
    required String text,
  }) async {
    replyCalls.add((to: to, text: text));
    if (replyError case final Object error) throw error;
    return replyResult;
  }

  @override
  Future<void> markProcessed(List<String> messageIds) async {
    processedCalls.add(List.of(messageIds));
    if (processedError case final Object error) throw error;
  }
}
