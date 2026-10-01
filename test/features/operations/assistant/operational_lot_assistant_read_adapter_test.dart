import 'package:eventpro/features/assistant/models/assistant_module_data_source.dart';
import 'package:eventpro/features/assistant/models/assistant_read_filter.dart';
import 'package:eventpro/features/assistant/models/assistant_read_pagination.dart';
import 'package:eventpro/features/assistant/models/assistant_read_projection.dart';
import 'package:eventpro/features/assistant/models/assistant_read_query.dart';
import 'package:eventpro/features/operations/assistant/operational_lot_assistant_read_adapter.dart';
import 'package:eventpro/features/operations/models/operational_lot.dart';
import 'package:eventpro/features/operations/models/operational_lot_status.dart';
import 'package:eventpro/features/operations/utils/operational_lot_query_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fakes/fake_operational_lot_repository.dart';

void main() {
  group('OperationalLotAssistantReadAdapter', () {
    late FakeOperationalLotRepository repository;
    late OperationalLotAssistantReadAdapter adapter;

    OperationalLot build({
      String id = 'lot-1',
      String number = 'LOT-2026-0001',
      String quoteId = 'quote-interno-xyz',
      OperationalLotStatus status = OperationalLotStatus.preparing,
      String? eventName = 'Casamento Silva',
      String? clientName = 'Maria Silva',
      DateTime? eventDate,
      DateTime? eventEndDate,
      String? venueName = 'Espaço Aurora',
      String? responsibleTeamMemberId = 'team-interno-999',
      String? notes = 'conversa interna da operação',
    }) {
      return OperationalLot(
        id: id,
        quoteId: quoteId,
        number: number,
        status: status,
        createdAt: DateTime.utc(2026, 1, 1),
        updatedAt: DateTime.utc(2026, 1, 2),
        eventName: eventName,
        clientName: clientName,
        eventDate: eventDate,
        eventEndDate: eventEndDate,
        venueName: venueName,
        responsibleTeamMemberId: responsibleTeamMemberId,
        notes: notes,
      );
    }

    setUp(() {
      repository = FakeOperationalLotRepository(initialLots: [build()]);
    });

    OperationalLotAssistantReadAdapter createAdapter({int maxScan = 500}) {
      return OperationalLotAssistantReadAdapter(
        OperationalLotQueryService(repository, maxScan: maxScan),
        dataSource: AssistantModuleDataSource.test,
      );
    }

    AssistantReadQuery query({
      List<AssistantReadFilter> filters = const [],
      AssistantReadProjection projection = const AssistantReadProjection(),
      int limit = 5,
    }) {
      return AssistantReadQuery(
        id: 'rq-1',
        requestId: 'req-1',
        module: AssistantReadModules.operationalLot,
        filters: filters,
        projection: projection,
        pagination: AssistantReadPagination(offset: 0, limit: limit),
      );
    }

    test('declara o módulo operationalLot e só suporta esse módulo', () {
      adapter = createAdapter();

      expect(adapter.module, AssistantReadModules.operationalLot);
      expect(adapter.supports(query()), isTrue);
      expect(
        adapter.supports(
          AssistantReadQuery(
            id: 'x',
            requestId: 'y',
            module: AssistantReadModules.vehicle,
          ),
        ),
        isFalse,
      );
    });

    test('devolve o lote com atributos allowlistados', () async {
      adapter = createAdapter();
      repository = FakeOperationalLotRepository(
        initialLots: [
          build(
            eventDate: DateTime.utc(2026, 5, 10),
            eventEndDate: DateTime.utc(2026, 5, 11),
          ),
        ],
      );
      adapter = createAdapter();

      final result = await adapter.execute(query());

      expect(result.valid, isTrue);
      final record = result.records.single;
      expect(record.displayName, 'LOT-2026-0001');
      expect(record.attributes['number'], 'LOT-2026-0001');
      expect(record.attributes['status'], 'preparing');
      expect(record.attributes['statusLabel'], isNotEmpty);
      expect(record.attributes['eventName'], 'Casamento Silva');
      expect(record.attributes['clientName'], 'Maria Silva');
      expect(record.attributes['eventDate'], '2026-05-10');
      expect(record.attributes['eventEndDate'], '2026-05-11');
      expect(record.attributes['venueName'], 'Espaço Aurora');
      expect(result.metadata.totalMatched, 1);
    });

    test('atributos vazios ou nulos não viram chave', () async {
      repository = FakeOperationalLotRepository(
        initialLots: [
          build(
            eventName: '   ',
            clientName: null,
            venueName: null,
            eventDate: null,
            eventEndDate: null,
          ),
        ],
      );
      adapter = createAdapter();

      final attributes = (await adapter.execute(query())).records.single.attributes;

      expect(attributes.containsKey('eventName'), isFalse);
      expect(attributes.containsKey('clientName'), isFalse);
      expect(attributes.containsKey('venueName'), isFalse);
      expect(attributes.containsKey('eventDate'), isFalse);
      expect(attributes.containsKey('eventEndDate'), isFalse);
    });

    test('CP-5 nunca expõe quoteId, responsável nem notas internas', () async {
      adapter = createAdapter();

      final result = await adapter.execute(query());
      final record = result.records.single;

      expect(record.attributes.containsKey('quoteId'), isFalse);
      expect(record.attributes.containsKey('responsibleTeamMemberId'), isFalse);
      expect(record.attributes.containsKey('notes'), isFalse);

      final blob = '${record.attributes} ${result.toDeterministicMap()}';
      expect(blob.contains('quote-interno-xyz'), isFalse);
      expect(blob.contains('team-interno-999'), isFalse);
      expect(blob.contains('conversa interna da operação'), isFalse);
    });

    test('filtro number eq casa o número público exato', () async {
      repository = FakeOperationalLotRepository(
        initialLots: [
          build(id: 'lot-1', number: 'LOT-2026-0001'),
          build(id: 'lot-2', number: 'LOT-2026-0002'),
        ],
      );
      adapter = createAdapter();

      final result = await adapter.execute(
        query(
          filters: const [
            AssistantReadFilter(
              field: 'number',
              operator: 'eq',
              value: 'LOT-2026-0002',
            ),
          ],
        ),
      );

      expect(result.records.map((r) => r.id), ['lot-2']);
    });

    test('filtro number contains encontra fragmento', () async {
      repository = FakeOperationalLotRepository(
        initialLots: [
          build(id: 'lot-1', number: 'LOT-2025-0009'),
          build(id: 'lot-2', number: 'LOT-2026-0001'),
        ],
      );
      adapter = createAdapter();

      final result = await adapter.execute(
        query(
          filters: const [
            AssistantReadFilter(
              field: 'number',
              operator: 'contains',
              value: '2026',
            ),
          ],
        ),
      );

      expect(result.records.map((r) => r.id), ['lot-2']);
    });

    test('status in filtra pelo ciclo operacional do lote', () async {
      repository = FakeOperationalLotRepository(
        initialLots: [
          build(id: 'lot-1', status: OperationalLotStatus.preparing),
          build(
            id: 'lot-2',
            number: 'LOT-2026-0002',
            status: OperationalLotStatus.finalized,
          ),
        ],
      );
      adapter = createAdapter();

      final result = await adapter.execute(
        query(
          filters: const [
            AssistantReadFilter(
              field: 'status',
              operator: 'in',
              value: 'finalized,cancelled',
            ),
          ],
        ),
      );

      expect(result.records.map((r) => r.id), ['lot-2']);
    });

    test('filtro de status desconhecido vira warning, não exceção', () async {
      adapter = createAdapter();

      final result = await adapter.execute(
        query(
          filters: const [
            AssistantReadFilter(
              field: 'status',
              operator: 'eq',
              value: 'em rota',
            ),
          ],
        ),
      );

      expect(result.valid, isTrue);
      expect(result.metadata.warnings, isNotEmpty);
      expect(result.records, hasLength(1));
    });

    test('janela de datas é ignorada com warning explícito', () async {
      adapter = createAdapter();

      final result = await adapter.execute(
        query(
          filters: const [
            AssistantReadFilter(field: 'from', operator: 'eq', value: '2026-01-01'),
          ],
        ),
      );

      expect(result.valid, isTrue);
      expect(
        result.metadata.warnings.any((w) => w.contains('Operações')),
        isTrue,
      );
    });

    test('projeção estreita os atributos devolvidos', () async {
      adapter = createAdapter();

      final result = await adapter.execute(
        query(projection: const AssistantReadProjection(fields: ['status'])),
      );

      expect(result.records.single.attributes.keys, ['status']);
    });

    test('varredura limitada é reportada em warnings', () async {
      repository = FakeOperationalLotRepository(
        initialLots: [
          build(id: 'lot-1'),
          build(id: 'lot-2', number: 'LOT-2026-0002'),
          build(id: 'lot-3', number: 'LOT-2026-0003'),
        ],
      );
      adapter = createAdapter(maxScan: 2);

      final result = await adapter.execute(query(limit: 10));

      expect(result.metadata.warnings, isNotEmpty);
      expect(result.metadata.warnings.first, contains('Varredura limitada'));
    });

    test('lista vazia é resultado válido, não erro', () async {
      repository = FakeOperationalLotRepository();
      adapter = createAdapter();

      final result = await adapter.execute(query());

      expect(result.valid, isTrue);
      expect(result.records, isEmpty);
      expect(result.metadata.totalMatched, 0);
    });
  });
}
