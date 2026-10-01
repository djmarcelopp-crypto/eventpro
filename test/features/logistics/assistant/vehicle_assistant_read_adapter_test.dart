import 'package:eventpro/features/assistant/models/assistant_module_data_source.dart';
import 'package:eventpro/features/assistant/models/assistant_read_filter.dart';
import 'package:eventpro/features/assistant/models/assistant_read_pagination.dart';
import 'package:eventpro/features/assistant/models/assistant_read_projection.dart';
import 'package:eventpro/features/assistant/models/assistant_read_query.dart';
import 'package:eventpro/features/logistics/assistant/vehicle_assistant_read_adapter.dart';
import 'package:eventpro/features/logistics/models/vehicle.dart';
import 'package:eventpro/features/logistics/models/vehicle_status.dart';
import 'package:eventpro/features/logistics/models/vehicle_type.dart';
import 'package:eventpro/features/logistics/utils/vehicle_query_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fakes/fake_vehicle_repository.dart';
import '../fakes/fake_vehicle_type_repository.dart';

void main() {
  group('VehicleAssistantReadAdapter', () {
    late FakeVehicleRepository repository;
    late VehicleAssistantReadAdapter adapter;

    Vehicle build({
      String id = 'v-1',
      String plate = 'ABC-1234',
      String vehicleTypeId = 'type-van',
      VehicleStatus status = VehicleStatus.available,
      String description = '',
      String observations = 'observação administrativa interna',
    }) {
      return Vehicle(
        id: id,
        plate: plate,
        vehicleTypeId: vehicleTypeId,
        payloadCapacityKg: 1200,
        volumeCapacityM3: 8,
        status: status,
        description: description,
        observations: observations,
        createdAt: DateTime.utc(2026, 1, 1),
        updatedAt: DateTime.utc(2026, 1, 2),
      );
    }

    VehicleType type({required String id, required String name}) {
      return VehicleType(
        id: id,
        name: name,
        createdAt: DateTime.utc(2026, 1, 1),
        updatedAt: DateTime.utc(2026, 1, 1),
      );
    }

    setUp(() {
      repository = FakeVehicleRepository(initialVehicles: [build()]);
    });

    VehicleAssistantReadAdapter createAdapter({int maxScan = 500}) {
      return VehicleAssistantReadAdapter(
        VehicleQueryService(
          vehicleRepository: repository,
          typeRepository: FakeVehicleTypeRepository(
            initialTypes: [type(id: 'type-van', name: 'Van')],
          ),
          maxScan: maxScan,
        ),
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
        module: AssistantReadModules.vehicle,
        filters: filters,
        projection: projection,
        pagination: AssistantReadPagination(offset: 0, limit: limit),
      );
    }

    test('declara o módulo vehicle e só suporta esse módulo', () {
      adapter = createAdapter();

      expect(adapter.module, AssistantReadModules.vehicle);
      expect(adapter.supports(query()), isTrue);
      expect(
        adapter.supports(
          AssistantReadQuery(
            id: 'x',
            requestId: 'y',
            module: AssistantReadModules.operationalLot,
          ),
        ),
        isFalse,
      );
    });

    test('devolve o veículo com atributos allowlistados', () async {
      adapter = createAdapter();

      final result = await adapter.execute(query());

      expect(result.valid, isTrue);
      final record = result.records.single;
      expect(record.displayName, 'ABC-1234');
      expect(record.attributes['plate'], 'ABC-1234');
      expect(record.attributes['type'], 'Van');
      expect(record.attributes['status'], 'available');
      expect(record.attributes['payloadCapacityKg'], '1200.0');
      expect(record.attributes['volumeCapacityM3'], '8.0');
      expect(result.metadata.totalMatched, 1);
    });

    test('CP-5 nunca expõe vehicleTypeId nem observações internas', () async {
      adapter = createAdapter();

      final result = await adapter.execute(query());
      final attributes = result.records.single.attributes;

      expect(attributes.containsKey('vehicleTypeId'), isFalse);
      expect(attributes.containsKey('observations'), isFalse);
      expect(attributes.containsValue('type-van'), isFalse);

      final blob = '$attributes ${result.toDeterministicMap()}';
      expect(blob.contains('observação administrativa interna'), isFalse);
    });

    test('status eq filtra pela disponibilidade da frota', () async {
      repository = FakeVehicleRepository(
        initialVehicles: [
          build(id: 'v-1', plate: 'ABC-1234'),
          build(
            id: 'v-2',
            plate: 'XYZ-9876',
            status: VehicleStatus.maintenance,
          ),
        ],
      );
      adapter = createAdapter();

      final result = await adapter.execute(
        query(
          filters: const [
            AssistantReadFilter(
              field: 'status',
              operator: 'eq',
              value: 'maintenance',
            ),
          ],
        ),
      );

      expect(result.records.map((r) => r.id), ['v-2']);
    });

    test('status in aceita lista separada por vírgula', () async {
      repository = FakeVehicleRepository(
        initialVehicles: [
          build(id: 'v-1', plate: 'ABC-1234'),
          build(
            id: 'v-2',
            plate: 'XYZ-9876',
            status: VehicleStatus.maintenance,
          ),
          build(
            id: 'v-3',
            plate: 'DEF-0001',
            status: VehicleStatus.inactive,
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
              value: 'maintenance,inactive',
            ),
          ],
        ),
      );

      expect(result.records.map((r) => r.id).toSet(), {'v-2', 'v-3'});
    });

    test('filtro de placa funciona como busca por termo', () async {
      adapter = createAdapter();

      final found = await adapter.execute(
        query(
          filters: const [
            AssistantReadFilter(
              field: 'plate',
              operator: 'contains',
              value: 'abc',
            ),
          ],
        ),
      );
      final notFound = await adapter.execute(
        query(
          filters: const [
            AssistantReadFilter(
              field: 'plate',
              operator: 'contains',
              value: 'zzz',
            ),
          ],
        ),
      );

      expect(found.records, hasLength(1));
      expect(notFound.records, isEmpty);
    });

    test('alias name also busca pela placa', () async {
      adapter = createAdapter();

      final result = await adapter.execute(
        query(
          filters: const [
            AssistantReadFilter(
              field: 'name',
              operator: 'contains',
              value: '1234',
            ),
          ],
        ),
      );

      expect(result.records, hasLength(1));
    });

    test('status desconhecido vira warning, não exceção', () async {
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
      expect(
        result.metadata.warnings.any(
          (w) => w.contains('status desconhecido ignorado'),
        ),
        isTrue,
      );
      expect(result.records, hasLength(1));
    });

    test('janela de datas é ignorada com warning explícito', () async {
      adapter = createAdapter();

      final result = await adapter.execute(
        query(
          filters: const [
            AssistantReadFilter(
              field: 'from',
              operator: 'gte',
              value: '2026-01-01',
            ),
          ],
        ),
      );

      expect(result.valid, isTrue);
      expect(
        result.metadata.warnings.any((w) => w.contains('Logística')),
        isTrue,
      );
    });

    test('projeção estreita os atributos devolvidos', () async {
      adapter = createAdapter();

      final result = await adapter.execute(
        query(projection: const AssistantReadProjection(fields: ['plate'])),
      );

      expect(result.records.single.attributes.keys, ['plate']);
    });

    test('varredura limitada é reportada em warnings', () async {
      repository = FakeVehicleRepository(
        initialVehicles: [
          build(id: 'v-1', plate: 'AAA-0001'),
          build(id: 'v-2', plate: 'BBB-0002'),
          build(id: 'v-3', plate: 'CCC-0003'),
        ],
      );
      adapter = createAdapter(maxScan: 2);

      final result = await adapter.execute(query(limit: 10));

      expect(result.metadata.warnings, isNotEmpty);
      expect(result.metadata.warnings.first, contains('Varredura limitada'));
    });

    test('frota vazia é resultado válido, não erro', () async {
      repository = FakeVehicleRepository();
      adapter = createAdapter();

      final result = await adapter.execute(query());

      expect(result.valid, isTrue);
      expect(result.records, isEmpty);
      expect(result.metadata.totalMatched, 0);
    });
  });
}
