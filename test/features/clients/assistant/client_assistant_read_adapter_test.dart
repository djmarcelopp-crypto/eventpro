import 'package:eventpro/features/assistant/models/assistant_module_data_source.dart';
import 'package:eventpro/features/assistant/models/assistant_read_filter.dart';
import 'package:eventpro/features/assistant/models/assistant_read_pagination.dart';
import 'package:eventpro/features/assistant/models/assistant_read_query.dart';
import 'package:eventpro/features/assistant/models/assistant_read_sort.dart';
import 'package:eventpro/features/clients/assistant/client_assistant_read_adapter.dart';
import 'package:eventpro/features/clients/client_type.dart';
import 'package:eventpro/features/clients/models/client.dart';
import 'package:eventpro/features/clients/utils/client_query_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fakes/fake_client_repository.dart';

Client client({
  required String id,
  required String name,
  ClientType type = ClientType.individual,
  String? email,
  String? tradeName,
  String? internalNotes,
}) {
  return Client.fromForm(
    id: id,
    type: type,
    name: name,
    email: email,
    tradeName: tradeName,
    internalNotes: internalNotes,
    createdAt: DateTime(2026, 5, 1),
  );
}

void main() {
  group('AI-008 CP-C ClientAssistantReadAdapter', () {
    final now = DateTime.utc(2026, 7, 19, 15);
    late FakeClientRepository repository;
    late ClientAssistantReadAdapter adapter;

    setUp(() {
      repository = FakeClientRepository(
        initialClients: [
          client(id: 'c-ana', name: 'Ana Souza', email: 'ana@example.com'),
          client(
            id: 'c-acme',
            name: 'Acme Eventos',
            type: ClientType.company,
            tradeName: 'Acme LTDA',
            internalNotes: 'NOTA INTERNA SECRETA',
          ),
        ],
      );
      adapter = ClientAssistantReadAdapter(
        ClientQueryService(repository),
        clock: () => now,
        dataSource: AssistantModuleDataSource.test,
      );
    });

    AssistantReadQuery query({
      List<AssistantReadFilter> filters = const [],
      int limit = 10,
      int offset = 0,
      String sortField = 'createdAt',
      bool ascending = false,
    }) {
      return AssistantReadQuery(
        id: 'rq-cli-1',
        requestId: 'req-cli-1',
        module: AssistantReadModules.client,
        filters: filters,
        sorting: [AssistantReadSort(field: sortField, ascending: ascending)],
        pagination: AssistantReadPagination(offset: offset, limit: limit),
      );
    }

    test('por id', () async {
      final result = await adapter.execute(
        query(
          filters: const [
            AssistantReadFilter(field: 'id', operator: 'eq', value: 'c-acme'),
          ],
        ),
      );
      expect(result.isSingle, isTrue);
      expect(result.records.single.displayName, 'Acme Eventos');
      expect(result.metadata.source, AssistantModuleDataSource.test);
    });

    test('por nome contido', () async {
      final result = await adapter.execute(
        query(
          filters: const [
            AssistantReadFilter(
              field: 'name',
              operator: 'contains',
              value: 'ana',
            ),
          ],
        ),
      );
      expect(result.records, hasLength(1));
      expect(result.records.single.id, 'c-ana');
    });

    test(
      'exposição allowlist: nunca expõe internalNotes nem id no attributes',
      () async {
        final result = await adapter.execute(
          query(
            filters: const [
              AssistantReadFilter(field: 'id', operator: 'eq', value: 'c-acme'),
            ],
          ),
        );
        final attrs = result.records.single.attributes;
        expect(attrs['name'], 'Acme Eventos');
        expect(attrs['tradeName'], 'Acme LTDA');
        expect(attrs['type'], 'company');
        expect(attrs.containsKey('internalNotes'), isFalse);
        expect(attrs.containsKey('id'), isFalse);
        expect(result.records.single.id, 'c-acme');
      },
    );

    test('janela de datas é ignorada para clientes com warning', () async {
      final result = await adapter.execute(
        query(
          filters: const [
            AssistantReadFilter(
              field: 'from',
              operator: 'gte',
              value: '2026-07-01',
            ),
            AssistantReadFilter(
              field: 'to',
              operator: 'lte',
              value: '2026-07-31',
            ),
          ],
        ),
      );
      expect(result.valid, isTrue);
      expect(
        result.metadata.warnings.any((w) => w.contains('Janela de datas')),
        isTrue,
      );
    });

    test('sem matches retorna vazio', () async {
      final result = await adapter.execute(
        query(
          filters: const [
            AssistantReadFilter(
              field: 'name',
              operator: 'contains',
              value: 'zzz',
            ),
          ],
        ),
      );
      expect(result.isEmpty, isTrue);
    });
  });
}
