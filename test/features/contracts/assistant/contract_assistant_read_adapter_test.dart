import 'package:eventpro/features/assistant/models/assistant_module_data_source.dart';
import 'package:eventpro/features/assistant/models/assistant_read_filter.dart';
import 'package:eventpro/features/assistant/models/assistant_read_pagination.dart';
import 'package:eventpro/features/assistant/models/assistant_read_projection.dart';
import 'package:eventpro/features/assistant/models/assistant_read_query.dart';
import 'package:eventpro/features/contracts/assistant/contract_assistant_read_adapter.dart';
import 'package:eventpro/features/contracts/models/contract.dart';
import 'package:eventpro/features/contracts/models/contract_status.dart';
import 'package:eventpro/features/contracts/utils/contract_query_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fakes/fake_contract_repository.dart';

void main() {
  group('ContractAssistantReadAdapter', () {
    late FakeContractRepository repository;
    late ContractAssistantReadAdapter adapter;

    Contract build({
      String id = 'c-1',
      String number = 'CTR-2026-0001',
      String quoteId = 'quote-interno-xyz',
      ContractStatus status = ContractStatus.signed,
      DateTime? signedAt,
    }) {
      return Contract(
        id: id,
        quoteId: quoteId,
        contractNumber: number,
        status: status,
        createdAt: DateTime.utc(2026, 1, 1),
        updatedAt: DateTime.utc(2026, 1, 2),
        signedAt: signedAt ?? DateTime.utc(2026, 2, 1),
        expiresAt: DateTime.utc(2026, 12, 31),
        // Sensível: nunca pode sair no record.
        filePath: '/private/var/contratos/$id.pdf',
        templateId: 'tpl-secreto',
        notes: 'conversa interna',
      );
    }

    setUp(() {
      repository = FakeContractRepository(initialContracts: [build()]);
    });

    AssistantReadQuery query({
      List<AssistantReadFilter> filters = const [],
      AssistantReadProjection projection = const AssistantReadProjection(),
      int limit = 5,
    }) {
      return AssistantReadQuery(
        id: 'rq-1',
        requestId: 'req-1',
        module: AssistantReadModules.contract,
        filters: filters,
        projection: projection,
        pagination: AssistantReadPagination(offset: 0, limit: limit),
      );
    }

    test('declara o módulo contract e só suporta esse módulo', () {
      adapter = ContractAssistantReadAdapter(
        ContractQueryService(repository),
        dataSource: AssistantModuleDataSource.test,
      );

      expect(adapter.module, AssistantReadModules.contract);
      expect(adapter.supports(query()), isTrue);
      expect(
        adapter.supports(
          AssistantReadQuery(
            id: 'x',
            requestId: 'y',
            module: AssistantReadModules.quote,
          ),
        ),
        isFalse,
      );
    });

    test('devolve o contrato com atributos allowlistados', () async {
      adapter = ContractAssistantReadAdapter(
        ContractQueryService(repository),
        dataSource: AssistantModuleDataSource.test,
      );

      final result = await adapter.execute(query());

      expect(result.valid, isTrue);
      expect(result.records, hasLength(1));
      final record = result.records.single;
      expect(record.displayName, 'CTR-2026-0001');
      expect(record.attributes['number'], 'CTR-2026-0001');
      expect(record.attributes['status'], 'signed');
      expect(record.attributes['signedAt'], isNotNull);
      expect(record.attributes['expiresAt'], isNotNull);
      expect(result.metadata.totalMatched, 1);
    });

    test('CP-4 nunca expõe filePath, templateId nem quoteId interno', () async {
      adapter = ContractAssistantReadAdapter(
        ContractQueryService(repository),
        dataSource: AssistantModuleDataSource.test,
      );

      final result = await adapter.execute(query());
      final record = result.records.single;

      expect(record.attributes.containsKey('filePath'), isFalse);
      expect(record.attributes.containsKey('templateId'), isFalse);
      expect(record.attributes.containsKey('quoteId'), isFalse);
      expect(record.attributes.containsKey('notes'), isFalse);

      final blob = '${record.attributes} ${result.toDeterministicMap()}';
      expect(blob.contains('/private/var'), isFalse);
      expect(blob.contains('tpl-secreto'), isFalse);
      expect(blob.contains('conversa interna'), isFalse);
      expect(blob.contains('quote-interno-xyz'), isFalse);
    });

    test('resolve o número público do orçamento de origem', () async {
      adapter = ContractAssistantReadAdapter(
        ContractQueryService(repository),
        dataSource: AssistantModuleDataSource.test,
        quoteNumberResolver: (_) async => 'ORC-2026-0012',
      );

      final result = await adapter.execute(query());

      expect(result.records.single.attributes['quoteNumber'], 'ORC-2026-0012');
    });

    test('sem resolvedor, o atributo simplesmente não existe', () async {
      adapter = ContractAssistantReadAdapter(
        ContractQueryService(repository),
        dataSource: AssistantModuleDataSource.test,
      );

      final result = await adapter.execute(query());

      expect(result.records.single.attributes.containsKey('quoteNumber'), isFalse);
    });

    test('resolvedor que devolve null não inventa atributo', () async {
      adapter = ContractAssistantReadAdapter(
        ContractQueryService(repository),
        dataSource: AssistantModuleDataSource.test,
        quoteNumberResolver: (_) async => null,
      );

      final result = await adapter.execute(query());

      expect(result.records.single.attributes.containsKey('quoteNumber'), isFalse);
    });

    test('filtro de status desconhecido vira warning, não exceção', () async {
      adapter = ContractAssistantReadAdapter(
        ContractQueryService(repository),
        dataSource: AssistantModuleDataSource.test,
      );

      final result = await adapter.execute(
        query(
          filters: const [
            AssistantReadFilter(
              field: 'status',
              operator: 'eq',
              value: 'aprovado',
            ),
          ],
        ),
      );

      expect(result.valid, isTrue);
      expect(result.metadata.warnings, isNotEmpty);
      expect(result.records, hasLength(1));
    });

    test('status in filtra pelo ciclo de vida do contrato', () async {
      repository = FakeContractRepository(
        initialContracts: [
          build(id: 'c-1', status: ContractStatus.signed),
          build(
            id: 'c-2',
            number: 'CTR-2026-0002',
            status: ContractStatus.cancelled,
          ),
        ],
      );
      adapter = ContractAssistantReadAdapter(
        ContractQueryService(repository),
        dataSource: AssistantModuleDataSource.test,
      );

      final result = await adapter.execute(
        query(
          filters: const [
            AssistantReadFilter(
              field: 'status',
              operator: 'in',
              value: 'signed',
            ),
          ],
        ),
      );

      expect(result.records.map((r) => r.id), ['c-1']);
    });

    test('projeção estreita os atributos devolvidos', () async {
      adapter = ContractAssistantReadAdapter(
        ContractQueryService(repository),
        dataSource: AssistantModuleDataSource.test,
      );

      final result = await adapter.execute(
        query(projection: const AssistantReadProjection(fields: ['status'])),
      );

      expect(result.records.single.attributes.keys, ['status']);
    });

    test('varredura limitada é reportada em warnings', () async {
      repository = FakeContractRepository(
        initialContracts: [
          build(id: 'c-1'),
          build(id: 'c-2', number: 'CTR-2026-0002'),
          build(id: 'c-3', number: 'CTR-2026-0003'),
        ],
      );
      adapter = ContractAssistantReadAdapter(
        ContractQueryService(repository, maxScan: 2),
        dataSource: AssistantModuleDataSource.test,
      );

      final result = await adapter.execute(query(limit: 10));

      expect(result.metadata.warnings, isNotEmpty);
      expect(result.metadata.warnings.first, contains('Varredura limitada'));
    });
  });
}
