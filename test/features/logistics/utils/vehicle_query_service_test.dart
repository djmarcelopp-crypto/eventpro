import 'package:eventpro/features/logistics/data/repositories/vehicle_repository.dart';
import 'package:eventpro/features/logistics/models/vehicle.dart';
import 'package:eventpro/features/logistics/models/vehicle_status.dart';
import 'package:eventpro/features/logistics/models/vehicle_type.dart';
import 'package:eventpro/features/logistics/utils/vehicle_query_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fakes/fake_vehicle_repository.dart';
import '../fakes/fake_vehicle_type_repository.dart';

/// Conta toda tentativa de escrita — a prova de que o serviço é só leitura.
class _SpyVehicleRepository implements VehicleRepository {
  _SpyVehicleRepository(this._inner);

  final VehicleRepository _inner;
  var insertCalls = 0;
  var updateCalls = 0;
  var deleteCalls = 0;

  @override
  Future<List<Vehicle>> listAll() => _inner.listAll();

  @override
  Future<Vehicle?> findById(String id) => _inner.findById(id);

  @override
  Future<void> insert(Vehicle vehicle) async {
    insertCalls++;
    await _inner.insert(vehicle);
  }

  @override
  Future<void> update(Vehicle vehicle) async {
    updateCalls++;
    await _inner.update(vehicle);
  }

  @override
  Future<void> delete(String id) async {
    deleteCalls++;
    await _inner.delete(id);
  }
}

Vehicle _vehicle({
  required String id,
  required String plate,
  String vehicleTypeId = 'type-van',
  VehicleStatus status = VehicleStatus.available,
  String description = '',
  double payloadCapacityKg = 1200,
  double volumeCapacityM3 = 8,
}) {
  return Vehicle(
    id: id,
    plate: plate,
    vehicleTypeId: vehicleTypeId,
    payloadCapacityKg: payloadCapacityKg,
    volumeCapacityM3: volumeCapacityM3,
    status: status,
    description: description,
    createdAt: DateTime.utc(2026, 1, 1),
    updatedAt: DateTime.utc(2026, 1, 1),
  );
}

VehicleType _type({required String id, required String name}) {
  return VehicleType(
    id: id,
    name: name,
    createdAt: DateTime.utc(2026, 1, 1),
    updatedAt: DateTime.utc(2026, 1, 1),
  );
}

void main() {
  group('VehicleQueryService — filtros', () {    late _SpyVehicleRepository spy;
    late VehicleQueryService service;

    setUp(() {
      spy = _SpyVehicleRepository(
        FakeVehicleRepository(
          initialVehicles: [
            _vehicle(
              id: 'v-1',
              plate: 'ABC-1234',
              vehicleTypeId: 'type-van',
              status: VehicleStatus.available,
            ),
            _vehicle(
              id: 'v-2',
              plate: 'XYZ-9876',
              vehicleTypeId: 'type-truck',
              status: VehicleStatus.maintenance,
              description: 'Caminhão de palco',
            ),
            _vehicle(
              id: 'v-3',
              plate: 'DEF-0001',
              vehicleTypeId: 'type-van',
              status: VehicleStatus.inactive,
            ),
          ],
        ),
      );
      service = VehicleQueryService(vehicleRepository: spy);
    });

    test('sem filtro devolve a frota ordenada por placa', () async {
      final page = await service.query();

      expect(page.items.map((i) => i.vehicle.id), ['v-1', 'v-3', 'v-2']);
      expect(page.totalMatched, 3);
      expect(page.scanCapped, isFalse);
    });

    test('status eq filtra por disponibilidade', () async {
      final page = await service.query(status: VehicleStatus.maintenance);

      expect(page.items.single.vehicle.id, 'v-2');
      expect(page.totalMatched, 1);
    });

    test('status in aceita mais de um estado', () async {
      final page = await service.query(
        statuses: {VehicleStatus.available, VehicleStatus.inactive},
      );

      expect(page.items.map((i) => i.vehicle.id).toSet(), {'v-1', 'v-3'});
    });

    test('placa ignora caixa e encontra fragmento', () async {
      expect((await service.query(plateContains: 'abc')).items.single.vehicle.id,
          'v-1');
      expect((await service.query(plateContains: 'def-')).items.single.vehicle.id,
          'v-3');
      expect((await service.query(plateContains: 'zzz')).items, isEmpty);
    });

    test('busca também alcança a descrição do veículo', () async {
      final page = await service.query(plateContains: 'caminhao');

      expect(page.items.single.vehicle.id, 'v-2');
    });

    test('paginação recorta a página sem perder o total', () async {
      final page = await service.query(offset: 1, limit: 1);

      expect(page.items.single.vehicle.id, 'v-3');
      expect(page.totalMatched, 3);
      expect(page.scannedCount, 3);
    });

    test('offset negativo e limit inválido são saneados', () async {
      final page = await service.query(offset: -5, limit: 0);

      expect(page.items, hasLength(1));
      expect(page.items.single.vehicle.id, 'v-1');
    });

    test('varredura é limitada por maxScan e sinalizada', () async {
      final capped = VehicleQueryService(vehicleRepository: spy, maxScan: 2);
      final page = await capped.query(limit: 10);

      expect(page.scannedCount, 2);
      expect(page.scanCapped, isTrue);
      expect(page.items, hasLength(2));
    });

    test('nome do tipo é resolvido quando o repositório está disponível',
        () async {
      final withTypes = VehicleQueryService(
        vehicleRepository: spy,
        typeRepository: FakeVehicleTypeRepository(
          initialTypes: [
            _type(id: 'type-van', name: 'Van'),
            _type(id: 'type-truck', name: 'Caminhão'),
          ],
        ),
      );

      final page = await withTypes.query();
      final byId = {for (final i in page.items) i.vehicle.id: i.typeName};

      expect(byId['v-1'], 'Van');
      expect(byId['v-2'], 'Caminhão');
    });

    test('sem repositório de tipos o nome do tipo fica nulo', () async {
      final page = await service.query();

      expect(page.items.every((i) => i.typeName == null), isTrue);
    });

    test('findById lê direto do repositório', () async {
      expect((await service.findById('v-2'))?.plate, 'XYZ-9876');
      expect(await service.findById('nao-existe'), isNull);
    });

    test('CP-5 é somente leitura: nenhuma escrita é tentada', () async {
      await service.query();
      await service.query(status: VehicleStatus.available);
      await service.query(plateContains: 'abc');
      await service.findById('v-1');

      expect(spy.insertCalls, 0);
      expect(spy.updateCalls, 0);
      expect(spy.deleteCalls, 0);
    });
  });
}
