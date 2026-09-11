import 'package:eventpro/features/clients/client_type.dart';
import 'package:eventpro/features/clients/models/client.dart';
import 'package:eventpro/features/clients/utils/client_query_service.dart';
import 'package:eventpro/features/quotes/models/quote.dart';
import 'package:eventpro/features/quotes/models/quote_client_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_client_type.dart';
import 'package:eventpro/features/quotes/models/quote_event_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_status.dart';
import 'package:eventpro/features/quotes/utils/quote_query_service.dart';
import 'package:eventpro/features/whatsapp/models/whatsapp_resolution.dart';
import 'package:eventpro/features/whatsapp/services/whatsapp_client_resolver.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../clients/fakes/fake_client_repository.dart';
import '../../quotes/fakes/fake_quote_repository.dart';

Client _client({
  required String id,
  required String name,
  String? whatsApp,
  String? phone,
}) {
  return Client(
    id: id,
    createdAt: DateTime(2026, 1, 1),
    type: ClientType.individual,
    name: name,
    whatsApp: whatsApp,
    phone: phone,
  );
}

Quote _quote({
  required String id,
  required String clientId,
  String? number,
  QuoteStatus status = QuoteStatus.sent,
  DateTime? createdAt,
}) {
  return Quote(
    id: id,
    number: number ?? 'ORC-2026-$id',
    status: status,
    clientSnapshot: QuoteClientSnapshot(
      sourceClientId: clientId,
      type: QuoteClientType.individual,
      displayName: 'Cliente $clientId',
    ),
    eventSnapshot: const QuoteEventSnapshot(name: 'Evento'),
    items: const [],
    subtotalCents: 0,
    discountCents: 0,
    freightCents: 0,
    totalCents: 0,
    statusHistory: const [],
    createdAt: createdAt ?? DateTime(2026, 1, 1),
    updatedAt: DateTime(2026, 1, 1),
  );
}

void main() {
  group('WhatsAppClientResolver', () {
    test('identifica cliente pelo whatsApp cadastrado', () async {
      final repo = FakeClientRepository(
        initialClients: [
          _client(id: 'c1', name: 'Ana Souza', whatsApp: '5511999998888'),
        ],
      );
      final resolver = WhatsAppClientResolver(
        clients: ClientQueryService(repo),
        quotes: QuoteQueryService(FakeQuoteRepository()),
      );

      final resolution = await resolver.resolve(phone: '5511999998888');

      expect(resolution.kind, WhatsAppClientResolutionKind.identifiedNoQuote);
      expect(resolution.client?.id, 'c1');
      expect(resolution.client?.name, 'Ana Souza');
    });

    test('identifica cliente pelo telefone comercial', () async {
      final repo = FakeClientRepository(
        initialClients: [
          _client(id: 'c1', name: 'Ana Souza', phone: '1133334444'),
        ],
      );
      final resolver = WhatsAppClientResolver(
        clients: ClientQueryService(repo),
        quotes: QuoteQueryService(FakeQuoteRepository()),
      );

      final resolution = await resolver.resolve(phone: '1133334444');

      expect(resolution.kind, WhatsAppClientResolutionKind.identifiedNoQuote);
      expect(resolution.client?.id, 'c1');
    });

    test('wa_id com prefixo do país cobre telefone local (sufixo)', () async {
      final repo = FakeClientRepository(
        initialClients: [
          _client(id: 'c1', name: 'Ana Souza', phone: '1199998888'),
        ],
      );
      final resolver = WhatsAppClientResolver(
        clients: ClientQueryService(repo),
        quotes: QuoteQueryService(FakeQuoteRepository()),
      );

      final resolution = await resolver.resolve(phone: '551199998888');

      expect(resolution.kind, WhatsAppClientResolutionKind.identifiedNoQuote);
      expect(resolution.client?.id, 'c1');
    });

    test('telefone sem correspondência → unknownContact', () async {
      final resolver = WhatsAppClientResolver(
        clients: ClientQueryService(FakeClientRepository()),
        quotes: QuoteQueryService(FakeQuoteRepository()),
      );

      final resolution = await resolver.resolve(phone: '5511987654321');

      expect(resolution.kind, WhatsAppClientResolutionKind.unknownContact);
      expect(resolution.client, isNull);
      expect(resolution.quotes, isEmpty);
    });

    test('telefone vazio ou sem dígitos → unknownContact', () async {
      final resolver = WhatsAppClientResolver(
        clients: ClientQueryService(FakeClientRepository()),
        quotes: QuoteQueryService(FakeQuoteRepository()),
      );

      expect(
        (await resolver.resolve(phone: '')).kind,
        WhatsAppClientResolutionKind.unknownContact,
      );
      expect(
        (await resolver.resolve(phone: 'abc-def')).kind,
        WhatsAppClientResolutionKind.unknownContact,
      );
    });

    test('cliente identificado sem orçamento → identifiedNoQuote', () async {
      final resolver = WhatsAppClientResolver(
        clients: ClientQueryService(
          FakeClientRepository(
            initialClients: [
              _client(id: 'c1', name: 'Ana', whatsApp: '5511999998888'),
            ],
          ),
        ),
        quotes: QuoteQueryService(FakeQuoteRepository()),
      );

      final resolution = await resolver.resolve(phone: '5511999998888');

      expect(resolution.kind, WhatsAppClientResolutionKind.identifiedNoQuote);
      expect(resolution.client?.id, 'c1');
      expect(resolution.quotes, isEmpty);
    });

    test('cliente com exatamente um orçamento → singleQuote', () async {
      final quotes = FakeQuoteRepository(
        initialQuotes: [_quote(id: 'q1', clientId: 'c1')],
      );
      final resolver = WhatsAppClientResolver(
        clients: ClientQueryService(
          FakeClientRepository(
            initialClients: [
              _client(id: 'c1', name: 'Ana', whatsApp: '5511999998888'),
            ],
          ),
        ),
        quotes: QuoteQueryService(quotes),
      );

      final resolution = await resolver.resolve(phone: '5511999998888');

      expect(resolution.kind, WhatsAppClientResolutionKind.singleQuote);
      expect(resolution.quotes, hasLength(1));
      expect(resolution.quotes.single.id, 'q1');
    });

    test('cliente com vários orçamentos → ambiguous', () async {
      final resolver = WhatsAppClientResolver(
        clients: ClientQueryService(
          FakeClientRepository(
            initialClients: [
              _client(id: 'c1', name: 'Ana', whatsApp: '5511999998888'),
            ],
          ),
        ),
        quotes: QuoteQueryService(
          FakeQuoteRepository(
            initialQuotes: [
              _quote(id: 'q1', clientId: 'c1', createdAt: DateTime(2026, 2, 1)),
              _quote(id: 'q2', clientId: 'c1', createdAt: DateTime(2026, 3, 1)),
            ],
          ),
        ),
      );

      final resolution = await resolver.resolve(phone: '5511999998888');

      expect(resolution.kind, WhatsAppClientResolutionKind.ambiguous);
      expect(resolution.quotes, hasLength(2));
      expect(resolution.quotes.first.id, 'q2'); // mais recente primeiro
    });

    test('não considera orçamentos de outros clientes', () async {
      final resolver = WhatsAppClientResolver(
        clients: ClientQueryService(
          FakeClientRepository(
            initialClients: [
              _client(id: 'c1', name: 'Ana', whatsApp: '5511999998888'),
            ],
          ),
        ),
        quotes: QuoteQueryService(
          FakeQuoteRepository(
            initialQuotes: [_quote(id: 'q-outro', clientId: 'c-other')],
          ),
        ),
      );

      final resolution = await resolver.resolve(phone: '5511999998888');

      expect(resolution.kind, WhatsAppClientResolutionKind.identifiedNoQuote);
      expect(resolution.quotes, isEmpty);
    });
  });
}
