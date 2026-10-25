import 'package:eventpro/features/clients/client_type.dart';
import 'package:eventpro/features/clients/models/client.dart';
import 'package:eventpro/features/quotes/models/quote.dart';
import 'package:eventpro/features/quotes/models/quote_client_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_client_type.dart';
import 'package:eventpro/features/quotes/models/quote_event_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_status.dart';
import 'package:eventpro/features/whatsapp/models/whatsapp_resolution.dart';
import 'package:eventpro/features/whatsapp/services/whatsapp_response_builder.dart';
import 'package:flutter_test/flutter_test.dart';

const _builder = WhatsAppResponseBuilder();

Client _client({required String name}) {
  return Client(
    id: 'c1',
    createdAt: DateTime(2026, 1, 1),
    type: ClientType.individual,
    name: name,
  );
}

Quote _quote({
  String id = 'q1',
  String number = 'ORC-2026-0001',
  QuoteStatus status = QuoteStatus.sent,
  String? eventName,
  DateTime? eventDate,
  String? venueName,
}) {
  return Quote(
    id: id,
    number: number,
    status: status,
    clientSnapshot: const QuoteClientSnapshot(
      sourceClientId: 'c1',
      type: QuoteClientType.individual,
      displayName: 'Ana Souza',
    ),
    eventSnapshot: QuoteEventSnapshot(
      name: eventName,
      date: eventDate,
      venueName: venueName,
    ),
    items: const [],
    subtotalCents: 0,
    discountCents: 0,
    freightCents: 0,
    totalCents: 0,
    statusHistory: const [],
    createdAt: DateTime(2026, 1, 1),
    updatedAt: DateTime(2026, 1, 1),
  );
}

void main() {
  group('WhatsAppResponseBuilder', () {
    group('isGreeting', () {
      test('reconhece saudações comuns (case-insensitive)', () {
        expect(_builder.isGreeting('Olá'), isTrue);
        expect(_builder.isGreeting('oi'), isTrue);
        expect(_builder.isGreeting('Bom dia, tudo bem?'), isTrue);
        expect(_builder.isGreeting('  boa noite  '), isTrue);
      });

      test('não trata pedidos comuns como saudação', () {
        expect(_builder.isGreeting('Quero saber meu orçamento'), isFalse);
        expect(_builder.isGreeting('Qual o status do meu evento?'), isFalse);
      });
    });

    test('greeting informa que o atendimento OPPER PRO está disponível', () {
      final text = _builder.greeting();
      expect(text, contains('OPPER PRO'));
      expect(text, contains('orçamento'));
    });

    test('greetingFor com cliente identificado confirma o reconhecimento', () {
      final resolution = WhatsAppClientResolution(
        kind: WhatsAppClientResolutionKind.identifiedNoQuote,
        client: _client(name: 'Ana Souza'),
      );

      final text = _builder.greetingFor(resolution);

      expect(text, contains('Ana Souza'));
    });

    test('greetingFor sem identificação retorna a saudação básica', () {
      final resolution = const WhatsAppClientResolution(
        kind: WhatsAppClientResolutionKind.unknownContact,
      );

      expect(_builder.greetingFor(resolution), _builder.greeting());
    });

    group('buildFor', () {
      test('contato desconhecido solicita informação mínima', () {
        final text = _builder.buildFor(
          const WhatsAppClientResolution(
            kind: WhatsAppClientResolutionKind.unknownContact,
          ),
        );

        expect(text, contains('Não identifiquei seu contato'));
        expect(text, contains('nome completo'));
      });

      test('cliente sem orçamento não inventa proposta', () {
        final text = _builder.buildFor(
          WhatsAppClientResolution(
            kind: WhatsAppClientResolutionKind.identifiedNoQuote,
            client: _client(name: 'Ana Souza'),
          ),
        );

        expect(text, contains('Ana Souza'));
        expect(text, contains('nenhum orçamento'));
      });

      test('orçamento único informa número e status', () {
        final text = _builder.buildFor(
          WhatsAppClientResolution(
            kind: WhatsAppClientResolutionKind.singleQuote,
            client: _client(name: 'Ana Souza'),
            quotes: [_quote(number: 'ORC-2026-0042')],
          ),
        );

        expect(text, contains('ORC-2026-0042'));
        expect(text, contains('Enviado'));
      });

      test('evento informa nome, data e local quando disponíveis', () {
        final text = _builder.buildFor(
          WhatsAppClientResolution(
            kind: WhatsAppClientResolutionKind.singleQuote,
            client: _client(name: 'Ana Souza'),
            quotes: [
              _quote(
                number: 'ORC-2026-0042',
                eventName: 'Casamento Ana & João',
                eventDate: DateTime(2026, 9, 20),
                venueName: 'Salão Lua',
              ),
            ],
          ),
        );

        expect(text, contains('Casamento Ana & João'));
        expect(text, contains('20/09/2026'));
        expect(text, contains('Salão Lua'));
      });

      test('orçamento sem detalhes de evento ainda informa o status', () {
        final text = _builder.buildFor(
          WhatsAppClientResolution(
            kind: WhatsAppClientResolutionKind.singleQuote,
            client: _client(name: 'Ana Souza'),
            quotes: [_quote(number: 'ORC-2026-0042')],
          ),
        );

        expect(text, contains('ORC-2026-0042'));
        expect(text, contains('Enviado'));
      });

      test('ambiguidade pede esclarecimento com os números encontrados', () {
        final text = _builder.buildFor(
          WhatsAppClientResolution(
            kind: WhatsAppClientResolutionKind.ambiguous,
            client: _client(name: 'Ana Souza'),
            quotes: [
              _quote(number: 'ORC-2026-0001'),
              _quote(number: 'ORC-2026-0002'),
            ],
          ),
        );

        expect(text, contains('mais de um orçamento'));
        expect(text, contains('ORC-2026-0001'));
        expect(text, contains('ORC-2026-0002'));
      });
    });

    test('quoteStatus usa o rótulo real do status', () {
      expect(
        _builder.quoteStatus(_quote(status: QuoteStatus.approved)),
        contains('Aprovado'),
      );
      expect(
        _builder.quoteStatus(_quote(status: QuoteStatus.draft)),
        contains('Rascunho'),
      );
    });

    test('unsupported pede mensagem de texto', () {
      expect(_builder.unsupported(), contains('mensagens de texto'));
    });
  });
}
