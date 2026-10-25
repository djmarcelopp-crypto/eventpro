// DIAGNÓSTICO DE HOMOLOGAÇÃO — o fluxo conversacional COMPLETO do app.
//
// Diferente de `dj_pro_ai_create_quote_real_model_test.dart` (que exercita o
// write isolado), este teste monta a MESMA superfície que o app usa na rota do
// PLAY: `agentCoreCapabilities` no cérebro/executor, as capabilities da rota no
// pipeline, leitura de catálogo real e o `QuoteCreateWritePort` de produção
// sobre um banco SQLite REAL (cópia isolada do container pro112).
//
//   flutter test test/homologation/conversational_quote_app_wiring_test.dart \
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
import 'package:eventpro/features/equipment/data/repositories/drift_equipment_repository.dart';
import 'package:eventpro/features/equipment/data/repositories/drift_quote_equipment_repository.dart';
import 'package:eventpro/features/quotes/assistant/quote_assistant_read_adapter.dart';
import 'package:eventpro/features/quotes/assistant/quote_create_write_port.dart';
import 'package:eventpro/features/quotes/data/repositories/drift_quote_repository.dart';
import 'package:eventpro/features/quotes/utils/quote_draft_creation_service.dart';
import 'package:eventpro/features/quotes/utils/quote_query_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

const String _endpoint = String.fromEnvironment('DJPROAI_ENDPOINT');
const String _secret = String.fromEnvironment('DJPROAI_SECRET');
final bool _configured =
    _endpoint.trim().isNotEmpty && _secret.trim().isNotEmpty;

/// Cópia isolada do banco do container pro112 (o original nunca é tocado).
File _isolatedDatabase() {
  final source = File(
    '${Platform.environment['HOME']}/Library/Containers/'
    'com.example.eventpro.pro112/Data/Library/Application Support/'
    'com.example.eventpro.pro112/eventpro/db/eventpro.sqlite',
  );
  final dir = Directory.systemTemp.createTempSync('eventpro_homolog_');
  final target = File('${dir.path}/eventpro.sqlite');
  if (source.existsSync()) {
    source.copySync(target.path);
  }
  return target;
}

class _Surface {
  _Surface(this.database) {
    final quotes = DriftQuoteRepository(database);
    final quoteEquipment = DriftQuoteEquipmentRepository(database);
    final equipment = DriftEquipmentRepository(database);
    final catalog = DriftCatalogRepository(database);

    final modulePort = LocalPlayModuleQueryService(
      gateway: LocalAssistantReadGateway(
        quoteAdapter: QuoteAssistantReadAdapter(QuoteQueryService(quotes)),
        additionalAdapters: {
          AssistantReadModules.catalog: CatalogAssistantReadAdapter(catalog),
        },
      ),
    );

    // AGENTE = o que o app liga no cérebro (agentCoreCapabilities).
    final brainCapabilities = AssistantCapabilities.localPlayUi().copyWith(
      canPlayModelContext: true,
      canPlayDiagnosticSurfaces: false,
      canExecuteCreateEvent: true,
      canExecuteCreateClient: true,
      canExecuteCreateQuote: true,
    );
    // INTERFACE = o que a rota do PLAY realmente passa ao pipeline.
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
            // Mesma validação do app: o id tem de existir no catálogo real.
            findCatalogItem: catalog.findById,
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
  late final List<AgentTool> tools;
  late final AgentCoreEngine engine;
  late final AgentCoreConversation conversation;
  late final PlayLocalPipeline pipeline;

  Future<PlayPipelineResult> send(String text) => pipeline.process(text);

  void dump(String label, PlayPipelineResult result) {
    // ignore: avoid_print
    print('\n===== $label =====');
    // ignore: avoid_print
    print('reply: ${result.replyText}');
    final outcome = pipeline.lastAgentOutcome;
    if (outcome == null) {
      // ignore: avoid_print
      print('agentOutcome: <nenhum>');
      return;
    }
    // ignore: avoid_print
    print('stopReason: ${outcome.stopReason}');
    // ignore: avoid_print
    print('tools: ${outcome.calledTools}');
    // ignore: avoid_print
    print('executes: ${outcome.executes} verified: ${outcome.verified}');
    // ignore: avoid_print
    print('diagnostics: ${outcome.diagnostics}');
    for (final step in outcome.steps) {
      // ignore: avoid_print
      print('  step ${step.index}: '
          '${step.calls.map((c) => '${c.name}(${c.arguments})').join(', ')}');
      for (final r in step.results) {
        // ignore: avoid_print
        print('    -> ok=${r.ok} ${r.error ?? ''} ${r.data}');
      }
    }
  }
}

void main() {
  late File dbFile;
  late _Surface surface;

  setUpAll(() {
    dbFile = _isolatedDatabase();
  });

  setUp(() {
    surface = _Surface(AppDatabase(NativeDatabase(dbFile)));
  });

  tearDown(() async {
    await surface.database.close();
  });

  test('TESTE A — pedido direto de orçamento em linguagem natural', () async {
    if (!_configured) {
      markTestSkipped('rode com --dart-define-from-file=env.beta.json');
      return;
    }
    await surface.database.customSelect('SELECT 1').get();

    final turn1 = await surface.send(
      'Faça um orçamento de um palco de praticável de 3 x 6 metros por R\$ 2.000.',
    );
    surface.dump('TURNO 1 — pedido', turn1);

    final outcome = surface.pipeline.lastAgentOutcome;
    if (outcome?.stopReason == AgentStopReason.needsConfirmation) {
      final turn2 = await surface.send('Sim, pode criar.');
      surface.dump('TURNO 2 — confirmação', turn2);
    }

    final quotes = DriftQuoteRepository(surface.database);
    final all = await quotes.listAll();
    // ignore: avoid_print
    print('\n>>> orçamentos no banco: ${all.length}');
    for (final q in all) {
      // ignore: avoid_print
      print('  ${q.number} ${q.clientSnapshot.displayName} '
          'total=${q.totalCents} itens=${q.items.length}');
    }
  }, timeout: const Timeout(Duration(minutes: 5)));
}
