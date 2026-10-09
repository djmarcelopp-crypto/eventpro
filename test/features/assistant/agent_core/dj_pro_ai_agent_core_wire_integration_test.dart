// DJ PRO AI — integração de FIO + banco, com o adapter de produção.
//
// Por que este teste existe (e o que ele NÃO falsifica):
//
//   * o SDK de produção (`DeepSeekAgentReasoner`) faz a requisição de verdade,
//     por socket, para um servidor local que fala o MESMO contrato da Edge
//     Function `djproai-model` (`supabase/functions/djproai-model/index.ts`);
//   * o servidor local valida o contrato como o provider real valida — inclusive
//     `function.arguments` como STRING JSON, `tool_calls` ecoado na mensagem do
//     assistant e `tool_call_id` na mensagem de tool. Um payload fora do padrão
//     vira 400 e o teste falha;
//   * as tools, o loop do Agent Core, o executor e os repositories são os de
//     produção; o banco é Drift/SQLite real (em memória, isolado no teste).
//
// A ÚNICA peça substituída é o cérebro remoto (o LLM): o "modelo" aqui decide
// por palavras-chave em vez de raciocinar. Isso está registrado como limitação —
// a validação com o DeepSeek real é o teste `test/homologation/…` (que exige
// rede para o backend).
//
// Fluxo exercitado: MENSAGEM → pipeline → Agent Core → HTTP → tool_calls →
// executor → DriftQuoteRepository → SQLite → tool message → HTTP → resposta.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/features/assistant/domain/agent_core/agent_core.dart';
import 'package:eventpro/features/assistant/domain/model_provider/assistant_model.dart';
import 'package:eventpro/features/assistant/domain/model_provider/assistant_model_credential.dart';
import 'package:eventpro/features/assistant/domain/model_provider/assistant_model_provider_port.dart';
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
import 'package:eventpro/features/equipment/data/repositories/drift_equipment_category_repository.dart';
import 'package:eventpro/features/equipment/data/repositories/drift_equipment_repository.dart';
import 'package:eventpro/features/equipment/data/repositories/drift_quote_equipment_repository.dart';
import 'package:eventpro/features/equipment/models/equipment.dart';
import 'package:eventpro/features/equipment/models/equipment_category.dart';
import 'package:eventpro/features/equipment/models/equipment_status.dart';
import 'package:eventpro/features/equipment/models/quote_equipment.dart';
import 'package:eventpro/features/quotes/assistant/quote_assistant_read_adapter.dart';
import 'package:eventpro/features/quotes/data/repositories/drift_quote_repository.dart';
import 'package:eventpro/features/quotes/models/quote.dart';
import 'package:eventpro/features/quotes/models/quote_client_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_client_type.dart';
import 'package:eventpro/features/quotes/models/quote_event_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_line_item.dart';
import 'package:eventpro/features/quotes/models/quote_status.dart';
import 'package:eventpro/features/quotes/models/quote_status_history_entry.dart';
import 'package:eventpro/features/quotes/utils/quote_query_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

final DateTime _clock = DateTime(2026, 10, 5, 9);

/// Credencial de teste — nunca um secret real: o valor é local e só o servidor
/// deste teste o conhece.
const String _testToken = 'test-bearer-token';

class _FixedSecretProvider implements AssistantSecretProvider {
  @override
  Future<AssistantModelCredential?> resolve() async =>
      const AssistantModelCredential(token: _testToken, source: 'test');
}

/// Stand-in do backend `djproai-model`: fala o contrato real do provider e
/// **valida** cada requisição como o provider valida.
class _BackendStandIn {
  _BackendStandIn._(this._server);

  static Future<_BackendStandIn> start() async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final standIn = _BackendStandIn._(server);
    server.listen(standIn._handle);
    return standIn;
  }

  final HttpServer _server;

  /// Corpos recebidos, na ordem — a prova de que o resultado da tool voltou ao
  /// modelo como uma segunda requisição.
  final List<Map<String, Object?>> requests = [];

  /// Violações de contrato detectadas (deveria terminar sempre vazio).
  final List<String> violations = [];

  /// FASE 4D — simula o **proxy ANTIGO**: ele ignora `tools`/`toolChoice` e
  /// devolve uma resposta sem o campo `toolCalls`. É a assinatura da Edge
  /// Function publicada antes do tool calling, e é o que precisa ser
  /// diagnosticável em vez de virar chatbox silencioso.
  bool staleProxy = false;

  String get endpoint =>
      'http://${_server.address.address}:${_server.port}/functions/v1/djproai-model';

  Future<void> close() => _server.close(force: true);

  Future<void> _handle(HttpRequest request) async {
    final body = await utf8.decoder.bind(request).join();
    if (request.uri.path != '/functions/v1/djproai-model') {
      return _reply(request, 404, {
        'error': {'code': 'not_found', 'message': 'rota desconhecida'},
      });
    }
    if (request.headers.value('authorization') != 'Bearer $_testToken') {
      return _reply(request, 401, {
        'error': {'code': 'unauthorized', 'message': 'Unauthorized.'},
      });
    }

    final Map<String, Object?> decoded =
        (jsonDecode(body) as Map).cast<String, Object?>();
    requests.add(decoded);

    final messages = (decoded['messages']! as List)
        .map((raw) => (raw as Map).cast<String, Object?>())
        .toList();

    if (staleProxy) {
      // Nem repassa tools, nem sabe devolver tool calls: exatamente o proxy
      // anterior à FASE 1.
      return _reply(request, 200, {
        'id': 'chatcmpl-stale',
        'model': 'deepseek-chat',
        'content': 'Claro! Qual evento você quer verificar?',
        'finishReason': 'stop',
        'usage': const {
          'promptTokens': 1,
          'completionTokens': 1,
          'totalTokens': 2,
        },
      });
    }

    final complaint = _validate(messages, decoded);
    if (complaint != null) {
      violations.add(complaint);
      return _reply(request, 400, {
        'error': {'code': 'invalid_request', 'message': complaint},
      });
    }

    return _reply(request, 200, _decide(messages));
  }

  /// O que o provider real rejeitaria.
  String? _validate(
    List<Map<String, Object?>> messages,
    Map<String, Object?> body,
  ) {
    final tools = body['tools'];
    if (tools is! List || tools.isEmpty) return 'tools ausente';
    if (body['toolChoice'] != 'auto') return 'toolChoice ausente/inválido';

    final answered = <String>{};
    for (final message in messages) {
      final role = message['role'];
      if (role == 'assistant') {
        final calls = message['tool_calls'];
        if (calls == null) continue;
        if (calls is! List) return 'tool_calls não é lista';
        for (final raw in calls) {
          final call = (raw as Map).cast<String, Object?>();
          final id = call['id'];
          if (id is! String || id.isEmpty) return 'tool_call sem id';
          if (call['type'] != 'function') return 'tool_call sem type=function';
          final function = (call['function']! as Map).cast<String, Object?>();
          final name = function['name'];
          if (name is! String || name.isEmpty) {
            return 'tool_call sem function.name';
          }
          final arguments = function['arguments'];
          // O ponto crítico: o provider exige STRING JSON (não objeto).
          if (arguments is! String) {
            return 'function.arguments precisa ser string JSON '
                '(recebido ${arguments.runtimeType})';
          }
          try {
            jsonDecode(arguments);
          } catch (_) {
            return 'function.arguments não é JSON válido';
          }
          answered.add(id);
        }
      } else if (role == 'tool') {
        final id = message['tool_call_id'];
        if (id is! String || !answered.contains(id)) {
          return 'tool result sem tool_call_id correspondente';
        }
        if (message['content'] is! String) return 'tool content não é string';
      }
    }
    return null;
  }

  /// O "modelo": decide a tool pela pergunta e, quando o resultado volta, monta
  /// a resposta **a partir do payload recebido** (nada de resposta hardcoded).
  Map<String, Object?> _decide(List<Map<String, Object?>> messages) {
    final system = (messages.first['content'] as String?) ?? '';
    final last = messages.last;

    if (last['role'] == 'tool') {
      final payload =
          (jsonDecode(last['content'] as String) as Map).cast<String, Object?>();
      final data = (payload['data'] as Map?)?.cast<String, Object?>() ?? {};
      final tool = payload['tool'];

      if (tool == 'list_quote_equipment') {
        final items = (data['items'] as List? ?? const [])
            .map((raw) => (raw as Map).cast<String, Object?>())
            .toList();
        final names = [
          for (final item in items)
            '${item['name'] ?? item['equipmentName']} (${item['quantity']}x)',
        ];
        return _text(
          'No orçamento ${data['quoteNumber']} (${data['eventName']}) estão '
          'planejados: ${names.join(', ')}.',
        );
      }

      if (tool == 'find_quote') {
        // `find_quote` publica campos planos.
        final records = (data['records'] as List? ?? const [])
            .map((raw) => (raw as Map).cast<String, Object?>())
            .toList();
        final parts = [
          for (final record in records)
            '${record['quoteNumber']} — ${record['client']} — '
                '${record['eventName'] ?? 'sem evento'}',
        ];
        return _text(
          'Encontrei ${records.length} orçamento(s): ${parts.join('; ')}.',
        );
      }

      // `search_quotes` publica o formato do adapter de orçamentos:
      // `displayName` é o número e os campos pedidos vivem em `attributes`
      // (cliente, evento, valor). O "modelo" só lê o que a tool devolveu.
      final records = (data['records'] as List? ?? const [])
          .map((raw) => (raw as Map).cast<String, Object?>())
          .toList();
      final parts = [
        for (final record in records)
          '${record['displayName']} — '
              '${_attribute(record, 'clientDisplayName')} — '
              '${_attribute(record, 'eventName')} — '
              'R\$ ${_attribute(record, 'totalCents')}',
      ];
      return _text(
        'Encontrei ${records.length} orçamento(s): ${parts.join('; ')}.',
      );
    }

    final user = [
      for (final message in messages)
        if (message['role'] == 'user') (message['content'] as String? ?? ''),
    ].last;
    final folded = user.toLowerCase();

    if (folded.contains('equipamento')) {
      // Primeiro o número que o próprio usuário citou; se ele não citou nenhum
      // ("nele"), resolve pelo CONTEXTO que o cérebro colocou no prompt
      // (registros recentes da conversa).
      final pattern = RegExp(r'ORC-\d{4}-\d{4}');
      final number =
          pattern.firstMatch(user)?.group(0) ?? pattern.firstMatch(system)?.group(0);
      if (number == null) {
        return _text('Não sei a qual orçamento você se refere.');
      }
      return _toolCall('list_quote_equipment', {'quoteNumber': number});
    }

    if (folded.contains('casamento')) {
      return _toolCall('find_quote', {'eventContains': 'casamento'});
    }

    return _toolCall('search_quotes', {'limit': 5});
  }

  Map<String, Object?> _toolCall(String name, Map<String, Object?> args) => {
    'content': '',
    'finishReason': 'tool_calls',
    'toolCalls': [
      {
        'id': 'call-$name',
        'type': 'function',
        'function': {'name': name, 'arguments': jsonEncode(args)},
      },
    ],
    'usage': const {'promptTokens': 1, 'completionTokens': 1, 'totalTokens': 2},
  };

  Map<String, Object?> _text(String content) => {
    'content': content,
    'finishReason': 'stop',
    'toolCalls': const [],
    'usage': const {'promptTokens': 1, 'completionTokens': 1, 'totalTokens': 2},
  };

  /// Lê um campo allowlisted de `attributes` (o adapter publica tudo como
  /// string), sem inventar nada quando o campo não veio.
  static String _attribute(Map<String, Object?> record, String field) {
    final attributes = record['attributes'];
    if (attributes is Map) {
      final value = attributes[field];
      if (value != null) return value.toString();
    }
    return '($field ausente)';
  }

  void _reply(HttpRequest request, int status, Map<String, Object?> body) {
    request.response
      ..statusCode = status
      ..headers.contentType = ContentType.json
      ..write(jsonEncode(body));
    unawaited(request.response.close());
  }
}

/// Superfície de produção apontada para o backend local.
class _Surface {
  _Surface(this.backend, this.database) {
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

    final toolModules = <String, String>{
      for (final tool in PlayToolRegistry.tools)
        tool.wireName: tool.module.name,
    };

    engine = AgentCoreEngine(
      reasoner: DeepSeekAgentReasoner(
        client: http.Client(),
        secretProvider: _FixedSecretProvider(),
        endpointUrl: backend.endpoint,
        timeout: const Duration(seconds: 20),
      ),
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
      tools: const AgentToolRegistry().enabled(capabilities: capabilities),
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
        port: _NoLegacyModelPort(),
        moduleQueryPort: modulePort,
      ),
      clock: () => _clock,
    );
  }

  late final AgentCoreEngine engine;
  late final AgentCoreConversation conversation;
  late final PlayLocalPipeline pipeline;

  final _BackendStandIn backend;
  final AppDatabase database;
}

/// Se o cérebro conversacional legado for consultado, o turno falhou.
class _NoLegacyModelPort implements AssistantModelProviderPort {
  @override
  Future<AssistantModelResponse> complete(AssistantModelRequest request) async {
    throw StateError('o chatbox legado não pode ser o cérebro do turno');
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

Quote _draft({
  required String id,
  required String client,
  required String event,
  required DateTime eventDate,
  required DateTime createdAt,
  required int totalCents,
}) => Quote(
  id: id,
  number: 'ASSIGNED-BY-DATABASE',
  status: QuoteStatus.draft,
  clientSnapshot: QuoteClientSnapshot(
    sourceClientId: 'client-$id',
    type: QuoteClientType.individual,
    displayName: client,
  ),
  eventSnapshot: QuoteEventSnapshot(name: event, date: eventDate),
  items: [
    QuoteLineItem(
      catalogItemId: 'item-$id',
      name: 'Locação de som',
      unit: 'Unidade',
      quantity: 1,
      unitPriceCents: totalCents,
      lineTotalCents: totalCents,
    ),
  ],
  subtotalCents: totalCents,
  discountCents: 0,
  freightCents: 0,
  totalCents: totalCents,
  statusHistory: [
    QuoteStatusHistoryEntry(
      previousStatus: null,
      newStatus: QuoteStatus.draft,
      changedAt: createdAt,
    ),
  ],
  createdAt: createdAt,
  updatedAt: createdAt,
);

class _Seed {
  const _Seed({
    required this.numbers,
    required this.focusNumber,
    required this.focusItemNames,
  });

  final List<String> numbers;
  final String focusNumber;

  /// Itens comerciais reais do orçamento foco (`quote_line_items`) — a fonte
  /// que a tela mostra e que a tool passou a devolver.
  final List<String> focusItemNames;
}

Future<_Seed> _seed(AppDatabase database) async {
  final quotes = DriftQuoteRepository(database);

  await DriftEquipmentCategoryRepository(database).insert(
    EquipmentCategory(
      id: 'cat-som',
      name: 'Som',
      createdAt: _clock,
      updatedAt: _clock,
    ),
  );
  await DriftEquipmentRepository(database).insert(
    Equipment(
      id: 'eq-jbl',
      name: 'Caixa de Som JBL',
      categoryId: 'cat-som',
      totalQuantity: 4,
      status: EquipmentStatus.available,
      createdAt: _clock,
      updatedAt: _clock,
    ),
  );

  await quotes.insert(
    _draft(
      id: 'quote-oldest',
      client: 'Maria Silva',
      event: 'Formatura UFMS',
      eventDate: DateTime(2026, 11, 20),
      createdAt: DateTime(2026, 9, 28, 10),
      totalCents: 180000,
    ),
  );
  final focus = await quotes.insert(
    _draft(
      id: 'quote-focus',
      client: 'João Batista',
      event: 'Casamento de Sábado',
      eventDate: DateTime(2026, 10, 10),
      createdAt: DateTime(2026, 10, 4, 10),
      totalCents: 450000,
    ),
  );

  await DriftQuoteEquipmentRepository(database).insert(
    QuoteEquipment(
      id: 'qe-jbl',
      quoteId: focus.id,
      equipmentId: 'eq-jbl',
      quantity: 2,
      createdAt: _clock,
      updatedAt: _clock,
    ),
  );

  final all = await quotes.listAll();
  return _Seed(
    numbers: [for (final quote in all) quote.number],
    focusNumber: focus.number,
    focusItemNames: const ['Locação de som'],
  );
}

void main() {
  late _BackendStandIn backend;
  late AppDatabase database;
  late _Surface surface;
  late _Seed seed;

  setUp(() async {
    backend = await _BackendStandIn.start();
    database = AppDatabase(NativeDatabase.memory());
    surface = _Surface(backend, database);
    seed = await _seed(database);
  });

  tearDown(() async {
    await backend.close();
    await database.close();
  });

  test('a requisição sai no contrato do provider (tools/toolChoice/arguments)',
      () async {
    final result = await surface.pipeline.process(
      'Me mostre os 5 últimos orçamentos.',
    );

    expect(backend.violations, isEmpty, reason: 'contrato do provider violado');
    final sent = backend.requests.first;
    expect(sent['tools'], isA<List>());
    expect(sent['toolChoice'], 'auto');
    expect(
      [
        for (final raw in sent['tools']! as List)
          ((raw as Map)['function']! as Map)['name'],
      ],
      containsAll(<String>['search_quotes', 'list_quote_equipment']),
    );
    expect(result.agentCoreUsed, isTrue);
  });

  test('TESTE REAL 1 (fio + Drift) — orçamentos reais na resposta', () async {
    final result = await surface.pipeline.process(
      'Me mostre os 5 últimos orçamentos.',
    );

    expect(backend.violations, isEmpty);
    // 1. O Agent Core possui o turno.
    expect(result.agentCoreUsed, isTrue);
    expect(result.toolId, isNotEmpty);
    // 2. O resultado da tool VOLTOU ao modelo (segunda requisição, com a
    //    mensagem de tool exigida pelo provider).
    expect(backend.requests, hasLength(2));
    expect(
      (backend.requests.last['messages']! as List)
          .map((raw) => (raw as Map)['role']),
      contains('tool'),
    );
    // 3. A resposta traz número e cliente reais, lidos do SQLite.
    for (final number in seed.numbers) {
      expect(result.replyText, contains(number));
    }
    expect(result.replyText, contains('Maria Silva'));
    expect(result.replyText, contains('João Batista'));
    // 4. A evidência de fronteira confirma que o canal de tools veio inteiro.
    expect(result.diagnostics, contains('toolChannel:present'));
  });

  test('proxy ANTIGO é diagnosticado, não vira chatbox silencioso', () async {
    // Sem o diagnóstico, este cenário era indistinguível de "o modelo não quis
    // chamar ferramenta": o turno caía no legado e o usuário via um texto
    // genérico. A causa precisa ficar nomeada.
    backend.staleProxy = true;

    final result = await surface.pipeline.process(
      'Me mostre os 5 últimos orçamentos.',
    );

    // O turno não é do cérebro (o canal não existe) — e isso é visível.
    expect(result.agentCoreUsed, isFalse);
    final outcome = surface.pipeline.lastAgentOutcome;
    expect(outcome, isNotNull);
    expect(
      outcome!.diagnostics,
      contains('toolChannel:ABSENT'),
      reason: 'a bancada precisa denunciar o proxy sem tool calling',
    );
    expect(outcome.calledTools, isEmpty);
  });

  test('TESTE REAL 2 (fio + Drift) — equipamentos do orçamento', () async {
    final result = await surface.pipeline.process(
      'Quais equipamentos estão no orçamento ${seed.focusNumber}?',
    );

    expect(backend.violations, isEmpty);
    expect(result.agentCoreUsed, isTrue);
    expect(result.toolId, 'list_quote_equipment');
    // O item comercial real do orçamento (`quote_line_items`) — não a alocação
    // física de estoque, que é vazia nos orçamentos reais.
    expect(result.replyText, contains(seed.focusItemNames.first));
    expect(result.replyText, isNot(contains('Caixa de Som JBL')));
  });

  test('TESTE REAL 3 (fio + Drift) — "nele" resolve pelo contexto', () async {
    final first = await surface.pipeline.process(
      'Qual é o orçamento do casamento de sábado?',
    );
    expect(first.agentCoreUsed, isTrue);
    expect(first.replyText, contains(seed.focusNumber));

    final second = await surface.pipeline.process('Quais equipamentos estão nele?');

    expect(backend.violations, isEmpty);
    expect(second.agentCoreUsed, isTrue);
    expect(second.toolId, 'list_quote_equipment');
    expect(
      second.replyText,
      contains(seed.focusNumber),
      reason: 'o número do orçamento veio do contexto do turno anterior',
    );
    expect(second.replyText, contains(seed.focusItemNames.first));
  });
}
