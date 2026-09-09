import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:eventpro/features/clients/providers/client_repository_provider.dart';
import 'package:eventpro/features/clients/utils/client_query_service.dart';
import 'package:eventpro/features/quotes/providers/quote_repository_provider.dart';
import 'package:eventpro/features/quotes/utils/quote_query_service.dart';

import '../services/whatsapp_client_resolver.dart';
import '../services/whatsapp_inbox_service.dart';
import '../services/whatsapp_response_builder.dart';
import 'whatsapp_bridge_client_provider.dart';
import 'whatsapp_interaction_repository_provider.dart';

/// Composition root do fluxo WhatsApp: reutiliza os repositórios Drift
/// existentes (clientes e orçamentos) — nenhuma arquitetura paralela.
final whatsappInboxServiceProvider = Provider<WhatsAppInboxService>((ref) {
  return WhatsAppInboxService(
    bridge: ref.watch(whatsappBridgeClientProvider),
    resolver: WhatsAppClientResolver(
      clients: ClientQueryService(ref.watch(clientRepositoryProvider)),
      quotes: QuoteQueryService(ref.watch(quoteRepositoryProvider)),
    ),
    responseBuilder: const WhatsAppResponseBuilder(),
    interactions: ref.watch(whatsappInteractionRepositoryProvider),
  );
});
