// HOMOLOGAÇÃO — BUG DOS ITENS DO ORÇAMENTO (0.3.8+10)
//
// Prova, sobre uma CÓPIA DESCARTÁVEL do banco oficial (nunca o original), que o
// DJ PRO AI passa a enxergar os itens reais do orçamento `ORC-2026-0006`,
// mantendo pacotes e componentes internos.
//
// Parte A — determinística (sem rede): a tool de produção, apontada para o
//   banco real copiado, devolve os 8 itens e a hierarquia de pacotes.
// Parte B — modelo real (rede): o pipeline de produção responde à pergunta
//   exata do Product Owner com os itens reais.
//
// Rodar:
//   flutter test test/homologation/dj_pro_ai_quote_items_homolog_test.dart \
//     --dart-define=HOMOLOG_DB=/tmp/op10_homolog/eventpro.sqlite \
//     --dart-define-from-file=env.beta.json -r expanded
import 'dart:convert';
import 'dart:io';

import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/features/assistant/domain/agent_core/agent_core.dart';
import 'package:eventpro/features/assistant/domain/model_provider/assistant_model.dart';
import 'package:eventpro/features/assistant/domain/model_provider/assistant_model_provider_port.dart';
import 'package:eventpro/features/assistant/domain/play_module_query/play_module.dart';
import 'package:eventpro/features/assistant/domain/play_module_query/play_module_query.dart';
import 'package:eventpro/features/assistant/domain/tool_registry/play_tool_registry.dart';
import 'package:eventpro/features/assistant/presentation/play/play_local_pipeline.dart';
import 'package:eventpro/features/assistant/services/agent_core/agent_core_gateway.dart';
import 'package:eventpro/features/assistant/services/agent_core/agent_core_routing_policy.dart';
import 'package:eventpro/features/assistant/services/agent_core/agent_tool_router.dart';
import 'package:eventpro/features/assistant/services/agent_core/deepseek_agent_reasoner.dart';
import 'package:eventpro/features/assistant/services/agent_core/erp_module_agent_tools.dart';
import 'package:eventpro/features/assistant/services/agent_core/module_read_agent_tool.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:eventpro/features/assistant/services/local_assistant_read_gateway.dart';
import 'package:eventpro/features/assistant/services/local_play_model_orchestrator.dart';
import 'package:eventpro/features/assistant/services/local_play_module_query_service.dart';
import 'package:eventpro/features/equipment/data/repositories/drift_equipment_repository.dart';
import 'package:eventpro/features/equipment/data/repositories/drift_quote_equipment_repository.dart';
import 'package:eventpro/features/quotes/assistant/quote_assistant_read_adapter.dart';
import 'package:eventpro/features/quotes/data/repositories/drift_quote_repository.dart';
import 'package:eventpro/features/quotes/utils/quote_query_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

const String _endpoint = String.fromEnvironment('DJPROAI_ENDPOINT');
const String _secret = String.fromEnvironment('DJPROAI_SECRET');
const String _dbPath = String.fromEnvironment(
  'HOMOLOG_DB',
  defaultValue: '/tmp/op10_homolog/eventpro.sqlite',
);

final bool _configured =
    _endpoint.trim().isNotEmpty && _secret.trim().isNotEmpty;

const String _skipReason =
    'homologação: rode com --dart-define-from-file=env.beta.json';

const String _question =
    'quais os itens e equipamentos do orçamento do evento do dia 10/10/2026';

/// O que a tela de detalhe mostra como "ITENS DO ORÇAMENTO (8)".
const List<String> _expectedTopLevel = [
  'DJ',
  'KIT ILUMINAÇÃO CÊNICA',
  'KIT PAINEL DE LED P3.9 2X3',
  'PRATICÁVEL',
  'PAR LED 18X15',
  'RIDER BANDA SIMPLIFICADO',
  'STROOBO 1000w',
  'MOVING HEAD 9R',
];

const List<String> _expectedRiderComponents = [
  'MESA DM20 SOUNDKING',
  'MONITOR 15A',
  'SUBWOOFER 18X2',
  'CABO XLR 10M',
];

void main() {
  final dbFile = File(_dbPath);
  final homologDir = Directory(dbFile.parent.path);

  group('HOMOLOGAÇÃO 0.3.8+10 — itens do orçamento (banco copiado)', () {
    late AppDatabase database;
    late DriftQuoteRepository quotes;
    late ListQuoteEquipmentAgentTool tool;

    setUp(() async {
      database = AppDatabase.forTesting(dbFile);
      quotes = DriftQuoteRepository(database);
      tool = ListQuoteEquipmentAgentTool(
        quotes,
        DriftQuoteEquipmentRepository(database),
        DriftEquipmentRepository(database),
      );
    });

    tearDown(() async => database.close());

    test('pré-voo — a cópia do banco existe e o ORC-2026-0006 está presente',
        () async {
      expect(dbFile.existsSync(), isTrue, reason: 'cópia em $_dbPath');
      final quote = (await quotes.listAll())
          .firstWhere((q) => q.number == 'ORC-2026-0006');
      expect(quote.items, hasLength(8));
    });

    test(
        'PARTE A — a tool devolve os 8 itens reais e a hierarquia de pacotes',
        () async {
      final result = await tool.handle(
        AgentToolCall(
          id: 'c1',
          name: 'list_quote_equipment',
          arguments: const {'quoteNumber': 'ORC-2026-0006'},
        ),
        AgentToolContext(session: AgentSession(), userText: _question),
      );

      expect(result.ok, isTrue);
      final data = result.data! as Map;
      expect(data['totalItems'], 8);
      final items = (data['items']! as List).cast<Map>();
      expect(items.map((i) => i['name']), containsAllInOrder(_expectedTopLevel));

      final dj = items.firstWhere((i) => i['name'] == 'DJ');
      expect(dj['isPackage'], isFalse);
      expect(dj.containsKey('components'), isFalse);

      final kit = items.firstWhere((i) => i['name'] == 'KIT ILUMINAÇÃO CÊNICA');
      expect(kit['isPackage'], isTrue);
      final kitComponents = (kit['components']! as List).cast<Map>();
      expect(kitComponents.single['name'], 'PAR LED 18X15');
      expect(kitComponents.single['quantityPerPackage'], 20);

      final rider =
          items.firstWhere((i) => i['name'] == 'RIDER BANDA SIMPLIFICADO');
      expect(rider['isPackage'], isTrue);
      final riderComponents = (rider['components']! as List).cast<Map>();
      expect(
        riderComponents.map((c) => c['name']),
        containsAll(_expectedRiderComponents),
      );

      homologDir.createSync(recursive: true);
      File('${homologDir.path}/parte_a_payload.json')
          .writeAsStringSync(const JsonEncoder.withIndent('  ').convert(data));
    },
    );

    test('PARTE B — o DJ PRO AI responde com os itens reais (modelo real)',
        () async {
      final surface = _Surface(database);
      final result = await surface.pipeline.process(_question);

      final evidence = <String>[
        'pergunta: $_question',
        'agentCoreUsed: ${result.agentCoreUsed}',
        'toolId: ${result.toolId}',
        'resposta: ${result.replyText}',
      ];
      homologDir.createSync(recursive: true);
      File('${homologDir.path}/parte_b_resposta.txt')
          .writeAsStringSync(evidence.join('\n'));
      // ignore: avoid_print
      for (final line in evidence) {
        print(line);
      }

      expect(result.agentCoreUsed, isTrue,
          reason: 'o turno deve ser do Agent Core');
      final reply = result.replyText.toLowerCase();
      expect(
        reply.contains('dj') ||
            reply.contains('rider') ||
            reply.contains('ilumina') ||
            reply.contains('painel'),
        isTrue,
        reason: 'a resposta deve citar itens reais: ${result.replyText}',
      );
      expect(
        reply.contains('nenhum') ||
            reply.contains('não há itens') ||
            reply.contains('nao ha itens'),
        isFalse,
        reason: 'não pode dizer que não há itens: ${result.replyText}',
      );
    },
    skip: _configured ? false : _skipReason,
    );
  });
}

/// Superfície de produção (mesma fiação do app), com o banco copiado.
class _Surface {
  _Surface(this.database) {
    final quotes = DriftQuoteRepository(database);
    final quoteEquipment = DriftQuoteEquipmentRepository(database);
    final equipment = DriftEquipmentRepository(database);

    final modulePort = LocalPlayModuleQueryService(
      gateway: LocalAssistantReadGateway(
        quoteAdapter: QuoteAssistantReadAdapter(QuoteQueryService(quotes)),
      ),
    );

    final capabilities = AssistantCapabilities.localPlayUi(demoFriendly: true)
        .copyWith(canPlayModelContext: true, canPlayDiagnosticSurfaces: false);

    tools = const AgentToolRegistry().enabled(capabilities: capabilities);

    final toolModules = <String, String>{
      for (final tool in PlayToolRegistry.tools)
        tool.wireName: tool.module.name,
    };

    engine = AgentCoreEngine(
      reasoner: brain,
      executor: AgentToolRouter([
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
        FindQuoteAgentTool(quotes),
        ListQuoteEquipmentAgentTool(quotes, quoteEquipment, equipment),
      ]),
      tools: tools,
      capabilities: capabilities,
      policy: const AgentPolicy(maxSteps: 8),
    );

    conversation = AgentCoreConversation(
      engine: engine,
      routing: AgentCoreRoutingPolicy(toolModules: toolModules),
    );

    pipeline = PlayLocalPipeline(
      capabilities: capabilities,
      moduleQueryPort: modulePort,
      agentCore: conversation,
      modelOrchestrator: LocalPlayModelOrchestrator(
        port: legacy,
        moduleQueryPort: modulePort,
      ),
      clock: () => DateTime(2026, 10, 8, 9),
    );
  }

  final AppDatabase database;

  /// O modelo REAL — nunca o `DeterministicAgentReasoner`.
  late final DeepSeekAgentReasoner brain = DeepSeekAgentReasoner(
    client: http.Client(),
    endpointUrl: _endpoint,
    timeout: const Duration(seconds: 90),
  );

  final _LegacyModelPort legacy = _LegacyModelPort();

  late final List<AgentTool> tools;
  late final AgentCoreEngine engine;
  late final AgentCoreConversation conversation;
  late final PlayLocalPipeline pipeline;
}

/// O caminho legado nunca pode responder turno operacional.
class _LegacyModelPort implements AssistantModelProviderPort {
  int calls = 0;

  @override
  Future<AssistantModelResponse> complete(AssistantModelRequest request) async {
    calls++;
    return AssistantModelResponse(
      id: 'legacy-blocked-$calls',
      providerId: 'legacy-blocked',
      modelId: request.modelId ?? 'unknown',
      content: '',
      createdAt: DateTime.now().toUtc(),
      error: const AssistantModelError(
        code: 'legacy_path_not_allowed',
        message: 'turno operacional não pode ser respondido pelo legado',
      ),
    );
  }

  @override
  Stream<AssistantModelResponse> stream(AssistantModelRequest request) =>
      const Stream<AssistantModelResponse>.empty();

  @override
  Future<int> countTokens(AssistantModelRequest request) async => 0;

  @override
  bool supportsVision() => false;

  @override
  bool supportsAudio() => false;

  @override
  bool supportsTools() => false;

  @override
  bool supportsJson() => false;

  @override
  Future<AssistantModelProviderHealth> health() async =>
      AssistantModelProviderHealth(
        status: AssistantModelProviderHealthStatus.unavailable,
        checkedAt: DateTime.utc(2026, 10, 5),
      );
}
