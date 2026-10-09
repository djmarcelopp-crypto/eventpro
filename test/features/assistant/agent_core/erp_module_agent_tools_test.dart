import 'package:eventpro/features/assistant/domain/agent_core/agent_core.dart';
import 'package:eventpro/features/assistant/services/agent_core/erp_module_agent_tools.dart';
import 'package:eventpro/features/contracts/models/contract.dart';
import 'package:eventpro/features/contracts/models/contract_status.dart';
import 'package:eventpro/features/equipment/models/equipment.dart';
import 'package:eventpro/features/equipment/models/equipment_status.dart';
import 'package:eventpro/features/equipment/models/quote_equipment.dart';
import 'package:eventpro/features/equipment/utils/equipment_availability_service.dart';
import 'package:eventpro/features/quotes/models/quote.dart';
import 'package:eventpro/features/quotes/models/quote_client_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_client_type.dart';
import 'package:eventpro/features/quotes/models/quote_event_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_status.dart';
import 'package:eventpro/features/quotes/models/quote_status_history_entry.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../contracts/fakes/fake_contract_repository.dart';
import '../../equipment/fakes/fake_equipment_repository.dart';
import '../../equipment/fakes/fake_quote_equipment_repository.dart';
import '../../quotes/fakes/fake_quote_repository.dart';

final _now = DateTime(2026, 10, 5, 12);
final _saturday = DateTime(2026, 10, 10);

Quote _quote({
  required String id,
  required String number,
  String client = 'João',
  String event = 'Casamento João',
  DateTime? date,
  QuoteStatus status = QuoteStatus.draft,
}) => Quote(
  id: id,
  number: number,
  status: status,
  clientSnapshot: QuoteClientSnapshot(
    sourceClientId: 'client-$id',
    type: QuoteClientType.individual,
    displayName: client,
  ),
  eventSnapshot: QuoteEventSnapshot(name: event, date: date ?? _saturday),
  items: const [],
  subtotalCents: 0,
  discountCents: 0,
  freightCents: 0,
  totalCents: 120000,
  statusHistory: [
    QuoteStatusHistoryEntry(
      previousStatus: null,
      newStatus: status,
      changedAt: _now,
    ),
  ],
  createdAt: _now,
  updatedAt: _now,
);

Equipment _equipment(String id, String name, int total) => Equipment(
  id: id,
  name: name,
  categoryId: 'cat',
  totalQuantity: total,
  status: EquipmentStatus.available,
  createdAt: _now,
  updatedAt: _now,
);

QuoteEquipment _line(String id, String quoteId, String equipmentId, int qty) =>
    QuoteEquipment(
      id: id,
      quoteId: quoteId,
      equipmentId: equipmentId,
      quantity: qty,
      createdAt: _now,
      updatedAt: _now,
    );

Contract _contract({
  required String id,
  required String quoteId,
  required String number,
  ContractStatus status = ContractStatus.signed,
}) => Contract(
  id: id,
  quoteId: quoteId,
  contractNumber: number,
  status: status,
  createdAt: _now,
  updatedAt: _now,
  signedAt: status == ContractStatus.signed ? _now : null,
);

AgentToolCall _call(String name, [Map<String, Object?> args = const {}]) =>
    AgentToolCall(id: 'c1', name: name, arguments: args);

AgentToolContext _ctx() =>
    AgentToolContext(session: AgentSession(), userText: 'missão');

void main() {
  late FakeQuoteRepository quotes;
  late FakeQuoteEquipmentRepository quoteEquipment;
  late FakeEquipmentRepository equipment;
  late FakeContractRepository contracts;

  setUp(() {
    quotes = FakeQuoteRepository(
      initialQuotes: [
        _quote(id: 'q1', number: 'ORC-2026-0001'),
        _quote(
          id: 'q2',
          number: 'ORC-2026-0002',
          client: 'Maria',
          event: 'Formatura Maria',
          date: DateTime(2026, 11, 20),
          status: QuoteStatus.approved,
        ),
      ],
    );
    quoteEquipment = FakeQuoteEquipmentRepository(
      initialItems: [_line('l1', 'q1', 'eq1', 2), _line('l2', 'q1', 'eq2', 1)],
    );
    equipment = FakeEquipmentRepository(
      initialEquipment: [
        _equipment('eq1', 'Caixa de Som', 2),
        _equipment('eq2', 'Microfone', 5),
      ],
    );
    contracts = FakeContractRepository(
      initialContracts: [
        _contract(id: 'ctr1', quoteId: 'q1', number: 'CTR-2026-0001'),
      ],
    );
  });

  group('FASE 2 — find_quote', () {
    test('acha por data do evento e devolve o número público', () async {
      final tool = FindQuoteAgentTool(quotes);
      final result = await tool.handle(
        _call('find_quote', {'dateFrom': '2026-10-10', 'dateTo': '2026-10-10'}),
        _ctx(),
      );

      expect(result.ok, isTrue);
      final data = result.data! as Map;
      expect(data['totalMatched'], 1);
      final record = (data['records']! as List).single as Map;
      expect(record['quoteNumber'], 'ORC-2026-0001');
      expect(record['client'], 'João');
      expect(record['eventName'], 'Casamento João');
    });

    test('acha por cliente e devolve vazio quando não há match', () async {
      final tool = FindQuoteAgentTool(quotes);
      final found = await tool.handle(
        _call('find_quote', {'clientContains': 'maria'}),
        _ctx(),
      );
      expect((found.data! as Map)['totalMatched'], 1);

      final none = await tool.handle(
        _call('find_quote', {'clientContains': 'inexistente'}),
        _ctx(),
      );
      expect((none.data! as Map)['totalMatched'], 0);
    });

    test('acha por número público', () async {
      final tool = FindQuoteAgentTool(quotes);
      final result = await tool.handle(
        _call('find_quote', {'quoteNumber': 'orc-2026-0002'}),
        _ctx(),
      );
      final record = ((result.data! as Map)['records']! as List).single as Map;
      expect(record['quoteId'], 'q2');
    });
  });

  group('FASE 2 — list_quote_equipment', () {
    test(
      'sem itens comerciais, cai na alocação física de estoque (legado)',
      () async {
        final tool = ListQuoteEquipmentAgentTool(
          quotes,
          quoteEquipment,
          equipment,
        );
        final result = await tool.handle(
          _call('list_quote_equipment', {'quoteNumber': 'ORC-2026-0001'}),
          _ctx(),
        );

        expect(result.ok, isTrue);
        final data = result.data! as Map;
        expect(data['totalItems'], 2);
        final items = (data['items']! as List).cast<Map>();
        expect(
          items.map((i) => i['name']),
          containsAll(['Caixa de Som', 'Microfone']),
        );
        expect(
          items.firstWhere((i) => i['equipmentId'] == 'eq1')['quantity'],
          2,
        );
      },
    );

    test('orçamento inexistente vira falha tipada', () async {
      final tool = ListQuoteEquipmentAgentTool(
        quotes,
        quoteEquipment,
        equipment,
      );
      final result = await tool.handle(
        _call('list_quote_equipment', {'quoteNumber': 'ORC-9999-0001'}),
        _ctx(),
      );
      expect(result.ok, isFalse);
      expect(result.error, 'quote_not_found');
    });
  });

  group('FASE 2 — check_equipment_availability', () {
    test('aponta o item sem saldo e mantém os demais disponíveis', () async {
      final tool = CheckEquipmentAvailabilityAgentTool(
        EquipmentAvailabilityService(
          equipmentRepository: equipment,
          quoteEquipmentRepository: quoteEquipment,
          quoteRepository: quotes,
        ),
        equipment,
      );
      final result = await tool.handle(
        _call('check_equipment_availability', {
          'equipmentNames': 'Caixa de Som, Microfone',
        }),
        _ctx(),
      );

      expect(result.ok, isTrue);
      final data = result.data! as Map;
      expect(data['ready'], isFalse);
      expect(data['missing'], ['Caixa de Som']);
      final items = (data['items']! as List).cast<Map>();
      final caixa = items.firstWhere((i) => i['equipmentId'] == 'eq1');
      expect(caixa['totalQuantity'], 2);
      expect(caixa['reservedQuantity'], 2);
      expect(caixa['availableQuantity'], 0);
      expect(caixa['level'], 'unavailable');
      final mic = items.firstWhere((i) => i['equipmentId'] == 'eq2');
      expect(mic['availableQuantity'], 4);
    });

    test('sem filtro devolve todo o estoque', () async {
      final tool = CheckEquipmentAvailabilityAgentTool(
        EquipmentAvailabilityService(
          equipmentRepository: equipment,
          quoteEquipmentRepository: quoteEquipment,
          quoteRepository: quotes,
        ),
        equipment,
      );
      final result = await tool.handle(
        _call('check_equipment_availability'),
        _ctx(),
      );
      expect((result.data! as Map)['totalMatched'], 2);
    });
  });

  group('FASE 2 — check_event_contract', () {
    test('devolve o contrato vinculado ao orçamento', () async {
      final tool = ContractForQuoteAgentTool(quotes, contracts);
      final result = await tool.handle(
        _call('check_event_contract', {'quoteNumber': 'ORC-2026-0001'}),
        _ctx(),
      );

      expect(result.ok, isTrue);
      final data = result.data! as Map;
      expect(data['found'], isTrue);
      expect(data['contractNumber'], 'CTR-2026-0001');
      expect(data['status'], 'signed');
      expect(data['isActive'], isTrue);
    });

    test('orçamento sem contrato devolve found=false com motivo', () async {
      final tool = ContractForQuoteAgentTool(quotes, contracts);
      final result = await tool.handle(
        _call('check_event_contract', {'clientContains': 'Maria'}),
        _ctx(),
      );
      final data = result.data! as Map;
      expect(data['found'], isFalse);
      expect(data['reason'], 'no_contract');
    });

    test('orçamento inexistente não é erro: devolve reason', () async {
      final tool = ContractForQuoteAgentTool(quotes, contracts);
      final result = await tool.handle(
        _call('check_event_contract', {'quoteNumber': 'ORC-9999-0001'}),
        _ctx(),
      );
      expect(result.ok, isTrue);
      expect((result.data! as Map)['reason'], 'quote_not_found');
    });
  });
}
