import 'package:eventpro/features/clients/models/client.dart';
import 'package:eventpro/features/clients/utils/client_query_service.dart';
import 'package:eventpro/features/quotes/utils/quote_query_service.dart';

import '../models/whatsapp_resolution.dart';

/// D1 — resolvedor determinístico telefone → cliente → evento → orçamento.
///
/// Reutiliza os `QueryService` existentes (nunca DAO). Regra central: se não
/// houver correspondência segura, NÃO inventar — o [WhatsAppClientResolutionKind]
/// reflete exatamente o que se sabe.
class WhatsAppClientResolver {
  WhatsAppClientResolver({required this._clients, required this._quotes});

  final ClientQueryService _clients;
  final QuoteQueryService _quotes;

  /// Resolve a identificação a partir do telefone do remetente.
  ///
  /// [phone] aceita qualquer formato (E.164, com espaços/`+`/`-`); somente os
  /// dígitos são considerados.
  Future<WhatsAppClientResolution> resolve({required String phone}) async {
    final digits = _onlyDigits(phone);
    if (digits.isEmpty) {
      return const WhatsAppClientResolution(
        kind: WhatsAppClientResolutionKind.unknownContact,
      );
    }

    // WhatsApp primeiro; telefone comercial em seguida (mesmo wa_id pode estar
    // cadastrado em qualquer um dos campos).
    var page = await _clients.query(
      whatsappDigitsEquals: digits,
      offset: 0,
      limit: 1,
    );
    Client? client = page.items.isEmpty ? null : page.items.first;

    if (client == null) {
      page = await _clients.query(
        phoneDigitsEquals: digits,
        offset: 0,
        limit: 1,
      );
      client = page.items.isEmpty ? null : page.items.first;
    }

    if (client == null) {
      return const WhatsAppClientResolution(
        kind: WhatsAppClientResolutionKind.unknownContact,
      );
    }

    final quotePage = await _quotes.query(
      clientSourceIdEquals: client.id,
      offset: 0,
      limit: 50,
      sortField: 'createdAt',
      ascending: false,
    );
    final quotes = quotePage.items;

    final kind = switch (quotes.length) {
      0 => WhatsAppClientResolutionKind.identifiedNoQuote,
      1 => WhatsAppClientResolutionKind.singleQuote,
      _ => WhatsAppClientResolutionKind.ambiguous,
    };
    return WhatsAppClientResolution(kind: kind, client: client, quotes: quotes);
  }

  static String _onlyDigits(String value) {
    return value.replaceAll(RegExp(r'[^0-9]'), '');
  }
}
