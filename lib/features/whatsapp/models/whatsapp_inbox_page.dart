import 'whatsapp_inbound_message.dart';

/// D1 — página do inbox WhatsApp retornada pelo bridge.
class WhatsAppInboxPage {
  const WhatsAppInboxPage({required this.messages, required this.count});

  final List<WhatsAppInboundMessage> messages;
  final int count;

  bool get isEmpty => messages.isEmpty;
}
