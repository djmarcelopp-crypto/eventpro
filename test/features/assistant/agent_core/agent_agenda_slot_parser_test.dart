import 'package:eventpro/features/assistant/services/agent_core/agent_agenda_slot_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Agent Core — entendimento estrutural (não lista de verbos)', () {
    final parser = AgentAgendaSlotParser(clock: () => DateTime(2026, 10, 5, 12));

    test('caso Isabella: dia, hora, título e local no mesmo turno', () {
      final parsed = parser.parse(
        'Agenda hoje buscar a Isabella às 11h na escola.',
      );

      expect(parsed.isAction, isTrue);
      expect(parsed.slots.dayIso, '2026-10-05');
      expect(parsed.slots.startMinutes, 11 * 60);
      expect(parsed.slots.title, 'Buscar Isabella');
      expect(parsed.slots.location, 'Escola');
    });

    test('CONSULTA: pergunta sobre a agenda continua leitura', () {
      final parsed = parser.parse('Como está minha agenda hoje?');

      expect(parsed.isAction, isFalse);
      expect(parsed.isRead, isTrue);
      expect(parsed.isClearRead, isTrue);
      expect(parsed.slots.dayIso, '2026-10-05');
    });

    test('CONSULTA: "O que tenho amanhã?" é leitura, não criação', () {
      final parsed = parser.parse('O que tenho amanhã?');

      expect(parsed.isAction, isFalse);
      expect(parsed.isRead, isTrue);
      expect(parsed.isClearRead, isTrue);
      expect(parsed.slots.dayIso, '2026-10-06');
    });

    test('resposta de slot "Hoje às 11." não é consulta ambígua', () {
      final parsed = parser.parse('Hoje às 11.');

      expect(parsed.isAction, isFalse);
      expect(parsed.isClearRead, isFalse,
          reason: 'sem "?" nem cue de leitura, é continuação do fio');
      expect(parsed.slots.dayIso, '2026-10-05');
      expect(parsed.slots.startMinutes, 11 * 60);
    });

    test('ORDEM sem verbo de criação: data/hora + objeto já é ação', () {
      final parsed = parser.parse('Reunião com o fornecedor amanhã às 15h');

      expect(parsed.isAction, isTrue);
      expect(parsed.slots.dayIso, '2026-10-06');
      expect(parsed.slots.startMinutes, 15 * 60);
      expect(parsed.slots.title, isNotNull);
      expect(parsed.slots.title!.toLowerCase(), contains('reunião'));
    });

    test('"consegue marcar um compromisso?" é ação sem inventar nome', () {
      final parsed = parser.parse('Consegue marcar um compromisso?');

      expect(parsed.isAction, isTrue);
      expect(parsed.slots.title, isNull,
          reason: 'substantivo genérico não é nome de evento');
      expect(parsed.slots.dayIso, isNull);
      expect(parsed.slots.startMinutes, isNull);
    });

    test('"buscar" não é verbo de criação, mas o slot é reconhecido', () {
      final parsed = parser.parse('Buscar a Isabella na escola.');

      // Sem contexto, "buscar" não é uma ordem de criação…
      expect(parsed.isAction, isFalse);
      // …mas o título e o local são extraídos, então o contexto aberto os usa.
      expect(parsed.slots.title, 'Buscar Isabella');
      expect(parsed.slots.location, 'Escola');
    });
  });
}
