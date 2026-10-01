import 'package:eventpro/features/contracts/data/repositories/contract_repository.dart';
import 'package:eventpro/features/contracts/models/contract.dart';
import 'package:eventpro/features/contracts/models/contract_status.dart';
import 'package:eventpro/features/contracts/utils/contract_query_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fakes/fake_contract_repository.dart';

/// Conta toda tentativa de escrita — a prova de que o serviço é só leitura.
class _SpyContractRepository implements ContractRepository {
  _SpyContractRepository(this._inner);

  final ContractRepository _inner;
  var insertCalls = 0;
  var updateCalls = 0;
  var deleteCalls = 0;

  @override
  Future<List<Contract>> listAll() => _inner.listAll();

  @override
  Future<Contract?> findById(String id) => _inner.findById(id);

  @override
  Future<List<Contract>> listByQuoteId(String quoteId) =>
      _inner.listByQuoteId(quoteId);

  @override
  Future<void> insert(Contract contract) async {
    insertCalls++;
    await _inner.insert(contract);
  }

  @override
  Future<void> update(Contract contract) async {
    updateCalls++;
    await _inner.update(contract);
  }

  @override
  Future<void> delete(String id) async {
    deleteCalls++;
    await _inner.delete(id);
  }
}

Contract _contract({
  required String id,
  String number = 'CTR-2026-0001',
  String quoteId = 'q-1',
  ContractStatus status = ContractStatus.draft,
  DateTime? createdAt,
  DateTime? signedAt,
  DateTime? expiresAt,
  String? filePath,
}) {
  final created = createdAt ?? DateTime.utc(2026, 1, 1);
  return Contract(
    id: id,
    quoteId: quoteId,
    contractNumber: number,
    status: status,
    createdAt: created,
    updatedAt: created,
    signedAt: signedAt,
    expiresAt: expiresAt,
    filePath: filePath,
  );
}

void main() {
  group('ContractQueryService — filtros', () {
    late _SpyContractRepository spy;
    late ContractQueryService service;

    setUp(() {
      spy = _SpyContractRepository(
        FakeContractRepository(
          initialContracts: [
            _contract(
              id: 'c-1',
              number: 'CTR-2026-0001',
              quoteId: 'q-1',
              status: ContractStatus.signed,
              createdAt: DateTime.utc(2026, 1, 1),
              signedAt: DateTime.utc(2026, 2, 1),
            ),
            _contract(
              id: 'c-2',
              number: 'CTR-2026-0002',
              quoteId: 'q-2',
              status: ContractStatus.draft,
              createdAt: DateTime.utc(2026, 3, 1),
            ),
            _contract(
              id: 'c-3',
              number: 'CTR-2026-0003',
              quoteId: 'q-1',
              status: ContractStatus.cancelled,
              createdAt: DateTime.utc(2026, 2, 1),
            ),
          ],
        ),
      );
      service = ContractQueryService(spy);
    });

    Future<List<Contract>> run({
      String? id,
      String? number,
      bool numberContains = false,
      Set<ContractStatus>? statuses,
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
      return page.items;
    }

    test('sem filtro devolve tudo, mais recente primeiro', () async {
      final items = await run();
      expect(items.map((c) => c.id), ['c-2', 'c-3', 'c-1']);
    });

    test('number eq casa exatamente, ignorando caixa', () async {
      expect((await run(number: 'ctr-2026-0002')).single.id, 'c-2');
      expect(await run(number: 'CTR-2026-0002-EXTRA'), isEmpty);
    });

    test('number contains encontra fragmento', () async {
      final items = await run(number: '2026', numberContains: true);
      expect(items, hasLength(3));
    });

    test('status eq e in filtram pelo ciclo de vida', () async {
      expect((await run(statuses: {ContractStatus.signed})).single.id, 'c-1');
      expect(
        (await run(
          statuses: {ContractStatus.draft, ContractStatus.cancelled},
        )).map((c) => c.id).toSet(),
        {'c-2', 'c-3'},
      );
    });

    test('quoteId filtra pelos contratos daquele orçamento', () async {
      expect(
        (await run(quoteId: 'q-1')).map((c) => c.id).toSet(),
        {'c-1', 'c-3'},
      );
    });

    test('paginação recorta a página sem perder o total', () async {
      final page = await service.query(offset: 1, limit: 1);
      expect(page.items.single.id, 'c-3');
      expect(page.totalMatched, 3);
      expect(page.scannedCount, 3);
      expect(page.scanCapped, isFalse);
    });

    test('ordenação explícita por número é respeitada', () async {
      final items = await run(sortField: 'number', ascending: true);
      expect(items.map((c) => c.id), ['c-1', 'c-2', 'c-3']);
    });

    test('id ignora a varredura e usa findById', () async {
      expect((await run(id: 'c-3')).single.id, 'c-3');
      expect(await run(id: 'nao-existe'), isEmpty);
    });

    test('id combinado com filtro que não casa devolve vazio', () async {
      expect(await run(id: 'c-1', number: 'CTR-2026-0002'), isEmpty);
    });

    test('varredura é limitada por maxScan', () async {
      final capped = ContractQueryService(spy, maxScan: 2);
      final page = await capped.query(offset: 0, limit: 20);
      expect(page.scannedCount, 2);
      expect(page.scanCapped, isTrue);
    });

    test('listByQuoteId delega ao repositório', () async {
      expect(
        (await service.listByQuoteId('q-1')).map((c) => c.id).toSet(),
        {'c-1', 'c-3'},
      );
    });

    test('CP-4 é somente leitura: nenhuma escrita é tentada', () async {
      await run();
      await run(number: 'CTR-2026-0001');
      await run(statuses: {ContractStatus.signed});
      await run(quoteId: 'q-1');
      await service.findById('c-1');
      await service.listByQuoteId('q-1');

      expect(spy.insertCalls, 0);
      expect(spy.updateCalls, 0);
      expect(spy.deleteCalls, 0);
    });
  });
}
