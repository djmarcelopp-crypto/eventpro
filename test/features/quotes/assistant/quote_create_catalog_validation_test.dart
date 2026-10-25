/// CATALOG VALIDATION — nenhum `catalogItemId` entra no orçamento sem prova.
///
/// A clonagem passou a copiar `catalogItemId` e a composição dos pacotes. Copiar
/// um id, porém, é afirmar que ele existe: o id pode ter sido inventado pelo
/// modelo, pode ter sido removido do catálogo depois que o orçamento nasceu, ou
/// pode vir de uma leitura antiga de outro ambiente. Este arquivo trava o
/// contrato de validação:
///
/// * linha com id inexistente → **bloqueia** (pergunta na preparação, falha na
///   execução, nada gravado);
/// * componente de pacote com id inexistente → mantém a composição, descarta só
///   o vínculo e **avisa** (o componente é snapshot; o dinheiro mora na linha);
/// * o mesmo item do catálogo em duas linhas → **bloqueia** (a tela de orçamento
///   também proíbe, e duas linhas do mesmo item duplicam o item no PDF);
/// * sem catálogo ligado → o fluxo continua, mas nada afirma "verificado";
/// * falha de consulta ao catálogo → bloqueia (dúvida não é aprovação).
///
/// Os valores da proposta são preservados em todos os caminhos aprovados.
library;

import 'package:eventpro/features/catalog/catalog_category.dart';
import 'package:eventpro/features/catalog/catalog_item_type.dart';
import 'package:eventpro/features/catalog/data/repositories/catalog_repository.dart';
import 'package:eventpro/features/catalog/models/catalog_item.dart';
import 'package:eventpro/features/quotes/assistant/quote_create_write_port.dart';
import 'package:eventpro/features/quotes/utils/quote_draft_creation_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../catalog/fakes/fake_catalog_repository.dart';
import '../fakes/fake_quote_repository.dart';
import '../quotes_test_helpers.dart';

/// Catálogo controlável: também permite simular a consulta falhando.
class _Catalog implements CatalogRepository {
  _Catalog({List<CatalogItem>? items})
    : _inner = FakeCatalogRepository(initialItems: items);

  final FakeCatalogRepository _inner;
  var failLookups = false;
  final lookups = <String>[];

  @override
  Future<List<CatalogItem>> listAll() => _inner.listAll();

  @override
  Future<CatalogItem?> findById(String id) async {
    lookups.add(id);
    if (failLookups) throw StateError('catalog unavailable');
    return _inner.findById(id);
  }

  @override
  Future<void> insert(CatalogItem item) => _inner.insert(item);

  @override
  Future<void> update(CatalogItem item) => _inner.update(item);

  @override
  Future<void> delete(String id) => _inner.delete(id);
}

CatalogItem _item(
  String id, {
  String name = 'MOVING HEAD 9R',
  double price = 100,
  CatalogItemType type = CatalogItemType.equipment,
}) {
  return CatalogItem.fromForm(
    type: type,
    name: name,
    category: CatalogCategory.lighting,
    unit: 'Unidade',
    price: price,
    id: id,
    createdAt: DateTime(2026, 1, 1),
  );
}

void main() {
  var now = DateTime(2026, 10, 20, 11, 0);
  DateTime clock() => now;

  late FakeQuoteRepository quotes;
  late _Catalog catalog;
  late QuoteCreateWritePort port;

  QuoteCreateWritePort buildPort({CatalogRepository? catalogRepository}) {
    final service = QuoteDraftCreationService(quotes, clock: clock);
    return QuoteCreateWritePort(
      createDraft: service.createDraft,
      readById: quotes.findById,
      listAll: quotes.listAll,
      findCatalogItem: (id) =>
          (catalogRepository ?? catalog).findById(id),
      clock: clock,
    );
  }

  setUp(() {
    now = DateTime(2026, 10, 20, 11, 0);
    quotes = FakeQuoteRepository();
    catalog = _Catalog(items: [_item('cat-moving'), _item('cat-par', name: 'PAR LED 18X15', price: 50)]);
    port = buildPort();
  });

  Map<String, Object?> proposal({
    List<Map<String, Object?>>? items,
    String client = 'Cliente Teste',
    String? operationId,
  }) => {
    'clientDisplayName': client,
    'operationId': ?operationId,
    'items':
        items ??
        [
          {
            'name': 'MOVING HEAD 9R',
            'unit': 'Unidade',
            'quantity': 2,
            'unitPriceCents': 10000,
            'catalogItemId': 'cat-moving',
          },
        ],
  };

  group('linha com catálogo inválido', () {
    test('id inexistente bloqueia na preparação, nomeando o item', () async {
      final preparation = await port.prepare(
        proposal(
          items: [
            {
              'name': 'MOVING HEAD 9R',
              'unit': 'Unidade',
              'quantity': 1,
              'unitPriceCents': 10000,
              'catalogItemId': 'cat-que-nao-existe',
            },
          ],
        ),
      );

      expect(preparation.canProceed, isFalse);
      expect(preparation.question, contains('Não encontrei no catálogo'));
      expect(preparation.question, contains('MOVING HEAD 9R'));
      expect(preparation.missingSlots, contains('catalogItemId'));
      expect(await quotes.listAll(), isEmpty);
    });

    test('id inexistente falha na execução e não grava nada', () async {
      final outcome = await port.execute(
        proposal(
          items: [
            {
              'name': 'MOVING HEAD 9R',
              'unit': 'Unidade',
              'quantity': 1,
              'unitPriceCents': 10000,
              'catalogItemId': 'cat-que-nao-existe',
            },
          ],
        ),
      );

      expect(outcome.succeeded, isFalse);
      expect(outcome.verified, isFalse);
      expect(outcome.failureReason, contains('catálogo'));
      expect(await quotes.listAll(), isEmpty);
    });

    test('item removido do catálogo depois da leitura também bloqueia',
        () async {
      final removed = _item('cat-removido', name: 'STROOBO 1000w');
      final localCatalog = _Catalog(items: [removed]);
      final localPort = buildPort(catalogRepository: localCatalog);

      // Existe: preparação libera.
      final before = await localPort.prepare(
        proposal(
          items: [
            {
              'name': 'STROOBO 1000w',
              'unit': 'Unidade',
              'quantity': 1,
              'unitPriceCents': 10000,
              'catalogItemId': 'cat-removido',
            },
          ],
        ),
      );
      expect(before.canProceed, isTrue);

      // Removido entre a preparação e a execução: execução recusa.
      await localCatalog.delete('cat-removido');
      final after = await localPort.execute(
        proposal(
          items: [
            {
              'name': 'STROOBO 1000w',
              'unit': 'Unidade',
              'quantity': 1,
              'unitPriceCents': 10000,
              'catalogItemId': 'cat-removido',
            },
          ],
        ),
      );
      expect(after.succeeded, isFalse);
      expect(await quotes.listAll(), isEmpty);
    });

    test('falha ao consultar o catálogo bloqueia (dúvida não é aprovação)',
        () async {
      catalog.failLookups = true;
      final outcome = await port.execute(proposal());
      expect(outcome.succeeded, isFalse);
      expect(await quotes.listAll(), isEmpty);
    });

    test('item sem catalogItemId continua permitido', () async {
      final outcome = await port.execute(
        proposal(
          items: [
            {
              'name': 'Serviço avulso',
              'unit': 'Serviço',
              'quantity': 1,
              'unitPriceCents': 5000,
            },
          ],
        ),
      );
      expect(outcome.succeeded, isTrue);
      expect(outcome.verified, isTrue);
      final created = (await quotes.listAll()).single;
      expect(created.items.single.catalogItemId, isNull);
      expect(created.totalCents, 5000);
    });
  });

  group('componentes de pacote', () {
    Map<String, Object?> packageProposal(String componentId) => proposal(
      items: [
        {
          'name': 'KIT ILUMINAÇÃO CÊNICA',
          'unit': 'Pacote',
          'quantity': 1,
          'unitPriceCents': 100000,
          'catalogItemId': 'cat-moving',
          'packageComponents': [
            {
              'name': 'PAR LED 18X15',
              'unit': 'Unidade',
              'catalogItemId': componentId,
              'typeLabel': 'Equipamento',
              'categoryLabel': 'Iluminação',
              'quantityPerPackage': 20,
            },
          ],
        },
      ],
    );

    test('componente válido é persistido com o vínculo', () async {
      final outcome = await port.execute(packageProposal('cat-par'));
      expect(outcome.succeeded, isTrue);

      final created = (await quotes.listAll()).single;
      final component = created.items.single.packageComponents!.single;
      expect(component.catalogItemId, 'cat-par');
      expect(component.name, 'PAR LED 18X15');
      expect(component.quantityPerPackage, 20);
      expect(outcome.data!['catalogVerified'], isTrue);
      expect(outcome.data!.containsKey('catalogWarning'), isFalse);
      // O dinheiro continua na linha do pacote.
      expect(created.subtotalCents, 100000);
      expect(created.totalCents, 100000);
    });

    test('componente inválido é mantido sem vínculo, com aviso explícito',
        () async {
      final preparation = await port.prepare(packageProposal('cat-fantasma'));
      expect(
        preparation.canProceed,
        isTrue,
        reason: 'componente quebrado não impede a cópia do pacote',
      );
      expect(preparation.summary, contains('sem vínculo de catálogo'));
      expect(preparation.summary, contains('PAR LED 18X15'));
      expect(preparation.summary, contains('Total: R\$ 1000,00'));

      final outcome = await port.execute(packageProposal('cat-fantasma'));
      expect(outcome.succeeded, isTrue);
      expect(outcome.verified, isTrue);
      expect(outcome.data!['catalogWarning'], contains('PAR LED 18X15'));

      final created = (await quotes.listAll()).single;
      final component = created.items.single.packageComponents!.single;
      expect(component.catalogItemId, isNull, reason: 'vínculo quebrado sai');
      expect(component.name, 'PAR LED 18X15', reason: 'a composição fica');
      expect(component.unit, 'Unidade');
      expect(component.typeLabel, 'Equipamento');
      expect(component.categoryLabel, 'Iluminação');
      expect(component.quantityPerPackage, 20);
      expect(created.totalCents, 100000, reason: 'valores intactos');
    });

    test('componente sem vínculo declarado não é consultado nem alterado',
        () async {
      final outcome = await port.execute(packageProposal(''));
      expect(outcome.succeeded, isTrue);
      final component =
          (await quotes.listAll()).single.items.single.packageComponents!.single;
      expect(component.catalogItemId, isNull);
      expect(outcome.data!.containsKey('catalogWarning'), isFalse);
    });
  });

  group('duplicação', () {
    test('mesmo item do catálogo em duas linhas bloqueia', () async {
      final doubled = proposal(
        items: [
          {
            'name': 'MOVING HEAD 9R',
            'unit': 'Unidade',
            'quantity': 1,
            'unitPriceCents': 10000,
            'catalogItemId': 'cat-moving',
          },
          {
            'name': 'MOVING HEAD 9R',
            'unit': 'Unidade',
            'quantity': 1,
            'unitPriceCents': 10000,
            'catalogItemId': 'cat-moving',
          },
        ],
      );

      final preparation = await port.prepare(doubled);
      expect(preparation.canProceed, isFalse);
      expect(preparation.question, contains('mais de uma vez'));
      expect(preparation.missingSlots, contains('uniqueCatalogItemId'));

      final outcome = await port.execute(doubled);
      expect(outcome.succeeded, isFalse);
      expect(await quotes.listAll(), isEmpty);
    });

    test('mesmo id de operação não cria segunda cópia', () async {
      final first = await port.execute(proposal(operationId: 'copy-orc-006'));
      final second = await port.execute(proposal(operationId: 'copy-orc-006'));

      expect(first.succeeded, isTrue);
      expect(second.succeeded, isTrue);
      expect(second.data!['alreadyExisted'], isTrue);
      expect(await quotes.listAll(), hasLength(1));
    });

    test('operações diferentes podem ter o mesmo conteúdo', () async {
      await port.execute(proposal(operationId: 'copy-orc-006-a'));
      await port.execute(proposal(operationId: 'copy-orc-006-b'));
      expect(await quotes.listAll(), hasLength(2));
    });
  });

  group('preservação dos valores', () {
    test('cópia de orçamento real mantém itens, preços, desconto e total',
        () async {
      final source = sampleQuote006(createdAt: DateTime(2026, 8, 1));
      // A origem do teste precisa de ids que existam no catálogo controlado.
      catalog = _Catalog(
        items: [
          for (var index = 0; index < source.items.length; index++)
            _item(
              'cat-item-$index',
              name: source.items[index].name,
              price: source.items[index].unitPriceCents / 100,
            ),
          for (var index = 0; index < source.items.length; index++)
            if (source.items[index].packageComponents != null)
              for (var c = 0;
                  c < source.items[index].packageComponents!.length;
                  c++)
                _item(
                  'cat-comp-$index-$c',
                  name: source.items[index].packageComponents![c].name,
                ),
        ],
      );
      port = buildPort();

      quotes = FakeQuoteRepository(initialQuotes: [source]);
      port = buildPort();

      final items = <Map<String, Object?>>[];
      for (var index = 0; index < source.items.length; index++) {
        final item = source.items[index];
        final components = item.packageComponents;
        items.add({
          'name': item.name,
          'unit': item.unit,
          'quantity': item.quantity,
          'unitPriceCents': item.unitPriceCents,
          'catalogItemId': 'cat-item-$index',
          if (components != null)
            'packageComponents': [
              for (var c = 0; c < components.length; c++)
                {
                  'name': components[c].name,
                  'unit': components[c].unit,
                  'catalogItemId': 'cat-comp-$index-$c',
                  'typeLabel': components[c].typeLabel,
                  'categoryLabel': components[c].categoryLabel,
                  'quantityPerPackage': components[c].quantityPerPackage,
                },
            ],
        });
      }

      final outcome = await port.execute(
        proposal(
          client: 'Cliente Cópia',
          operationId: 'copy-006',
          items: items,
        )..['discountCents'] = source.discountCents,
      );

      expect(outcome.succeeded, isTrue);
      expect(outcome.verified, isTrue);
      expect(outcome.data!['catalogVerified'], isTrue);

      final all = await quotes.listAll();
      expect(all, hasLength(2));
      final clone = all.firstWhere((quote) => quote.id != source.id);

      expect(
        clone.items.map((item) => item.name),
        source.items.map((item) => item.name),
      );
      expect(
        clone.items.map((item) => item.unitPriceCents),
        source.items.map((item) => item.unitPriceCents),
      );
      expect(
        clone.items.map((item) => item.quantity),
        source.items.map((item) => item.quantity),
      );
      expect(clone.subtotalCents, source.subtotalCents);
      expect(clone.discountCents, source.discountCents);
      expect(clone.totalCents, source.totalCents);
      expect(clone.totalCents, 600000);

      // Composição preservada (os vínculos existem neste catálogo).
      for (var index = 0; index < source.items.length; index++) {
        final sourceComponents = source.items[index].packageComponents;
        final cloneComponents = clone.items[index].packageComponents;
        if (sourceComponents == null) {
          expect(cloneComponents, isNull);
          continue;
        }
        expect(
          cloneComponents!.map((component) => component.name),
          sourceComponents.map((component) => component.name),
        );
        expect(
          cloneComponents.map((component) => component.catalogItemId),
          isNotNull,
        );
      }

      // A origem não foi tocada.
      final reread = await quotes.findById(source.id);
      expect(reread!.totalCents, 600000);
      expect(reread.items, hasLength(8));
    });
  });

  group('sem catálogo ligado', () {
    test('o fluxo continua e nada afirma verificação', () async {
      final service = QuoteDraftCreationService(quotes, clock: clock);
      final withoutCatalog = QuoteCreateWritePort(
        createDraft: service.createDraft,
        readById: quotes.findById,
        listAll: quotes.listAll,
        clock: clock,
      );

      final outcome = await withoutCatalog.execute(proposal());
      expect(outcome.succeeded, isTrue);
      expect(outcome.data!['catalogVerified'], isFalse);
    });
  });
}
