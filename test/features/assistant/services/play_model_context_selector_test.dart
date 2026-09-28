import 'package:flutter_test/flutter_test.dart';

import 'package:eventpro/features/assistant/domain/context_memory/context_history.dart';
import 'package:eventpro/features/assistant/domain/context_memory/conversation_context.dart';
import 'package:eventpro/features/assistant/domain/context_memory/session_context.dart';
import 'package:eventpro/features/assistant/domain/play_module_query/play_module_query.dart';
import 'package:eventpro/features/assistant/domain/play_query_planner/play_query_planner.dart';
import 'package:eventpro/features/assistant/services/local_play_model_context_selector.dart';

final _session = SessionContext(
  sessionId: 's1',
  updatedAt: DateTime(2026, 8, 23, 12),
);

final _context = ConversationContext(
  session: _session,
  history: ContextHistory(),
);

PlayModuleQueryRecord record(
  String name, {
  Map<String, String> attributes = const {},
}) {
  return PlayModuleQueryRecord(displayName: name, attributes: attributes);
}

PlayModuleQueryResult found(
  PlayModule module,
  List<PlayModuleQueryRecord> records,
) {
  return PlayModuleQueryResult(
    module: module,
    kind: PlayModuleQueryResultKind.found,
    records: records,
  );
}

PlayQueryPlannerExecutionResult executionWith(
  Map<String, PlayModuleQueryResult> results, {
  bool executed = true,
}) {
  return PlayQueryPlannerExecutionResult(
    plan: const PlayQueryPlan(
      id: 'test',
      kind: PlayQueryPlannerKind.query,
      intentTypeName: 'test',
      reason: 'teste',
    ),
    results: results,
    executed: executed,
    sequence: results.keys.toList(),
  );
}

const _piiClient = {
  'name': 'Marcelo DJ',
  'type': 'company',
  'cpf': '123.456.789-00',
  'cnpj': '12.345.678/0001-90',
  'phone': '(11) 99999-9999',
  'whatsApp': '+55 11 99999-9999',
  'email': 'marcelo@example.com',
  'city': 'São Paulo',
};

const _piiAgenda = {
  'title': 'Montagem Festa',
  'kind': 'montagem',
  'startIso': '2026-08-30T14:00:00',
  'localAddress': 'Rua Secreta, 100',
  'notes': 'Nota interna confidencial',
  'venue': 'Espaço Central',
};

const _piiQuote = {
  'number': 'ORC-2026-0001',
  'status': 'approved',
  'clientDisplayName': 'Festa LTDA',
  'eventName': 'Casamento Ana',
  'eventType': 'casamento',
  'eventDateIso': '2026-09-12',
  'totalCents': '2500000',
  'item0Name': 'Som',
  'item0Quantity': '1',
  'internalMargin': '0.42',
  'costBreakdown': 'equipamento=1200',
  'supplierName': 'Fornecedor X',
};

void main() {
  const selector = LocalPlayModelContextSelector();

  group('C5.3 LocalPlayModelContextSelector', () {
    test('1. execução nula retorna seleção vazia', () {
      final selection = selector.select(
        execution: null,
        context: _context,
        sourceText: 'Olá',
      );
      expect(selection.isEmpty, isTrue);
      expect(selection.entries, isEmpty);
    });

    test('2. execução não executada retorna seleção vazia', () {
      final selection = selector.select(
        execution: executionWith(const {}, executed: false),
        context: _context,
        sourceText: 'Olá',
      );
      expect(selection.isEmpty, isTrue);
    });

    test(
      '3. aplica allowlist por módulo e descarta PII (cpf/cnpj/telefone/email/'
      'whatsApp/localAddress/notes/internos)',
      () {
        final selection = selector.select(
          execution: executionWith({
            PlayModule.client.name: found(PlayModule.client, [
              record('Marcelo DJ', attributes: _piiClient),
            ]),
            PlayModule.agenda.name: found(PlayModule.agenda, [
              record('Montagem Festa', attributes: _piiAgenda),
            ]),
            PlayModule.quote.name: found(PlayModule.quote, [
              record('ORC-2026-0001', attributes: _piiQuote),
            ]),
          }),
          context: _context,
          sourceText: 'cliente orçamento agenda',
        );

        expect(selection.entries, hasLength(3));

        final client = selection.entries.firstWhere(
          (e) => e.module == PlayModule.client,
        );
        expect(client.attributes.keys, contains('name'));
        expect(client.attributes.keys, contains('type'));
        expect(client.attributes.keys, contains('city'));
        expect(client.attributes.keys, isNot(contains('cpf')));
        expect(client.attributes.keys, isNot(contains('cnpj')));
        expect(client.attributes.keys, isNot(contains('phone')));
        expect(client.attributes.keys, isNot(contains('whatsApp')));
        expect(client.attributes.keys, isNot(contains('email')));

        final agenda = selection.entries.firstWhere(
          (e) => e.module == PlayModule.agenda,
        );
        expect(agenda.attributes.keys, contains('title'));
        expect(agenda.attributes.keys, contains('kind'));
        expect(agenda.attributes.keys, isNot(contains('localAddress')));
        expect(agenda.attributes.keys, isNot(contains('notes')));

        final quote = selection.entries.firstWhere(
          (e) => e.module == PlayModule.quote,
        );
        expect(quote.attributes.keys, contains('number'));
        expect(quote.attributes.keys, contains('totalCents'));
        expect(quote.attributes.keys, isNot(contains('internalMargin')));
        expect(quote.attributes.keys, isNot(contains('costBreakdown')));
        expect(quote.attributes.keys, isNot(contains('supplierName')));

        // 5 PII client + 2 PII agenda + 3 PII quote = 10 dropped attributes.
        expect(selection.filteredPiiAttributes, 10);
      },
    );

    test('4. limita a 8 registros por módulo (truncatedRecords)', () {
      final agendaRecords = [
        for (var i = 0; i < 12; i++)
          record('Bloco $i', attributes: {'title': 'Bloco $i', 'kind': 'show'}),
      ];
      final selection = selector.select(
        execution: executionWith({
          PlayModule.agenda.name: found(PlayModule.agenda, agendaRecords),
        }),
        context: _context,
        sourceText: 'agenda',
      );

      expect(selection.entries, hasLength(8));
      expect(selection.truncatedRecords, isTrue);
      expect(selection.entries.map((e) => e.displayName).toList(), [
        'Bloco 0',
        'Bloco 1',
        'Bloco 2',
        'Bloco 3',
        'Bloco 4',
        'Bloco 5',
        'Bloco 6',
        'Bloco 7',
      ]);
    });

    test('5. limita por caracteres totais (truncatedChars)', () {
      // 10 registros de quote × 15 atributos allowlisted estouram 2400 chars.
      final records = [
        for (var i = 0; i < 10; i++)
          record(
            'ORC-2026-000$i',
            attributes: {
              'number': 'ORC-2026-000$i',
              'status': 'approved',
              'clientDisplayName': 'Cliente número $i',
              'eventName': 'Evento número $i',
              'eventType': 'casamento',
              'eventDateIso': '2026-09-1$i',
              'validUntilIso': '2026-10-1$i',
              'totalCents': '1500000',
              'item0Name': 'Som',
              'item0Quantity': '1',
              'item1Name': 'Iluminação',
              'item1Quantity': '2',
              'item2Name': 'Palco',
              'item2Quantity': '1',
              'item3Name': 'Camarim',
              'item3Quantity': '1',
              'item4Name': 'DJ',
              'item4Quantity': '1',
            },
          ),
      ];
      final selection = selector.select(
        execution: executionWith({
          PlayModule.quote.name: found(PlayModule.quote, records),
        }),
        context: _context,
        sourceText: 'orçamento',
      );

      expect(selection.entries, isNotEmpty);
      expect(selection.truncatedChars, isTrue);
      expect(selection.totalChars, lessThanOrEqualTo(2400));
    });

    test('6. módulo consultado sem resultados entra em emptyResults', () {
      final selection = selector.select(
        execution: executionWith({
          PlayModule.client.name: PlayModuleQueryResult(
            module: PlayModule.client,
            kind: PlayModuleQueryResultKind.notFound,
          ),
          PlayModule.agenda.name: found(PlayModule.agenda, [
            record('Montagem', attributes: {'title': 'Montagem'}),
          ]),
        }),
        context: _context,
        sourceText: 'cliente agenda',
      );

      expect(selection.emptyResults, contains('client'));
      expect(selection.emptyResults, isNot(contains('agenda')));
    });

    test('7. mapa determinístico ordena chaves de atributos', () {
      final selection = selector.select(
        execution: executionWith({
          PlayModule.quote.name: found(PlayModule.quote, [
            record(
              'ORC-1',
              attributes: {'status': 'approved', 'number': 'ORC-1'},
            ),
          ]),
        }),
        context: _context,
        sourceText: 'orçamento',
      );

      final map = selection.toDeterministicMap();
      expect(map['entryCount'], 1);
      final entries = (map['entries'] as List).cast<Map<String, Object?>>();
      final attributes = (entries.single['attributes'] as Map<String, Object?>)
          .keys
          .toList();
      expect(attributes, ['number', 'status']);
    });
  });
}
