import 'package:eventpro/features/assistant/domain/agent_core/agent_core.dart';
import 'package:eventpro/features/assistant/domain/play_module_query/play_module_query.dart';
import 'package:eventpro/features/assistant/models/assistant_module_data_source.dart';
import 'package:eventpro/features/assistant/models/assistant_read_filter.dart';
import 'package:eventpro/features/assistant/models/assistant_read_pagination.dart';
import 'package:eventpro/features/assistant/models/assistant_read_query.dart';
import 'package:eventpro/features/assistant/services/agent_core/module_read_agent_tool.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:eventpro/features/catalog/assistant/catalog_assistant_read_adapter.dart';
import 'package:eventpro/features/catalog/catalog_category.dart';
import 'package:eventpro/features/catalog/catalog_item_type.dart';
import 'package:eventpro/features/catalog/data/repositories/catalog_repository.dart';
import 'package:eventpro/features/catalog/models/catalog_item.dart';
import 'package:flutter_test/flutter_test.dart';

/// OMO-1 — catálogo legível pelo DJ PRO AI, com preço unitário real.
void main() {
  late _InMemoryCatalogRepository repository;
  late CatalogAssistantReadAdapter adapter;

  setUp(() {
    repository = _InMemoryCatalogRepository([
      _item(
        id: 'cat-1',
        name: 'MOVING HEAD 9R',
        type: CatalogItemType.equipment,
        category: CatalogCategory.lighting,
        unit: 'Unidade',
        priceCents: 10000,
      ),
      _item(
        id: 'cat-2',
        name: 'DJ',
        type: CatalogItemType.service,
        category: CatalogCategory.dj,
        unit: 'Diária',
        priceCents: 40000,
      ),
      _item(
        id: 'cat-3',
        name: 'KIT ILUMINAÇÃO CÊNICA',
        type: CatalogItemType.equipment,
        category: CatalogCategory.lighting,
        unit: 'Kit',
        priceCents: 100000,
      ),
      _item(
        id: 'cat-4',
        name: 'BOX TRUSS - PISTA DE DANÇA 5X6',
        type: CatalogItemType.package,
        category: CatalogCategory.structure,
        unit: 'Diária',
        priceCents: 500000,
      ),
      // Item cadastrado SEM preço comercial: price_cents = 0 no banco.
      _item(
        id: 'cat-5',
        name: 'STROOBO 1000w',
        type: CatalogItemType.equipment,
        category: CatalogCategory.lighting,
        unit: 'Unidade',
        priceCents: 0,
      ),
      _item(
        id: 'cat-6',
        name: 'CAIXA SOUNDKING ARTOS 1200',
        type: CatalogItemType.equipment,
        category: CatalogCategory.sound,
        unit: 'Unidade',
        priceCents: 40000,
        active: false,
      ),
    ]);
    adapter = CatalogAssistantReadAdapter(
      repository,
      dataSource: AssistantModuleDataSource.test,
    );
  });

  AssistantReadQuery query({
    List<AssistantReadFilter> filters = const [],
    int limit = 50,
  }) => AssistantReadQuery(
    id: 'q-catalog',
    requestId: 'r-catalog',
    module: AssistantReadModules.catalog,
    filters: filters,
    pagination: AssistantReadPagination(limit: limit),
  );

  group('CatalogAssistantReadAdapter', () {
    test('declara o módulo catalog e só aceita ele', () {
      expect(adapter.module, AssistantReadModules.catalog);
      expect(adapter.supports(query()), isTrue);
      expect(
        adapter.supports(
          const AssistantReadQuery(
            id: 'q',
            requestId: 'r',
            module: AssistantReadModules.equipment,
          ),
        ),
        isFalse,
      );
    });

    test('expõe o preço unitário cadastrado de cada item', () async {
      final result = await adapter.execute(query());

      expect(result.records, hasLength(6));
      final byName = {
        for (final record in result.records) record.displayName: record,
      };

      final movingHead = byName['MOVING HEAD 9R']!;
      expect(movingHead.attributes['priceCents'], '10000');
      expect(movingHead.attributes['priceStatus'], 'registered');
      expect(movingHead.attributes['unit'], 'Unidade');
      expect(movingHead.attributes['type'], 'equipment');
      expect(movingHead.attributes['category'], 'lighting');
      expect(movingHead.attributes['isActive'], 'true');

      expect(byName['DJ']!.attributes['priceCents'], '40000');
      expect(byName['KIT ILUMINAÇÃO CÊNICA']!.attributes['priceCents'], '100000');
      expect(
        byName['BOX TRUSS - PISTA DE DANÇA 5X6']!.attributes['priceCents'],
        '500000',
      );
      expect(byName['BOX TRUSS - PISTA DE DANÇA 5X6']!.attributes['isPackage'],
          'true');
      expect(
        byName['BOX TRUSS - PISTA DE DANÇA 5X6']!.attributes['componentsCount'],
        '0',
      );
    });

    test('item sem preço é marcado como missing, nunca como R\$ 0,00', () async {
      final result = await adapter.execute(
        query(
          filters: const [
            AssistantReadFilter(
              field: 'name',
              operator: 'contains',
              value: 'STROOBO',
            ),
          ],
        ),
      );

      final record = result.records.single;
      expect(record.attributes['priceCents'], '0');
      expect(record.attributes['priceStatus'], 'missing');
    });

    test('busca por nome ignora acento e caixa', () async {      final result = await adapter.execute(
        query(
          filters: const [
            AssistantReadFilter(
              field: 'name',
              operator: 'contains',
              value: 'iluminacao cênica',
            ),
          ],
        ),
      );
      expect(result.records.single.displayName, 'KIT ILUMINAÇÃO CÊNICA');
    });

    test('filtra por tipo e por ativo', () async {
      final services = await adapter.execute(
        query(
          filters: const [
            AssistantReadFilter(field: 'type', operator: 'eq', value: 'service'),
          ],
        ),
      );
      expect(services.records.map((r) => r.displayName), ['DJ']);

      final active = await adapter.execute(
        query(
          filters: const [
            AssistantReadFilter(field: 'active', operator: 'eq', value: 'true'),
          ],
        ),
      );
      expect(
        active.records.map((r) => r.displayName),
        isNot(contains('CAIXA SOUNDKING ARTOS 1200')),
      );

      final combined = await adapter.execute(
        query(
          filters: const [
            AssistantReadFilter(field: 'type', operator: 'in', value: 'equipment'),
            AssistantReadFilter(field: 'active', operator: 'eq', value: 'true'),
          ],
        ),
      );
      expect(
        combined.records.map((r) => r.displayName),
        [
          'KIT ILUMINAÇÃO CÊNICA',
          'MOVING HEAD 9R',
          'STROOBO 1000w',
        ],
      );
    });

    test('não expõe id interno, imagem nem timestamps', () async {
      final result = await adapter.execute(query());
      for (final record in result.records) {
        final keys = record.attributes.keys.toSet();
        expect(keys, isNot(contains('id')));
        expect(keys, isNot(contains('imageReference')));
        expect(keys, isNot(contains('createdAt')));
      }
    });

    test('paginação preserva o total de itens encontrados', () async {
      final result = await adapter.execute(query(limit: 2));
      expect(result.records, hasLength(2));
      expect(result.metadata.totalMatched, 6);
    });

    test('match no nome vem antes de match na descrição', () async {
      // Item cuja DESCRIÇÃO cita "moving head" mas cujo nome é outro.
      repository.insert(
        _item(
          id: 'cat-7',
          name: 'BOX TRUSS - PISTA DE DANÇA 5X6',
          type: CatalogItemType.package,
          category: CatalogCategory.structure,
          unit: 'Diária',
          priceCents: 500000,
          description: 'Inclui suporte para moving head e cabo XLR',
        ),
      );

      final result = await adapter.execute(
        query(
          filters: const [
            AssistantReadFilter(
              field: 'name',
              operator: 'contains',
              value: 'moving head',
            ),
          ],
          limit: 1,
        ),
      );

      // `limit: 1` devolve o item que se CHAMA moving head, não o que só a cita.
      expect(result.records.single.displayName, 'MOVING HEAD 9R');
      expect(result.metadata.totalMatched, 2);
    });
  });

  group('search_catalog como ferramenta do Agent Core', () {
    test('o handler devolve os preços que o modelo precisa', () async {
      final tool = ModuleReadAgentTool(
        name: 'search_catalog',
        module: PlayModule.catalog,
        port: _FakePort(adapter),
        nameFilterField: 'name',
      );

      final result = await tool.handle(
        AgentToolCall(
          id: 'call-1',
          name: 'search_catalog',
          arguments: const {'nameContains': 'MOVING HEAD'},
        ),
        AgentToolContext(
          session: AgentSession(id: 's'),
          userText: 'quanto custa o moving head?',
          capabilities: AssistantCapabilities.localStructuredCatalogRead(),
        ),
      );

      expect(result.ok, isTrue);
      final data = result.data! as Map<String, Object?>;
      expect(data['module'], 'catalog');
      final records = (data['records']! as List).cast<Map<String, Object?>>();
      expect(records, hasLength(1));
      final attributes =
          (records.single['attributes']! as Map).cast<String, Object?>();
      expect(attributes['priceCents'], '10000');
      expect(attributes['priceStatus'], 'registered');
    });

    test('capability desligada é falha explícita, nunca sucesso vazio',
        () async {
      final tool = ModuleReadAgentTool(
        name: 'search_catalog',
        module: PlayModule.catalog,
        port: _FakePort(adapter),
        nameFilterField: 'name',
      );

      final result = await tool.handle(
        AgentToolCall(
          id: 'call-2',
          name: 'search_catalog',
          arguments: const {},
        ),
        AgentToolContext(
          session: AgentSession(id: 's'),
          userText: 'catálogo',
          capabilities: const AssistantCapabilities(),
        ),
      );

      expect(result.ok, isFalse);
      expect(
        (result.data! as Map<String, Object?>)['kind'],
        'capabilityDisabled',
      );
    });
  });
}

CatalogItem _item({
  required String id,
  required String name,
  required CatalogItemType type,
  required CatalogCategory category,
  required String unit,
  required int priceCents,
  bool active = true,
  String? description,
}) => CatalogItem(
  id: id,
  createdAt: DateTime.utc(2026, 1, 1),
  type: type,
  name: name,
  category: category,
  unit: unit,
  price: priceCents / 100,
  active: active,
  description: description,
);

class _InMemoryCatalogRepository implements CatalogRepository {
  _InMemoryCatalogRepository(this._items);

  final List<CatalogItem> _items;

  @override
  Future<List<CatalogItem>> listAll() async => List.of(_items);

  @override
  Future<CatalogItem?> findById(String id) async {
    for (final item in _items) {
      if (item.id == id) return item;
    }
    return null;
  }

  @override
  Future<void> insert(CatalogItem item) async => _items.add(item);

  @override
  Future<void> update(CatalogItem item) async {
    final index = _items.indexWhere((existing) => existing.id == item.id);
    if (index >= 0) _items[index] = item;
  }

  @override
  Future<void> delete(String id) async =>
      _items.removeWhere((item) => item.id == id);
}

/// Port mínimo: exercita o adapter real e a mesma checagem de capability do
/// app, sem reimplementar a leitura.
class _FakePort implements PlayModuleQueryPort {
  _FakePort(this._adapter);

  final CatalogAssistantReadAdapter _adapter;

  @override
  Future<PlayModuleQueryResult> query({
    required PlayModuleQueryRequest request,
    required AssistantCapabilities capabilities,
  }) async {
    if (!capabilities.canExecuteStructuredCatalogRead) {
      return const PlayModuleQueryResult(
        module: PlayModule.catalog,
        kind: PlayModuleQueryResultKind.capabilityDisabled,
      );
    }
    final result = await _adapter.execute(
      AssistantReadQuery(
        id: 'port-query',
        requestId: 'port-query',
        module: AssistantReadModules.catalog,
        filters: request.filters,
        pagination: request.pagination,
      ),
    );
    return PlayModuleQueryResult(
      module: PlayModule.catalog,
      kind: PlayModuleQueryResultKind.found,
      records: [
        for (final record in result.records)
          PlayModuleQueryRecord(
            displayName: record.displayName,
            attributes: record.attributes,
          ),
      ],
      totalMatched: result.metadata.totalMatched,
    );
  }
}
