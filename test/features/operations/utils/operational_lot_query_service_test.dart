import 'package:eventpro/features/operations/data/repositories/operational_lot_repository.dart';
import 'package:eventpro/features/operations/models/lot_checklist_item.dart';
import 'package:eventpro/features/operations/models/lot_equipment_item.dart';
import 'package:eventpro/features/operations/models/lot_team_member.dart';
import 'package:eventpro/features/operations/models/lot_vehicle.dart';
import 'package:eventpro/features/operations/models/operational_lot.dart';
import 'package:eventpro/features/operations/models/operational_lot_status.dart';
import 'package:eventpro/features/operations/utils/operational_lot_query_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fakes/fake_operational_lot_repository.dart';

/// Conta toda tentativa de escrita — a prova de que o serviço é só leitura.
class _SpyOperationalLotRepository implements OperationalLotRepository {
  _SpyOperationalLotRepository(this._inner);

  final OperationalLotRepository _inner;
  var insertCalls = 0;
  var updateCalls = 0;
  var deleteCalls = 0;
  var createLotCalls = 0;

  @override
  Future<List<OperationalLot>> listAll() => _inner.listAll();

  @override
  Future<OperationalLot?> findById(String id) => _inner.findById(id);

  @override
  Future<OperationalLot?> findByNumber(String number) =>
      _inner.findByNumber(number);

  @override
  Future<List<OperationalLot>> listByQuoteId(String quoteId) =>
      _inner.listByQuoteId(quoteId);

  @override
  Future<List<OperationalLot>> listByStatus(OperationalLotStatus status) =>
      _inner.listByStatus(status);

  @override
  Future<void> insert(OperationalLot lot) async {
    insertCalls++;
    await _inner.insert(lot);
  }

  @override
  Future<void> update(OperationalLot lot) async {
    updateCalls++;
    await _inner.update(lot);
  }

  @override
  Future<void> delete(String id) async {
    deleteCalls++;
    await _inner.delete(id);
  }

  @override
  Future<OperationalLot> createLot({
    required int year,
    required OperationalLot lot,
    required List<LotEquipmentItem> equipmentItems,
    required List<LotTeamMember> teamMembers,
    required List<LotVehicle> vehicles,
    required List<LotChecklistItem> checklistItems,
  }) async {
    createLotCalls++;
    return _inner.createLot(
      year: year,
      lot: lot,
      equipmentItems: equipmentItems,
      teamMembers: teamMembers,
      vehicles: vehicles,
      checklistItems: checklistItems,
    );
  }
}

OperationalLot _lot({
  required String id,
  String number = 'LOT-2026-0001',
  String quoteId = 'q-1',
  OperationalLotStatus status = OperationalLotStatus.planned,
  DateTime? createdAt,
  DateTime? updatedAt,
  DateTime? eventDate,
  DateTime? eventEndDate,
  String? eventName,
  String? clientName,
  String? venueName,
}) {
  final created = createdAt ?? DateTime.utc(2026, 1, 1);
  return OperationalLot(
    id: id,
    quoteId: quoteId,
    number: number,
    status: status,
    createdAt: created,
    updatedAt: updatedAt ?? created,
    eventDate: eventDate,
    eventEndDate: eventEndDate,
    eventName: eventName,
    clientName: clientName,
    venueName: venueName,
  );
}

void main() {
  group('OperationalLotQueryService — filtros', () {
    late _SpyOperationalLotRepository spy;
    late OperationalLotQueryService service;

    setUp(() {
      spy = _SpyOperationalLotRepository(
        FakeOperationalLotRepository(
          initialLots: [
            _lot(
              id: 'lot-1',
              number: 'LOT-2026-0001',
              quoteId: 'q-1',
              status: OperationalLotStatus.preparing,
              createdAt: DateTime.utc(2026, 1, 1),
              eventDate: DateTime.utc(2026, 5, 10),
            ),
            _lot(
              id: 'lot-2',
              number: 'LOT-2026-0002',
              quoteId: 'q-2',
              status: OperationalLotStatus.finalized,
              createdAt: DateTime.utc(2026, 3, 1),
              eventDate: DateTime.utc(2026, 7, 20),
            ),
            _lot(
              id: 'lot-3',
              number: 'LOT-2026-0003',
              quoteId: 'q-1',
              status: OperationalLotStatus.cancelled,
              createdAt: DateTime.utc(2026, 2, 1),
            ),
          ],
        ),
      );
      service = OperationalLotQueryService(spy);
    });

    Future<List<String>> run({
      String? id,
      String? number,
      bool numberContains = false,
      Set<OperationalLotStatus>? statuses,
      String? quoteId,
      int offset = 0,
      int limit = 20,
      String sortField = 'createdAt',
      bool ascending = false,
    }) async {
      final page = await service.query(
        id: id,
        number: number,
        numberContains: numberContains,
        statuses: statuses,
        quoteId: quoteId,
        offset: offset,
        limit: limit,
        sortField: sortField,
        ascending: ascending,
      );
      return page.items.map((item) => item.lot.id).toList(growable: false);
    }

    test('sem filtro devolve tudo, mais recente primeiro', () async {
      expect(await run(), ['lot-2', 'lot-3', 'lot-1']);
    });

    test('number eq casa exatamente, ignorando caixa', () async {
      expect(await run(number: 'lot-2026-0002'), ['lot-2']);
      expect(await run(number: 'LOT-2026-0002-EXTRA'), isEmpty);
    });

    test('number contains encontra fragmento', () async {
      expect(await run(number: '2026', numberContains: true), hasLength(3));
    });

    test('status eq e in filtram pelo ciclo operacional', () async {
      expect(await run(statuses: {OperationalLotStatus.preparing}), ['lot-1']);
      expect(
        (await run(
          statuses: {
            OperationalLotStatus.finalized,
            OperationalLotStatus.cancelled,
          },
        )).toSet(),
        {'lot-2', 'lot-3'},
      );
    });

    test('quoteId filtra pelos lotes daquele orçamento', () async {
      expect((await run(quoteId: 'q-1')).toSet(), {'lot-1', 'lot-3'});
    });

    test('paginação recorta a página sem perder o total', () async {
      final page = await service.query(offset: 1, limit: 1);
      expect(page.items.single.lot.id, 'lot-3');
      expect(page.totalMatched, 3);
      expect(page.scannedCount, 3);
      expect(page.scanCapped, isFalse);
    });

    test('ordenação explícita por número é respeitada', () async {
      expect(await run(sortField: 'number', ascending: true), [
        'lot-1',
        'lot-2',
        'lot-3',
      ]);
    });

    test('ordenação por data do evento coloca nulos por último', () async {
      expect(await run(sortField: 'eventDate', ascending: true), [
        'lot-1',
        'lot-2',
        'lot-3',
      ]);
    });

    test('id ignora a varredura e usa findById', () async {
      expect(await run(id: 'lot-3'), ['lot-3']);
      expect(await run(id: 'nao-existe'), isEmpty);
    });

    test('id combinado com filtro que não casa devolve vazio', () async {
      expect(await run(id: 'lot-1', number: 'LOT-2026-0002'), isEmpty);
    });

    test('varredura é limitada por maxScan', () async {
      final capped = OperationalLotQueryService(spy, maxScan: 2);
      final page = await capped.query(offset: 0, limit: 20);
      expect(page.scannedCount, 2);
      expect(page.scanCapped, isTrue);
    });

    test('findByNumber e listByQuoteId delegam ao repositório', () async {
      expect((await service.findByNumber('LOT-2026-0002'))?.id, 'lot-2');
      expect(
        (await service.listByQuoteId('q-1')).map((l) => l.id).toSet(),
        {'lot-1', 'lot-3'},
      );
    });

    test('CP-5 é somente leitura: nenhuma escrita é tentada', () async {
      await run();
      await run(number: 'LOT-2026-0001');
      await run(statuses: {OperationalLotStatus.preparing});
      await run(quoteId: 'q-1');
      await service.findById('lot-1');
      await service.findByNumber('LOT-2026-0001');
      await service.listByQuoteId('q-1');

      expect(spy.insertCalls, 0);
      expect(spy.updateCalls, 0);
      expect(spy.deleteCalls, 0);
      expect(spy.createLotCalls, 0);
    });
  });
}
