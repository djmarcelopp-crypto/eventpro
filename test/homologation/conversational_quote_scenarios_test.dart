// CENÁRIOS B–E — homologação do fluxo conversacional com o MODELO REAL.
//
// Mesma superfície de produção do app (agentCoreCapabilities + catálogo real +
// QuoteCreateWritePort) sobre cópia isolada do banco pro112.
//
//   flutter test test/homologation/conversational_quote_scenarios_test.dart \
//     --dart-define-from-file=env.beta.json -r expanded
import 'dart:io';

import 'package:drift/native.dart';
import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/features/assistant/domain/agent_core/agent_core.dart';
import 'package:eventpro/features/assistant/domain/play_module_query/play_module_query.dart';
import 'package:eventpro/features/assistant/domain/tool_registry/play_tool_registry.dart';
import 'package:eventpro/features/assistant/models/assistant_read_query.dart';
import 'package:eventpro/features/assistant/presentation/play/play_local_pipeline.dart';
import 'package:eventpro/features/assistant/services/agent_core/agent_core_gateway.dart';
import 'package:eventpro/features/assistant/services/agent_core/agent_core_routing_policy.dart';
import 'package:eventpro/features/assistant/services/agent_core/agent_tool_router.dart';
import 'package:eventpro/features/assistant/services/agent_core/deepseek_agent_reasoner.dart';
import 'package:eventpro/features/assistant/services/agent_core/erp_module_agent_tools.dart';
import 'package:eventpro/features/assistant/services/agent_core/module_read_agent_tool.dart';
import 'package:eventpro/features/assistant/services/agent_core/module_write_agent_tool.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:eventpro/features/assistant/services/local_assistant_read_gateway.dart';
import 'package:eventpro/features/assistant/services/local_play_module_query_service.dart';
import 'package:eventpro/features/catalog/assistant/catalog_assistant_read_adapter.dart';
import 'package:eventpro/features/catalog/data/repositories/drift_catalog_repository.dart';
import 'package:eventpro/features/clients/assistant/client_write_adapter.dart';
import 'package:eventpro/features/clients/data/repositories/drift_client_repository.dart';
import 'package:eventpro/features/equipment/data/repositories/drift_equipment_repository.dart';
import 'package:eventpro/features/equipment/data/repositories/drift_quote_equipment_repository.dart';
import 'package:eventpro/features/quotes/assistant/quote_assistant_read_adapter.dart';
import 'package:eventpro/features/quotes/assistant/quote_create_write_port.dart';
import 'package:eventpro/features/quotes/data/repositories/drift_quote_repository.dart';
import 'package:eventpro/features/quotes/models/quote.dart';
import 'package:eventpro/features/quotes/utils/quote_draft_creation_service.dart';
import 'package:eventpro/features/quotes/utils/quote_query_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

const String _endpoint = String.fromEnvironment('DJPROAI_ENDPOINT');
const String _secret = String.fromEnvironment('DJPROAI_SECRET');
final bool _configured =
    _endpoint.trim().isNotEmpty && _secret.trim().isNotEmpty;

File _isolatedDatabase() {
  final source = File(
    '${Platform.environment['HOME']}/Library/Containers/'
    'com.example.eventpro.pro112/Data/Library/Application Support/'
    'com.example.eventpro.pro112/eventpro/db/eventpro.sqlite',
  );
  final dir = Directory.systemTemp.createTempSync('eventpro_homolog_');
  final target = File('${dir.path}/eventpro.sqlite');
  if (source.existsSync()) source.copySync(target.path);
  return target;
}

class _Surface {
  _Surface(this.database) {
    final quotes = DriftQuoteRepository(database);
    final quoteEquipment = DriftQuoteEquipmentRepository(database);
    final equipment = DriftEquipmentRepository(database);
    final catalog = DriftCatalogRepository(database);
    final clients = DriftClientRepository(database);
    this.quotes = quotes;
    this.catalog = catalog;
    this.clients = clients;

    final modulePort = LocalPlayModuleQueryService(
      gateway: LocalAssistantReadGateway(
        quoteAdapter: QuoteAssistantReadAdapter(QuoteQueryService(quotes)),
        additionalAdapters: {
          AssistantReadModules.catalog: CatalogAssistantReadAdapter(catalog),
        },
      ),
    );

    final brainCapabilities = AssistantCapabilities.localPlayUi().copyWith(
      canPlayModelContext: true,
      canPlayDiagnosticSurfaces: false,
      canExecuteCreateEvent: true,
      canExecuteCreateClient: true,
      canExecuteCreateQuote: true,
    );
    final surfaceCapabilities = AssistantCapabilities.localPlayUi().copyWith(
      canPlayModelContext: true,
      canPlayDiagnosticSurfaces: false,
      canExecuteCreateEvent: true,
      canExecuteGenerateImage: true,
    );

    tools = const AgentToolRegistry().enabled(capabilities: brainCapabilities);

    engine = AgentCoreEngine(
      reasoner: DeepSeekAgentReasoner(
        client: http.Client(),
        endpointUrl: _endpoint,
        timeout: const Duration(seconds: 90),
      ),
      executor: AgentToolRouter([
        ModuleWriteAgentTool(
          QuoteCreateWritePort(
            createDraft: QuoteDraftCreationService(quotes).createDraft,
            readById: quotes.findById,
            listAll: quotes.listAll,
            // O app valida o vínculo contra o catálogo real antes de gravar.
            // A homologação tem de exercitar exatamente essa porta.
            findCatalogItem: catalog.findById,
          ),
        ),
        ModuleWriteAgentTool(
          ClientCreateWritePort(
            create: (draft) async {
              // Mesmo caminho de `ClientsNotifier.createClient`: id gerado na
              // criação e persistência real.
              await clients.insert(draft);
              return clients.findById(draft.id);
            },
            readById: clients.findById,
          ),
        ),
        ModuleReadAgentTool(
          name: 'search_quotes',
          module: PlayModule.quote,
          port: modulePort,
          nameFilterField: 'clientDisplayName',
          numberFilterField: 'number',
        ),
        ModuleReadAgentTool(
          name: 'get_quote',
          module: PlayModule.quote,
          port: modulePort,
          numberFilterField: 'number',
        ),
        ModuleReadAgentTool(
          name: 'search_catalog',
          module: PlayModule.catalog,
          port: modulePort,
          nameFilterField: 'name',
        ),
        ModuleReadAgentTool(
          name: 'search_client',
          module: PlayModule.client,
          port: modulePort,
          nameFilterField: 'name',
        ),
        ModuleReadAgentTool(
          name: 'query_inventory',
          module: PlayModule.equipment,
          port: modulePort,
          nameFilterField: 'name',
        ),
        FindQuoteAgentTool(quotes),
        ListQuoteEquipmentAgentTool(quotes, quoteEquipment, equipment),
      ]),
      tools: tools,
      capabilities: brainCapabilities,
      policy: const AgentPolicy(maxSteps: 12),
    );

    conversation = AgentCoreConversation(
      engine: engine,
      routing: AgentCoreRoutingPolicy(
        toolModules: {
          for (final tool in PlayToolRegistry.tools)
            tool.wireName: tool.module.name,
        },
      ),
    );

    pipeline = PlayLocalPipeline(
      capabilities: surfaceCapabilities,
      moduleQueryPort: modulePort,
      agentCore: conversation,
    );
  }

  final AppDatabase database;
  late final DriftQuoteRepository quotes;
  late final DriftCatalogRepository catalog;
  late final DriftClientRepository clients;
  late final List<AgentTool> tools;
  late final AgentCoreEngine engine;
  late final AgentCoreConversation conversation;
  late final PlayLocalPipeline pipeline;

  AgentRunResult? get last => pipeline.lastAgentOutcome;

  Future<String> send(String text) async {
    final result = await pipeline.process(text);
    final o = last;
    // ignore: avoid_print
    print('\n>>> "$text"');
    // ignore: avoid_print
    print('reply: ${result.replyText}');
    if (o != null) {
      // ignore: avoid_print
      print('stop=${o.stopReason} tools=${o.calledTools} '
          'executes=${o.executes} verified=${o.verified}');
    }
    return result.replyText;
  }

  Future<List<Quote>> allQuotes() => quotes.listAll();
}

void main() {
  late File dbFile;

  setUpAll(() {
    dbFile = _isolatedDatabase();
  });

  Future<_Surface> open() async {
    final surface = _Surface(AppDatabase(NativeDatabase(dbFile)));
    await surface.database.customSelect('SELECT 1').get();
    return surface;
  }

  test('B — dados faltantes: não grava antes de ter o necessário', () async {
    if (!_configured) {
      markTestSkipped('rode com --dart-define-from-file=env.beta.json');
      return;
    }
    final s = await open();
    addTearDown(s.database.close);
    final before = (await s.allQuotes()).length;

    await s.send('Quero fazer um orçamento para um aniversário.');
    // ignore: avoid_print
    print('executou? ${s.last?.executes}');
    final after = (await s.allQuotes()).length;
    expect(after, before, reason: 'nenhum orçamento pode ser gravado sem dados');
  }, timeout: const Timeout(Duration(minutes: 4)));

  test('C — catálogo: preço do MOVING HEAD 9R', () async {
    if (!_configured) {
      markTestSkipped('rode com --dart-define-from-file=env.beta.json');
      return;
    }
    final s = await open();
    addTearDown(s.database.close);

    final reply = await s.send('Quanto custa o MOVING HEAD 9R?');
    expect(s.last?.calledTools, contains('search_catalog'));
    expect(reply.replaceAll('.', ''), contains('100'));
  }, timeout: const Timeout(Duration(minutes: 4)));

  test('D — vários itens: proposta, confirmação e persistência', () async {
    if (!_configured) {
      markTestSkipped('rode com --dart-define-from-file=env.beta.json');
      return;
    }
    final s = await open();
    addTearDown(s.database.close);
    final before = (await s.allQuotes()).length;

    await s.send(
      'Monte um orçamento para o cliente Kayque Jhonatan Oliveria Dutra '
      'com 2 MOVING HEAD 9R e 4 PAR LED 15X15 RGBWA para um evento no dia '
      '20/12/2026.',
    );
    if (s.last?.stopReason == AgentStopReason.needsConfirmation) {
      await s.send('Sim, pode criar.');
    }

    final all = await s.allQuotes();
    expect(all.length, before + 1, reason: 'um rascunho deve ser criado');
    final created = all.last;
    // ignore: avoid_print
    print('criado: ${created.number} total=${created.totalCents} '
        'itens=${created.items.map((i) => '${i.name} x${i.quantity} @${i.unitPriceCents}')}');
    expect(created.totalCents, greaterThan(0));
  }, timeout: const Timeout(Duration(minutes: 6)));

  test('E — cadastro de cliente de teste', () async {
    if (!_configured) {
      markTestSkipped('rode com --dart-define-from-file=env.beta.json');
      return;
    }
    final s = await open();
    addTearDown(s.database.close);

    await s.send(
      'Cadastre o cliente Teste Homologacao 113, telefone (67) 99999-0000.',
    );
    if (s.last?.stopReason == AgentStopReason.needsConfirmation) {
      await s.send('Sim, pode cadastrar.');
    }
    final clients = await s.clients.listAll();
    final created = clients.where(
      (c) => c.name.toLowerCase().contains('teste homologacao 113'),
    );
    // ignore: avoid_print
    print('clientes encontrados: ${created.map((c) => '${c.name} ${c.phone}')}');
    expect(created, isNotEmpty);
  }, timeout: const Timeout(Duration(minutes: 4)));

  // CLONAGEM COM VALORES — o cenário que gerou o `ORC-2026-0013` de R$ 0,00.
  // Modelo REAL sobre cópia do banco real: reproduzir um orçamento tem de
  // carregar preço, vínculo de catálogo e composição de pacotes — não apenas
  // nomes e quantidades.
  test('F — clonagem do ORC-2026-0006 preserva valores e identidade',
      () async {
    if (!_configured) {
      markTestSkipped('rode com --dart-define-from-file=env.beta.json');
      return;
    }
    final s = await open();
    addTearDown(s.database.close);
    final before = (await s.allQuotes()).length;

    await s.send(
      'Faça uma cópia do orçamento ORC-2026-0006 para o cliente '
      'Teste Clone Homolog, mantendo exatamente os mesmos itens, quantidades, '
      'preços e o desconto.',
    );
    if (s.last?.stopReason == AgentStopReason.needsConfirmation) {
      await s.send('Sim, pode criar.');
    }

    final all = await s.allQuotes();
    expect(all.length, before + 1, reason: 'uma única cópia deve ser criada');
    final clone = all.last;
    // ignore: avoid_print
    print('clone: ${clone.number} total=${clone.totalCents} '
        'itens=${clone.items.map((i) => '${i.name} x${i.quantity} '
            '@${i.unitPriceCents}/${i.catalogItemId}').join(' | ')}');

    expect(clone.items, hasLength(8), reason: 'os 8 itens da origem');
    expect(clone.subtotalCents, 880000);
    expect(clone.discountCents, 280000);
    expect(clone.totalCents, 600000);
    expect(
      clone.items.where((item) => item.unitPriceCents <= 0),
      isEmpty,
      reason: 'cópia não pode ter item de graça',
    );
    expect(
      clone.items.where((item) => (item.catalogItemId ?? '').isEmpty),
      isEmpty,
      reason: 'a cópia precisa continuar vinculada ao catálogo',
    );
    final packages =
        clone.items.where((item) => item.isPackageLine).toList();
    expect(packages, hasLength(2), reason: 'os 2 pacotes da origem');
    expect(
      packages.every((item) => (item.packageComponents ?? []).isNotEmpty),
      isTrue,
      reason: 'a composição dos pacotes precisa acompanhar a cópia',
    );

    // VALIDAÇÃO DE CATÁLOGO — todo vínculo copiado (item e componente) tem de
    // existir no catálogo real. Um clone com id inventado passaria nas
    // checagens acima e falharia aqui.
    final allItems = await s.catalog.listAll();
    final catalogIds = {for (final item in allItems) item.id};
    for (final item in clone.items) {
      final id = item.catalogItemId;
      expect(id, isNotNull, reason: 'item "${item.name}" sem vínculo');
      expect(
        catalogIds,
        contains(id),
        reason: 'item "${item.name}" aponta para id inexistente',
      );
      for (final component in item.packageComponents ?? const []) {
        final componentId = component.catalogItemId;
        expect(
          componentId,
          isNotNull,
          reason: 'componente "${component.name}" sem vínculo',
        );
        expect(
          catalogIds,
          contains(componentId),
          reason: 'componente "${component.name}" aponta para id inexistente',
        );
      }
    }
    // ignore: avoid_print
    print('vínculos validados: ${clone.items.length} itens + '
        '${clone.items.fold<int>(0, (sum, item) => sum + (item.packageComponents?.length ?? 0))} componentes '
        'existem no catálogo');
  }, timeout: const Timeout(Duration(minutes: 6)));
}
