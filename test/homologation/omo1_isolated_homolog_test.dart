/// HOMOLOGAÇÃO OMO-1 — ambiente isolado (`com.example.eventpro.omo1`).
///
/// Roda contra o banco do **container isolado** da build 0.3.8+110, sempre sobre
/// uma cópia descartável em diretório temporário. O banco de origem nunca é
/// aberto para escrita.
///
/// Cobre, com as ferramentas REAIS do Agent Core e a persistência REAL
/// (Drift/SQLite):
///
/// A. Ler o `ORC-2026-0006` e conferir os 8 itens, R$ 8.800,00 de subtotal,
///    R$ 2.800,00 de desconto e R$ 6.000,00 de total.
/// B. Recriar o orçamento preservando preços, quantidades e desconto.
/// C. Item sem preço: o agente pergunta e **não** grava.
/// D. Catálogo: sonda a capacidade real (não simula).
///
/// Rodar:
///   flutter test test/homologation/omo1_isolated_homolog_test.dart -r expanded
library;

import 'dart:convert';
import 'dart:io';

import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/features/assistant/domain/agent_core/agent_core.dart';
import 'package:eventpro/features/assistant/domain/play_module_query/play_module_query.dart';
import 'package:eventpro/features/assistant/models/assistant_module_data_source.dart';
import 'package:eventpro/features/assistant/models/assistant_read_filter.dart';
import 'package:eventpro/features/assistant/models/assistant_read_query.dart';
import 'package:eventpro/features/assistant/services/agent_core/erp_module_agent_tools.dart';
import 'package:eventpro/features/assistant/services/agent_core/module_read_agent_tool.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:eventpro/features/assistant/services/local_assistant_read_gateway.dart';
import 'package:eventpro/features/assistant/services/local_play_module_query_service.dart';
import 'package:eventpro/features/catalog/assistant/catalog_assistant_read_adapter.dart';
import 'package:eventpro/features/catalog/data/repositories/drift_catalog_repository.dart';
import 'package:eventpro/features/equipment/data/repositories/drift_equipment_repository.dart';
import 'package:eventpro/features/equipment/data/repositories/drift_quote_equipment_repository.dart';
import 'package:eventpro/features/quotes/assistant/quote_assistant_read_adapter.dart';
import 'package:eventpro/features/quotes/assistant/quote_create_write_port.dart';
import 'package:eventpro/features/quotes/data/repositories/drift_quote_repository.dart';
import 'package:eventpro/features/quotes/utils/quote_draft_creation_service.dart';
import 'package:eventpro/features/quotes/utils/quote_query_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// Banco do container ISOLADO da build de homologação.
const String _isolatedDbPath = String.fromEnvironment(
  'HOMOLOG_DB',
  defaultValue:
      '/Users/marcelodj/Library/Containers/com.example.eventpro.omo1/'
      'Data/Library/Application Support/com.example.eventpro.omo1/'
      'eventpro/db/eventpro.sqlite',
);

const String _sourceNumber = 'ORC-2026-0006';

/// Os oito itens reais do orçamento-fonte: (nome, qtd, unitário, linha).
const List<(String, num, int, int)> _expectedItems = [
  ('DJ', 1, 40000, 40000),
  ('KIT ILUMINAÇÃO CÊNICA', 1, 100000, 100000),
  ('KIT PAINEL DE LED P3.9 2X3', 1, 190000, 190000),
  ('PRATICÁVEL', 4, 20000, 80000),
  ('PAR LED 18X15', 10, 5000, 50000),
  ('RIDER BANDA SIMPLIFICADO', 1, 300000, 300000),
  ('STROOBO 1000w', 6, 10000, 60000),
  ('MOVING HEAD 9R', 6, 10000, 60000),
];

void main() {
  final source = File(_isolatedDbPath);
  final skip = !source.existsSync()
      ? 'banco isolado não encontrado em $_isolatedDbPath'
      : null;

  /// Evidência acumulada, impressa no fim para o relatório de homologação.
  final evidence = <String>[];

  late Directory tempDir;
  late File workFile;
  late AppDatabase database;
  late DriftQuoteRepository repository;
  late ListQuoteEquipmentAgentTool listItemsTool;
  late QuoteAssistantReadAdapter readAdapter;
  late QuoteCreateWritePort writePort;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('omo1_homolog_');
    workFile = File('${tempDir.path}/eventpro.sqlite');
    await source.copy(workFile.path);

    database = AppDatabase.forTesting(workFile);
    repository = DriftQuoteRepository(database);
    listItemsTool = ListQuoteEquipmentAgentTool(
      repository,
      DriftQuoteEquipmentRepository(database),
      DriftEquipmentRepository(database),
    );
    readAdapter = QuoteAssistantReadAdapter(
      QuoteQueryService(repository),
      dataSource: AssistantModuleDataSource.test,
    );
    writePort = QuoteCreateWritePort(
      createDraft: QuoteDraftCreationService(repository).createDraft,
      readById: repository.findById,
      listAll: repository.listAll,
      clock: () => DateTime(2026, 10, 16, 22, 0),
    );
  });

  tearDown(() async {
    await database.close();
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  AgentToolContext ctx() => AgentToolContext(
    session: AgentSession(id: 'homolog-omo1'),
    userText: 'reproduza o orçamento 006',
  );

  group('HOMOLOG OMO-1 — ambiente isolado', () {
    test('PRÉ-VOO: o banco isolado existe e é o esperado', () {
      expect(source.existsSync(), isTrue);
      evidence.add('banco isolado: ${source.path}');
      evidence.add('cópia de trabalho: ${workFile.path}');
      expect(database.schemaVersion, 38);
    });

    test('A — leitura do ORC-2026-0006 traz os 8 itens e os valores', () async {
      final read = await listItemsTool.handle(
        AgentToolCall(
          id: 'a1',
          name: 'list_quote_equipment',
          arguments: const {'quoteNumber': _sourceNumber},
        ),
        ctx(),
      );
      expect(read.ok, isTrue);
      final data = read.data! as Map<String, Object?>;

      expect(data['totalItems'], 8);
      expect(data['source'], 'quote_graph');
      final items = (data['items']! as List).cast<Map<String, Object?>>();
      expect(items, hasLength(8));

      for (var i = 0; i < items.length; i++) {
        final (name, qty, unit, line) = _expectedItems[i];
        expect(items[i]['name'], name);
        expect(items[i]['quantity'], qty);
        expect(items[i]['unitPriceCents'], unit);
        expect(items[i]['lineTotalCents'], line);
      }

      expect(data['subtotalCents'], 880000);
      expect(data['discountCents'], 280000);
      expect(data['freightCents'], 0);
      expect(data['totalCents'], 600000);

      evidence.add(
        'A) list_quote_equipment: ${items.length} itens; subtotal=880000; '
        'desconto=280000; total=600000',
      );
      stdout.writeln(
        'PARTE A — payload:\n${const JsonEncoder.withIndent('  ').convert(data)}',
      );
    });

    test('A2 — get_quote devolve o detalhamento monetário do mesmo orçamento',
        () async {
      final result = await readAdapter.execute(
        AssistantReadQuery(
          id: 'homolog-a2',
          requestId: 'req-a2',
          module: AssistantReadModules.quote,
          filters: const [
            AssistantReadFilter(
              field: 'number',
              operator: 'eq',
              value: _sourceNumber,
            ),
          ],
        ),
      );
      final attrs = result.records.single.attributes;

      expect(attrs['totalCents'], '600000');
      expect(attrs['subtotalCents'], '880000');
      expect(attrs['discountCents'], '280000');
      expect(attrs['freightCents'], '0');
      expect(attrs['itemsCount'], '8');

      final items = (jsonDecode(attrs['itemsSummary']!) as List)
          .cast<Map<String, Object?>>();
      expect(items, hasLength(8));
      expect(items[0]['unitPriceCents'], 40000);
      expect(items[5]['unitPriceCents'], 300000);

      evidence.add('A2) get_quote: itemsSummary com 8 itens e preços unitários');
    });

    test('B — recriar preserva preços, quantidades e desconto', () async {
      final read = await listItemsTool.handle(
        AgentToolCall(
          id: 'b1',
          name: 'list_quote_equipment',
          arguments: const {'quoteNumber': _sourceNumber},
        ),
        ctx(),
      );
      final data = read.data! as Map<String, Object?>;
      final items = (data['items']! as List).cast<Map<String, Object?>>();

      final payload = <String, Object?>{
        'clientDisplayName': 'Cliente Homologação OMO1',
        'clientType': 'individual',
        'items': [
          for (final item in items)
            {
              'name': item['name'],
              'unit': item['unit'],
              'quantity': item['quantity'],
              'unitPriceCents': item['unitPriceCents'],
            },
        ],
        'discountCents': data['discountCents'],
        'freightCents': data['freightCents'],
      };

      final prep = await writePort.prepare(payload);
      expect(prep.canProceed, isTrue);
      stdout.writeln('PARTE B — confirmação: ${prep.summary}');

      final outcome = await writePort.execute(payload);
      expect(outcome.succeeded, isTrue);
      expect(outcome.verified, isTrue);

      // Leitura de volta do SQLite.
      final created = await repository.findById(outcome.recordId!);
      expect(created, isNotNull);
      expect(created!.items, hasLength(8));
      for (var i = 0; i < created.items.length; i++) {
        final (name, qty, unit, line) = _expectedItems[i];
        expect(created.items[i].name, name);
        expect(created.items[i].quantity, qty);
        expect(created.items[i].unitPriceCents, unit);
        expect(created.items[i].lineTotalCents, line);
      }
      expect(created.subtotalCents, 880000);
      expect(created.discountCents, 280000);
      expect(created.freightCents, 0);
      expect(created.totalCents, 600000);
      expect(created.status.name, 'draft');

      evidence.add(
        'B) create_quote → ${created.number}: 8 itens, subtotal=880000, '
        'desconto=280000, total=600000, status=draft',
      );
      stdout.writeln('PARTE B — criado: ${created.number}');
    });

    test('B2 — o orçamento de origem continua intacto na cópia', () async {
      final before = (await repository.listAll())
          .firstWhere((q) => q.number == _sourceNumber);

      await listItemsTool.handle(
        AgentToolCall(
          id: 'b2',
          name: 'list_quote_equipment',
          arguments: const {'quoteNumber': _sourceNumber},
        ),
        ctx(),
      );

      final after = (await repository.listAll())
          .firstWhere((q) => q.number == _sourceNumber);
      expect(after.items.length, before.items.length);
      expect(after.subtotalCents, 880000);
      expect(after.discountCents, 280000);
      expect(after.totalCents, 600000);
    });

    test('C — item sem preço: pergunta e NÃO grava', () async {
      final before = (await repository.listAll()).length;

      final payload = <String, Object?>{
        'clientDisplayName': 'Cliente Homologação OMO1',
        'items': [
          {'name': 'DJ', 'unit': 'Unidade', 'quantity': 1},
          {'name': 'PRATICÁVEL', 'unit': 'Unidade', 'quantity': 4},
        ],
      };

      final prep = await writePort.prepare(payload);
      expect(prep.canProceed, isFalse);
      expect(prep.question, isNotNull);
      expect(prep.question, contains('preço'));
      expect(prep.missingSlots, contains('unitPriceCents'));

      final outcome = await writePort.execute(payload);
      expect(outcome.succeeded, isFalse);

      final after = (await repository.listAll()).length;
      expect(after, before, reason: 'nada pode ser gravado');

      evidence.add('C) item sem preço → bloqueado: "${prep.question}"');
      stdout.writeln('PARTE C — pergunta: ${prep.question}');
    });

    test('C2 — distingue ausente de zero explícito', () async {
      // Ausente: bloqueia.
      final missing = await writePort.prepare({
        'clientDisplayName': 'Cliente X',
        'items': [
          {'name': 'DJ', 'quantity': 1},
        ],
      });
      expect(missing.canProceed, isFalse);

      // Zero explícito: cortesia, prossegue.
      final zero = await writePort.prepare({
        'clientDisplayName': 'Cliente X',
        'items': [
          {'name': 'Cortesia DJ', 'quantity': 1, 'unitPriceCents': 0},
        ],
      });
      expect(zero.canProceed, isTrue);

      // Item inexistente/ambíguo na criação não é resolvido por adivinhação:
      // o port não inventa preço a partir do nome.
      final unknown = await writePort.prepare({
        'clientDisplayName': 'Cliente X',
        'items': [
          {'name': 'MOVING HEAD 9R', 'quantity': 1},
        ],
      });
      expect(unknown.canProceed, isFalse);

      evidence.add(
        'C2) ausente=bloqueado; zero explícito=permitido; '
        'nome conhecido sem preço=não adivinhado',
      );
    });

    test('D — catálogo: o agente lê preços reais do banco isolado', () async {
      final enabled = const AgentToolRegistry()
          .enabled(capabilities: AssistantCapabilities.localPlayUi())
          .map((tool) => tool.name)
          .toList()
        ..sort();

      stdout.writeln('PARTE D — ferramentas habilitadas: $enabled');
      expect(enabled, contains('search_catalog'));

      // Leitura real: adapter do catálogo sobre o banco isolado.
      final catalogTool = ModuleReadAgentTool(
        name: 'search_catalog',
        module: PlayModule.catalog,
        port: LocalPlayModuleQueryService(
          gateway: LocalAssistantReadGateway(
            quoteAdapter: QuoteAssistantReadAdapter(
              QuoteQueryService(repository),
            ),
            additionalAdapters: {
              AssistantReadModules.catalog: CatalogAssistantReadAdapter(
                DriftCatalogRepository(database),
              ),
            },
          ),
        ),
        nameFilterField: 'name',
      );

      final listing = await catalogTool.handle(
        AgentToolCall(
          id: 'd1',
          name: 'search_catalog',
          arguments: const {'limit': 5},
        ),
        AgentToolContext(
          session: AgentSession(id: 'homolog-omo1'),
          userText: 'quais itens e preços tem no catálogo',
          capabilities: AssistantCapabilities.localStructuredCatalogRead(),
        ),
      );
      expect(listing.ok, isTrue);
      final records = ((listing.data! as Map<String, Object?>)['records']! as List)
          .cast<Map<String, Object?>>();
      expect(records, isNotEmpty);
      for (final record in records) {
        final attrs = (record['attributes']! as Map).cast<String, Object?>();
        expect(attrs['priceCents'], isNotNull);
        expect(int.parse(attrs['priceCents']! as String), greaterThan(0));
      }
      final first = records.first['displayName'] as String;
      final firstPrice = ((records.first['attributes']! as Map)['priceCents']);

      // Busca por nome, como o agente faria ao montar um orçamento.
      final search = await catalogTool.handle(
        AgentToolCall(
          id: 'd2',
          name: 'search_catalog',
          arguments: const {'nameContains': 'BOX TRUSS', 'limit': 5},
        ),
        AgentToolContext(
          session: AgentSession(id: 'homolog-omo1'),
          userText: 'quanto custa o box truss',
          capabilities: AssistantCapabilities.localStructuredCatalogRead(),
        ),
      );
      expect(search.ok, isTrue);
      final found = ((search.data! as Map<String, Object?>)['records']! as List)
          .cast<Map<String, Object?>>();
      expect(found, isNotEmpty);
      final attrs = (found.first['attributes']! as Map).cast<String, Object?>();
      expect(attrs['priceCents'], '500000');
      expect(attrs['priceStatus'], 'registered');

      evidence.add(
        'D) search_catalog: ${records.length} itens lidos; '
        'exemplo "$first" = ${firstPrice}c; '
        'BOX TRUSS = 500000c (priceStatus=registered)',
      );
      stdout.writeln(
        'PARTE D — $first = $firstPrice centavos; '
        'BOX TRUSS = ${attrs['priceCents']} centavos',
      );
    });

    test('D2 — preço do catálogo vira orçamento gravado e relido', () async {
      final catalogTool = ModuleReadAgentTool(
        name: 'search_catalog',
        module: PlayModule.catalog,
        port: LocalPlayModuleQueryService(
          gateway: LocalAssistantReadGateway(
            quoteAdapter: QuoteAssistantReadAdapter(
              QuoteQueryService(repository),
            ),
            additionalAdapters: {
              AssistantReadModules.catalog: CatalogAssistantReadAdapter(
                DriftCatalogRepository(database),
              ),
            },
          ),
        ),
        nameFilterField: 'name',
      );

      Future<Map<String, Object?>> lookup(String name) async {
        final result = await catalogTool.handle(
          AgentToolCall(
            id: 'lookup-$name',
            name: 'search_catalog',
            arguments: {'nameContains': name, 'limit': 1},
          ),
          AgentToolContext(
            session: AgentSession(id: 'homolog-omo1'),
            userText: 'preço do $name',
            capabilities: AssistantCapabilities.localStructuredCatalogRead(),
          ),
        );
        final found =
            ((result.data! as Map<String, Object?>)['records']! as List)
                .cast<Map<String, Object?>>();
        expect(found, hasLength(1), reason: 'item "$name" não encontrado');
        return (found.single['attributes']! as Map).cast<String, Object?>();
      }

      final dj = await lookup('DJ');
      final mov = await lookup('MOVING HEAD');
      final led = await lookup('PAINEL DE LED');

      // Nenhum preço inventado: tudo veio do catálogo.
      final payload = <String, Object?>{
        'clientDisplayName': 'Cliente Catálogo OMO1',
        'items': [
          {
            'name': dj['name'],
            'unit': dj['unit'],
            'quantity': 1,
            'unitPriceCents': int.parse(dj['priceCents']! as String),
          },
          {
            'name': mov['name'],
            'unit': mov['unit'],
            'quantity': 4,
            'unitPriceCents': int.parse(mov['priceCents']! as String),
          },
          {
            'name': led['name'],
            'unit': led['unit'],
            'quantity': 1,
            'unitPriceCents': int.parse(led['priceCents']! as String),
          },
        ],
      };

      final prep = await writePort.prepare(payload);
      expect(prep.canProceed, isTrue);

      final outcome = await writePort.execute(payload);
      expect(outcome.succeeded, isTrue);
      expect(outcome.verified, isTrue);

      final created = await repository.findById(outcome.recordId!);
      expect(created, isNotNull);
      expect(created!.items, hasLength(3));

      final expectedSubtotal =
          int.parse(dj['priceCents']! as String) +
          int.parse(mov['priceCents']! as String) * 4 +
          int.parse(led['priceCents']! as String);
      expect(created.subtotalCents, expectedSubtotal);
      expect(created.totalCents, expectedSubtotal);
      expect(created.items[0].unitPriceCents, int.parse(dj['priceCents']! as String));
      expect(created.items[1].unitPriceCents, int.parse(mov['priceCents']! as String));
      expect(created.items[2].unitPriceCents, int.parse(led['priceCents']! as String));

      evidence.add(
        'D2) ${created.number}: 3 itens do catálogo, subtotal=$expectedSubtotal, '
        'total=$expectedSubtotal (relido do SQLite)',
      );
      stdout.writeln('PARTE D2 — criado ${created.number} '
          'total=${created.totalCents} centavos');
    });
  }, skip: skip);

  tearDownAll(() {
    stdout.writeln('\n===== EVIDÊNCIAS DA HOMOLOGAÇÃO =====');
    for (final line in evidence) {
      stdout.writeln('• $line');
    }
  });
}
