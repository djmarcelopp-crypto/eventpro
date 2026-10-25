// HOMOLOGAÇÃO — DJ PRO AI com o MODELO REAL no comando (FASE 4D).
//
// Esta é a validação que a suíte comum não cobre: aqui **não** existe reasoner
// roteirizado. O cérebro é o `DeepSeekAgentReasoner` de produção, falando com a
// Edge Function `djproai-model`, escolhendo as ferramentas sozinho; as tools são
// as de produção e os repositories são Drift/SQLite reais (banco em memória,
// criado e populado dentro do teste).
//
// Fluxo exercitado ponta a ponta:
//
//   MENSAGEM → PlayLocalPipeline → AgentCoreConversation → AgentCoreEngine
//            → modelo real → tool call → executor → DriftQuoteRepository
//            → SQLite → tool result → modelo → resposta com dado real
//
// Sem secrets no repositório: o teste é PULADO por padrão. Para rodar de
// verdade, a partir da raiz do projeto:
//
//   flutter test test/homologation/dj_pro_ai_agent_core_real_model_test.dart \
//     --dart-define-from-file=env.beta.json -r expanded
//
// `env.beta.json` está no `.gitignore` (build de homologação local) e NUNCA é
// commitado nem empacotado no artefato distribuível.
//
// DIAGNÓSTICO (FASE 4D) — quando o modelo real não escolhe uma ferramenta, o
// teste não pode apenas falhar: ele precisa dizer ONDE a chamada se perdeu.
// Por isso cada teste imprime a evidência da fronteira:
//
//   * TESTE REAL 0 prova o canal isolado (modelo + tools, sem pipeline);
//   * os testes 1–3 provam o ciclo completo sobre Drift real;
//   * a evidência fica também em
//     `build/homologation_djproai_evidence.txt`, para inspeção depois.
//
// O `toolChannel` é o discriminador decisivo:
//   - `present`      → o backend devolveu `toolCalls`; se o modelo não chamou,
//                      a decisão foi dele (prompt/descrição de tool).
//   - `ABSENT`       → o backend não devolve tool calls: o proxy publicado está
//                      desatualizado (a fonte em `supabase/functions/djproai-model`
//                      já repassa tools; falta o deploy).
//
// Quando `toolChannel:ABSENT` aparecer, o proxy publicado está antes da FASE 1.
// Como republicar (a fonte no repositório já está correta e testada):
//
//   supabase functions deploy djproai-model      # projeto já linkado (wgexp…)
//
// e confirmar os secrets do servidor:
//
//   supabase secrets set DEEPSEEK_API_KEY=<chave-server-side>
//   supabase secrets set DJPROAI_SECRET=<app-shared-secret>
//
// Nada de secret é impresso, gravado ou commitado por este teste.
import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/features/assistant/domain/agent_core/agent_core.dart';
import 'package:eventpro/features/assistant/domain/model_provider/assistant_model.dart';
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

const String _endpoint = String.fromEnvironment('DJPROAI_ENDPOINT');
const String _secret = String.fromEnvironment('DJPROAI_SECRET');

/// `--dart-define-from-file=env.beta.json` presente?
final bool _configured =
    _endpoint.trim().isNotEmpty && _secret.trim().isNotEmpty;

const String _skipReason =
    'homologação: rode com --dart-define-from-file=env.beta.json';

final DateTime _clock = DateTime(2026, 10, 5, 9);

/// Evidência acumulada da execução real (sem nenhum segredo), gravada em
/// `build/homologation_djproai_evidence.txt` no fim da suíte.
final List<String> _evidence = [];

void _record(String line) {
  _evidence.add(line);
  printOnFailure(line);
}

/// Cliente HTTP que registra o que **sai no fio** — sem tocar no header de
/// autorização. É a prova do request real: modelo, `tool_choice`, quantidade e
/// nomes das ferramentas, papéis das mensagens e o status/forma da resposta.
/// Só metadados: nenhum token, chave ou corpo inteiro é registrado.
class _RecordingHttpClient extends http.BaseClient {
  _RecordingHttpClient(this._inner);

  final http.Client _inner;
  final List<String> log = [];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final sent = <String>[];
    if (request is http.Request) {
      try {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        final messages = body['messages'];
        final tools = body['tools'];
        sent
          ..add('model:${body['model']}')
          ..add('toolChoice:${body['toolChoice'] ?? '(AUSENTE)'}')
          ..add('messages:${messages is List ? messages.length : 0}')
          ..add(
            'roles:${messages is List ? messages.map((m) => (m as Map)['role']).join(',') : ''}',
          )
          ..add('tools:${tools is List ? tools.length : 0}');
        if (tools is List) {
          sent.add(
            'toolNames:${tools.map((t) => ((t as Map)['function'] as Map?)?['name']).join(',')}',
          );
        }
      } catch (_) {
        sent.add('payload:ilegivel');
      }
    }

    final response = await _inner.send(request);
    final body = await response.stream.bytesToString();
    final received = <String>['http:${response.statusCode}'];
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) {
        received
          ..add('bodyKeys:${decoded.keys.join(',')}')
          ..add(
            'toolCallsField:${decoded.containsKey('toolCalls') ? 'presente' : 'AUSENTE'}',
          );
        final calls = decoded['toolCalls'];
        if (calls is List) {
          received.add('toolCalls:${calls.length}');
          if (calls.isNotEmpty) {
            received.add(
              'calledNames:${calls.map((c) => ((c as Map)['function'] as Map?)?['name']).join(',')}',
            );
          }
        }
        received
          ..add('finishReason:${decoded['finishReason']}')
          ..add('contentLength:${(decoded['content'] as String?)?.length ?? 0}');
        final error = decoded['error'];
        if (error is Map) received.add('errorCode:${error['code']}');
      }
    } catch (_) {
      received.add('body:ilegivel(${body.length} bytes)');
    }

    log
      ..add('--- REQUEST ---')
      ..addAll(sent)
      ..add('--- RESPONSE ---')
      ..addAll(received);

    return http.StreamedResponse(
      Stream.value(utf8.encode(body)),
      response.statusCode,
      headers: response.headers,
      reasonPhrase: response.reasonPhrase,
      request: response.request,
    );
  }
}

/// Reasoner de produção com um gravador na frente: prova **qual** ferramenta o
/// modelo real escolheu e o que a fronteira respondeu, sem alterar nenhuma
/// decisão dele.
class _RecordingReasoner implements AgentReasoner {
  _RecordingReasoner(this._inner);

  final AgentReasoner _inner;

  /// Nomes das ferramentas que o modelo pediu, na ordem, ao longo de todo o
  /// teste.
  final List<String> toolNames = [];

  /// `tool_calls` (o modelo escolheu uma ferramenta), `texto` (respondeu em
  /// prosa) ou `erro:<código>` — a sequência de decisões do turno.
  final List<String> decisions = [];

  /// FASE 4D — o que o modelo RESPONDEU em cada chamada que não foi tool call.
  /// Sem isto, "respondeu texto" não diz se ele respondeu a coisa certa (e o
  /// roteamento descartou) ou se ficou sem saber o que dizer.
  final List<String> texts = [];

  /// O que o modelo VIU na última chamada: se o system prompt trazia a seção de
  /// registros recentes e o trecho dela. É o insumo da pergunta analítica.
  String lastPromptContext = '';

  /// FASE 4D — marcas de turno. Contadores acumulados enganam: uma asserção
  /// "o modelo escolheu uma tool" passava por causa do turno ANTERIOR. Cada
  /// turno começa com [startTurn] e as asserções leem `turnToolNames` /
  /// `turnDecisions`.
  int _toolMark = 0;
  int _decisionMark = 0;

  /// Fecha o turno anterior e começa a contar do zero para o próximo.
  void startTurn() {
    _toolMark = toolNames.length;
    _decisionMark = decisions.length;
  }

  /// Ferramentas escolhidas pelo modelo **neste** turno.
  List<String> get turnToolNames =>
      toolNames.sublist(_toolMark.clamp(0, toolNames.length));

  /// Decisões do modelo **neste** turno.
  List<String> get turnDecisions =>
      decisions.sublist(_decisionMark.clamp(0, decisions.length));

  /// FASE 4D — registros que a sessão já tinha observado quando o ÚLTIMO turno
  /// começou. É a prova de que a resposta analítica podia usar dados reais.
  int observationsBeforeLastTurn = 0;

  /// Diagnóstico de fronteira da última resposta (`http`, `toolChannel`, …).
  List<String> lastDiagnostics = const [];

  /// Código do último erro de provider, quando houve.
  String? lastErrorCode;
  String? lastErrorDetails;

  /// Requisição enviada, para a evidência (só metadados, nunca segredos).
  List<String> outgoing = const [];

  @override
  Future<AgentReasonerResponse> complete(AgentReasonerRequest request) async {
    outgoing = [
      'messages:${request.messages.length}',
      'roles:${request.messages.map((m) => m.role.name).join(',')}',
      'tools:${request.tools.length}',
      'toolNames:${request.tools.map((t) => t.name).join(',')}',
    ];
    // O que o modelo vê na última chamada é o que decide a pergunta analítica.
    // Registra se a seção de registros recentes chegou ao prompt e qual é o
    // trecho dela — é o insumo real da pergunta de comparação.
    final system = request.messages.isEmpty ? '' : request.messages.first.content;
    final obsIndex = system.indexOf('Registros recentes');
    final observations = obsIndex < 0
        ? '<ausente>'
        : system.substring(obsIndex).split('\nMissão atual').first;
    lastPromptContext =
        'len:${system.length} | '
        'observacoes:${obsIndex < 0 ? 'ausente' : 'presentes'}\n'
        '${observations.length > 1200 ? '${observations.substring(0, 1200)}…' : observations}';

    final response = await _inner.complete(request);
    lastDiagnostics = response.diagnostics;
    if (response.isFailure) {
      lastErrorCode = response.error?.code;
      lastErrorDetails = response.error?.details.join(' ');
      decisions.add('erro:${response.error?.code}');
    } else if (response.hasToolCalls) {
      decisions.add('tool_calls');
      toolNames.addAll(response.toolCalls.map((call) => call.name));
    } else {
      decisions.add('texto');
      final content = response.content.trim();
      texts.add(content.isEmpty ? '<vazio>' : content);
    }
    return response;
  }
}

/// Registra a consulta ao cérebro conversacional legado. Ele NÃO pode responder
/// um turno operacional: se for consultado, o teste falha com essa evidência.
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

/// Dados reais semeados no SQLite em memória.
class _Seed {
  const _Seed({
    required this.numbers,
    required this.focusNumber,
    required this.focusClient,
    required this.focusEvent,
    required this.focusEquipmentNames,
  });

  /// Todos os números atribuídos pelo banco (`ORC-...`).
  final List<String> numbers;

  /// Número do orçamento foco (o mais recente, com itens comerciais reais).
  final String focusNumber;
  final String focusClient;
  final String focusEvent;

  /// Nomes dos itens comerciais do orçamento-foco (`quote_line_items`), que é
  /// a fonte de `list_quote_equipment`.
  final List<String> focusEquipmentNames;
}

/// Superfície operacional de produção: pipeline + Agent Core + tools reais sobre
/// repositories Drift reais. Só o banco é em memória (isolamento do teste).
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
      clock: () => _clock,
    );
  }

  final AppDatabase database;

  /// O modelo REAL — nunca o `DeterministicAgentReasoner`.
  late final _RecordingHttpClient wire = _RecordingHttpClient(http.Client());

  late final _RecordingReasoner brain = _RecordingReasoner(
    DeepSeekAgentReasoner(
      client: wire,
      endpointUrl: _endpoint,
      timeout: const Duration(seconds: 90),
    ),
  );

  final _LegacyModelPort legacy = _LegacyModelPort();

  late final List<AgentTool> tools;
  late final AgentCoreEngine engine;
  late final AgentCoreConversation conversation;
  late final PlayLocalPipeline pipeline;

  /// Dump da fronteira do último turno, para a evidência do teste.
  List<String> boundary(String label) => [
    '--- $label ---',
    'request: ${brain.outgoing.join(' | ')}',
    'decisions: ${brain.decisions.join(' -> ')}',
    'toolsEscolhidas: ${brain.toolNames}',
    'diagnostics: ${brain.lastDiagnostics}',
    if (brain.texts.isNotEmpty) 'textosDoModelo: ${brain.texts}',
    if (brain.lastPromptContext.isNotEmpty)
      'contextoDoPrompt:\n${brain.lastPromptContext}',
    if (brain.lastErrorCode != null) 'erro: ${brain.lastErrorCode}',
    if (brain.lastErrorDetails != null) 'detalhes: ${brain.lastErrorDetails}',
    'legacyModelCalls: ${legacy.calls}',
    ...wire.log,
  ];
}

Quote _draftQuote({
  required String id,
  required String client,
  required String event,
  required DateTime eventDate,
  required DateTime createdAt,
  required int totalCents,
  List<QuoteLineItem>? items,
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
  // Os itens do orçamento vivem em `quote_line_items` — é isso que a tela de
  // detalhe mostra e é a fonte real de `list_quote_equipment`. O seed padrão
  // (uma linha genérica) serve aos turnos de listagem/valor; o orçamento-foco
  // recebe itens com os nomes reais dos equipamentos para o turno de
  // equipamentos. Sem isto, o seed plantava apenas `quote_equipment` (alocação
  // física, sempre vazia em dados reais) e a asserção não tinha como passar.
  items:
      items ??
      [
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

/// Semeia o banco com orçamentos, categorias, equipamentos e linhas planejadas.
Future<_Seed> _seed(AppDatabase database) async {
  final quotes = DriftQuoteRepository(database);
  final quoteEquipment = DriftQuoteEquipmentRepository(database);
  final equipment = DriftEquipmentRepository(database);

  await DriftEquipmentCategoryRepository(database).insert(
    EquipmentCategory(
      id: 'cat-som',
      name: 'Som',
      createdAt: _clock,
      updatedAt: _clock,
    ),
  );

  const focusEquipmentNames = ['Caixa de Som JBL', 'Refletor LED 300W'];
  await equipment.insert(
    Equipment(
      id: 'eq-jbl',
      name: focusEquipmentNames.first,
      categoryId: 'cat-som',
      totalQuantity: 4,
      status: EquipmentStatus.available,
      createdAt: _clock,
      updatedAt: _clock,
    ),
  );
  await equipment.insert(
    Equipment(
      id: 'eq-led',
      name: focusEquipmentNames.last,
      categoryId: 'cat-som',
      totalQuantity: 8,
      status: EquipmentStatus.available,
      createdAt: _clock,
      updatedAt: _clock,
    ),
  );

  final oldest = await quotes.insert(
    _draftQuote(
      id: 'quote-oldest',
      client: 'Maria Silva',
      event: 'Formatura UFMS',
      eventDate: DateTime(2026, 11, 20),
      createdAt: DateTime(2026, 9, 28, 10),
      totalCents: 180000,
    ),
  );
  final middle = await quotes.insert(
    _draftQuote(
      id: 'quote-middle',
      client: 'Carlos Pereira',
      event: 'Aniversário 15 anos',
      eventDate: DateTime(2026, 11, 7),
      createdAt: DateTime(2026, 10, 1, 10),
      totalCents: 320000,
    ),
  );
  final focus = await quotes.insert(
    _draftQuote(
      id: 'quote-focus',
      client: 'João Batista',
      event: 'Casamento de Sábado',
      eventDate: DateTime(2026, 10, 10),
      createdAt: DateTime(2026, 10, 4, 10),
      totalCents: 450000,
      // Itens comerciais com os nomes reais dos equipamentos: é o que a tool
      // devolve e o que o turno de equipamentos precisa citar. O total segue
      // 450000 (o maior da base), preservando o turno analítico de valor.
      items: [
        QuoteLineItem(
          catalogItemId: 'item-focus-jbl',
          name: focusEquipmentNames.first,
          unit: 'Unidade',
          quantity: 2,
          unitPriceCents: 150000,
          lineTotalCents: 300000,
        ),
        QuoteLineItem(
          catalogItemId: 'item-focus-led',
          name: focusEquipmentNames.last,
          unit: 'Unidade',
          quantity: 6,
          unitPriceCents: 25000,
          lineTotalCents: 150000,
        ),
      ],
    ),
  );

  // Alocação física de estoque do orçamento-foco. Em dados reais esta tabela
  // fica vazia (o banco de produção tem 0 linhas em `quote_equipment`); aqui
  // ela é mantida de propósito como guarda: a tool deve responder pelos itens
  // comerciais acima SEM duplicar nem sobrepor estas linhas.
  await quoteEquipment.insert(
    QuoteEquipment(
      id: 'qe-jbl',
      quoteId: focus.id,
      equipmentId: 'eq-jbl',
      quantity: 2,
      createdAt: _clock,
      updatedAt: _clock,
    ),
  );
  await quoteEquipment.insert(
    QuoteEquipment(
      id: 'qe-led',
      quoteId: focus.id,
      equipmentId: 'eq-led',
      quantity: 6,
      createdAt: _clock,
      updatedAt: _clock,
    ),
  );

  return _Seed(
    numbers: [oldest.number, middle.number, focus.number],
    focusNumber: focus.number,
    focusClient: 'João Batista',
    focusEvent: 'Casamento de Sábado',
    focusEquipmentNames: focusEquipmentNames,
  );
}

/// FASE 4D — uma camada do pré-voo: DNS → TCP → TLS → HTTP.
class _PreflightLayer {
  const _PreflightLayer(this.name, this.ok, this.detail);

  final String name;
  final bool ok;
  final String detail;
}

/// Percorre a cadeia camada por camada e PARA na primeira que falhar, guardando
/// o erro original. É o que separa de uma vez: máquina sem rede, DNS que não
/// resolve, conexão recusada, TLS recusado, HTTP 5xx ou função inexistente.
///
/// A última camada faz uma requisição **sem bearer** — de propósito: provar que
/// a função responde (401 esperado) não consome token nenhum.
Future<List<_PreflightLayer>> _preflight(Uri uri) async {
  final layers = <_PreflightLayer>[];

  try {
    final addresses = await InternetAddress.lookup(uri.host);
    layers.add(
      _PreflightLayer(
        'dns',
        addresses.isNotEmpty,
        addresses.map((address) => address.address).join(', '),
      ),
    );
  } on SocketException catch (error) {
    final os = error.osError;
    layers.add(
      _PreflightLayer(
        'dns',
        false,
        '${error.message}'
        '${os == null ? '' : ' (osError ${os.errorCode}: ${os.message})'}'
        ' — o nome "${uri.host}" não existe em DNS',
      ),
    );
    return layers;
  }

  try {
    final socket = await Socket.connect(
      uri.host,
      uri.port,
      timeout: const Duration(seconds: 10),
    );
    socket.destroy();
    layers.add(const _PreflightLayer('tcp', true, 'porta aberta'));
  } on SocketException catch (error) {
    layers.add(_PreflightLayer('tcp', false, '${error.message} ${uri.port}'));
    return layers;
  }

  try {
    final secure = await SecureSocket.connect(
      uri.host,
      uri.port,
      timeout: const Duration(seconds: 15),
    );
    secure.destroy();
    layers.add(const _PreflightLayer('tls', true, 'handshake ok'));
  } on HandshakeException catch (error) {
    layers.add(_PreflightLayer('tls', false, error.message));
    return layers;
  } on SocketException catch (error) {
    layers.add(_PreflightLayer('tls', false, error.message));
    return layers;
  }

  try {
    final response = await http
        .post(
          uri,
          headers: const {'Content-Type': 'application/json'},
          body: jsonEncode({
            'messages': [
              {'role': 'user', 'content': 'ping'},
            ],
          }),
        )
        .timeout(const Duration(seconds: 20));
    String? backendCode;
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map && decoded['error'] is Map) {
        backendCode = (decoded['error'] as Map)['code'] as String?;
      }
    } catch (_) {
      backendCode = null;
    }
    layers.add(
      _PreflightLayer(
        'http',
        // 200/401/403 provam que a função existe e respondeu. 404/5xx ou corpo
        // desconhecido são anomalia real da função.
        200 <= response.statusCode && response.statusCode < 500,
        'status ${response.statusCode}'
        '${backendCode == null ? '' : ' · backendCode=$backendCode'}'
        '${response.statusCode == 401 ? ' (bearer ausente de propósito)' : ''}',
      ),
    );
  } catch (error) {
    layers.add(_PreflightLayer('http', false, error.toString()));
  }
  return layers;
}

/// Camadas do pré-voo do grupo corrente, preenchidas no `setUpAll`.
List<_PreflightLayer> _chain = const [];

/// Aborta o teste com a camada exata que falhou, antes de qualquer chamada ao
/// modelo. Sem isto, uma cadeia morta produz quatro falhas genéricas.
void _requireReachable() {
  final blocked = _chain.where((layer) => !layer.ok).toList();
  if (blocked.isEmpty) return;
  final first = blocked.first;
  fail(
    'cadeia inalcançável — camada "${first.name}": ${first.detail}\n'
    'camadas verificadas: ${_chain.map((l) => '${l.name}=${l.ok ? 'OK' : 'FALHA'}').join(' → ')}',
  );
}

void main() {
  tearDownAll(() {
    // Uma execução PULADA (sem env.beta.json — por exemplo a suíte completa
    // rodando `test/`) não pode destruir a evidência da última homologação real.
    // Sem esta guarda, o arquivo era sobrescrito com "endpoint configurado: NÃO"
    // e a evidência boa se perdia.
    if (!_configured) return;
    final file = File('build/homologation_djproai_evidence.txt');
    file.parent.createSync(recursive: true);
    file.writeAsStringSync(
      'HOMOLOGAÇÃO DJ PRO AI — evidência da fronteira\n'
      'gerado em: ${DateTime.now().toUtc().toIso8601String()}\n'
      'endpoint: ${Uri.parse(_endpoint).host}\n'
      'credencial configurada: SIM\n\n'
      '${_evidence.join('\n')}\n',
    );
  });

  group(
    'HOMOLOGAÇÃO — DJ PRO AI (modelo real) sobre Drift real',
    () {
      late AppDatabase database;
      late _Surface surface;
      late _Seed seed;

      setUp(() async {
        database = AppDatabase(NativeDatabase.memory());
        surface = _Surface(database);
        seed = await _seed(database);
      });

      tearDown(() async {
        await database.close();
      });

      setUpAll(() async {
        _chain = await _preflight(Uri.parse(_endpoint));
        _record('');
        _record('=== PRÉ-VOO DA CADEIA ===');
        for (final layer in _chain) {
          _record(
            'camada ${layer.name}: ${layer.ok ? 'OK' : 'FALHA'} — ${layer.detail}',
          );
        }
        _record('=== FIM DO PRÉ-VOO ===');
      });

      // ------------------------------------------------------------------ PRÉ-VOO
      test('PRÉ-VOO — a cadeia Agent Core → Edge Function → DeepSeek responde?',
          () async {
        for (final layer in _chain) {
          _record(
            'camada ${layer.name}: ${layer.ok ? 'OK' : 'FALHA'} — ${layer.detail}',
          );
        }
        _requireReachable();
      });

      // ------------------------------------------------------------------ REAL 0
      //
      // A fronteira isolada: SEM pipeline, SEM router, SEM tool executor. Só
      // modelo real + as tools de produção. Este é o teste que responde "o
      // modelo escolhe uma ferramenta?" sem nenhuma outra variável.
      test('TESTE REAL 0 — o modelo real escolhe uma ferramenta (fronteira isolada)',
          () async {
        _requireReachable();
        final response = await surface.brain.complete(
          AgentReasonerRequest(
            messages: [
              AgentMessage.system(
                'Você é o agente operacional do OPPER PRO (DJ PRO AI). Sempre que '
                'o pedido exigir dados do ERP, sua PRIMEIRA resposta deve ser a '
                'chamada da ferramenta de leitura adequada.',
              ),
              AgentMessage.user('Liste os 5 últimos orçamentos.'),
            ],
            tools: surface.tools,
          ),
        );

        for (final line in surface.boundary('TESTE REAL 0 — fronteira')) {
          _record(line);
        }

        expect(
          response.isFailure,
          isFalse,
          reason: 'a fronteira devolveu erro: '
              '${response.error?.code} ${response.error?.details}',
        );
        expect(
          response.diagnostics,
          contains('toolChannel:present'),
          reason: 'o backend publicado não devolve tool calls '
              '(proxy desatualizado) — diagnostics: ${response.diagnostics}',
        );
        expect(
          response.hasToolCalls,
          isTrue,
          reason: 'o modelo respondeu sem chamar ferramenta; '
              'finish=${response.finishReason} '
              'conteúdo="${response.content}"',
        );
        expect(
          response.toolCalls.map((call) => call.name),
          anyElement(contains('quote')),
          reason: 'a ferramenta escolhida deveria ser de orçamento: '
              '${response.toolCalls.map((call) => call.name).toList()}',
        );
      });

      // ---------------------------------------------------------------- REAL 1
      test('TESTE REAL 1 — "Me mostre os 5 últimos orçamentos."', () async {
        _requireReachable();
        surface.brain.startTurn();
        final result = await surface.pipeline.process(
          'Me mostre os 5 últimos orçamentos.',
        );

        for (final line in surface.boundary('TESTE REAL 1 — pipeline completo')) {
          _record(line);
        }
        _record('resposta: ${result.replyText}');

        // 1. O turno pertence ao Agent Core (não ao chatbox legado).
        expect(
          result.agentCoreUsed,
          isTrue,
          reason: 'o turno operacional caiu no caminho legado '
              '(diagnostics: ${result.diagnostics})',
        );
        // 2. O caminho conversacional legado não foi consultado nem uma vez.
        expect(
          surface.legacy.calls,
          0,
          reason: 'o chatbox legado respondeu o turno operacional',
        );
        // 3. O MODELO REAL escolheu uma ferramenta de leitura de orçamentos.
        expect(
          surface.brain.turnToolNames,
          anyElement(
            anyOf(
              'search_quotes',
              'get_quote',
              'find_quote',
              'list_quote_equipment',
            ),
          ),
          reason: 'o modelo precisa escolher a tool, não responder conversando; '
              'decisões: ${surface.brain.turnDecisions}',
        );
        // 4. A resposta traz número real, vindo do SQLite.
        final matched = seed.numbers
            .where((number) => result.replyText.contains(number))
            .toList();
        expect(
          matched,
          isNotEmpty,
          reason: 'a resposta precisa citar orçamento real do banco '
              '(${seed.numbers.join(', ')})',
        );
        // 5. Cliente real também aparece (campo pedido pela pergunta).
        expect(result.replyText, contains('Maria Silva'));
      });

      // ---------------------------------------------------------------- REAL 2
      //
      // Pergunta ANALÍTICA sobre registros já listados. É o cenário que expôs a
      // segunda camada: o valor do orçamento existia no registro, mas a
      // ferramenta não dizia que o devolvia — então o modelo respondia em prosa
      // e o turno morria no chatbox.
      test('TESTE REAL 2 — "Qual desses orçamentos tem o maior valor?"',
          () async {
        _requireReachable();
        surface.brain.startTurn();
        final listing = await surface.pipeline.process(
          'Me mostre os 5 últimos orçamentos.',
        );
        _record('turno 1 (listagem) resposta: ${listing.replyText}');
        _record('turno 1 tools: ${surface.brain.turnToolNames}');
        _record(
          'sessao apos turno 1: ${surface.conversation.session.toDeterministicMap()}',
        );

        surface.brain.startTurn();
        // Estado real da sessão no início do turno analítico.
        surface.brain.observationsBeforeLastTurn =
            surface.conversation.session.recentObservations.length;
        final result = await surface.pipeline.process(
          'Qual desses orçamentos tem o maior valor?',
        );

        for (final line in surface.boundary('TESTE REAL 2 — pergunta analítica')) {
          _record(line);
        }
        _record('turno 2 resposta: ${result.replyText}');

        // 1. O turno é do cérebro, não do chatbox legado. Era exatamente isto
        //    que falhava: o modelo acertava em prosa e o roteamento descartava.
        expect(result.agentCoreUsed, isTrue);
        expect(surface.legacy.calls, 0);

        // 2. O modelo tinha os valores reais disponíveis: o turno anterior leu
        //    o banco e a sessão guardou os registros observados. Sem isto, uma
        //    resposta certa seria sorte, não uso de dados.
        expect(
          surface.brain.observationsBeforeLastTurn,
          greaterThan(0),
          reason: 'a sessão precisa carregar os registros lidos no turno 1',
        );

        // 3. O vencedor é o orçamento de MAIOR valor REAL do banco (semeados:
        //    180000, 320000 e 450000 — o foco é o maior).
        expect(
          result.replyText,
          contains(seed.focusNumber),
          reason: 'o número do orçamento de maior valor precisa ser citado',
        );

        // 4. Os valores vêm do banco, em qualquer das formas expostas:
        //    `totalCents` cru ou `totalBRL` já formatado.
        expect(
          result.replyText.contains('4.500,00') ||
              result.replyText.contains('450000'),
          isTrue,
          reason: 'a resposta precisa citar o valor real do vencedor '
              '(R\$ 4.500,00)',
        );

        // 5. Nenhum valor inventado: valores que não existem no banco não podem
        //    aparecer como se fossem os maiores.
        expect(
          result.replyText.contains('R\$ 0,00'),
          isFalse,
          reason: 'a resposta não pode inventar valores',
        );

        // 6. O evento/cliente do vencedor, quando disponível.
        expect(
          result.replyText.contains('Casamento') ||
              result.replyText.contains('João'),
          isTrue,
          reason: 'evento ou cliente do orçamento vencedor deve aparecer',
        );

        // 7. Evidência da decisão: se houve nova consulta, ela é uma leitura de
        //    orçamento; se não houve, a resposta veio dos registros observados.
        _record('turno 2 tools: ${surface.brain.turnToolNames}');
        _record('turno 2 decisoes: ${surface.brain.turnDecisions}');
      });

      // ---------------------------------------------- equipamentos (extra)
      test('TESTE EXTRA — "Quais equipamentos estão no orçamento X?"', () async {
        _requireReachable();
        surface.brain.startTurn();
        final result = await surface.pipeline.process(
          'Quais equipamentos estão no orçamento ${seed.focusNumber}?',
        );

        for (final line in surface.boundary('TESTE EXTRA — pipeline completo')) {
          _record(line);
        }
        _record('resposta: ${result.replyText}');

        expect(result.agentCoreUsed, isTrue);
        expect(surface.legacy.calls, 0);
        expect(
          surface.brain.turnToolNames,
          contains('list_quote_equipment'),
          reason: 'a tool de equipamentos do orçamento precisa ser escolhida; '
              'decisões: ${surface.brain.turnDecisions}',
        );
        // Dados reais dos itens comerciais do orçamento, resolvidos no SQLite.
        expect(
          result.replyText,
          contains(seed.focusEquipmentNames.first),
          reason: 'a resposta precisa citar o item comercial real do orçamento; '
              'resposta: ${result.replyText}',
        );
        expect(
          result.replyText,
          contains(seed.focusEquipmentNames.last),
          reason: 'a resposta precisa citar o segundo item comercial real; '
              'resposta: ${result.replyText}',
        );
        // A alocação física não pode virar resposta: a tool responde pelos
        // itens comerciais, não pela tabela `quote_equipment` (vazia em dados
        // reais). O guarda é por FRASE de vazio — "nenhum" isolado é legítimo
        // ("nenhum dos itens é pacote") e não pode reprovar uma resposta certa.
        final lowered = result.replyText.toLowerCase();
        for (final emptyClaim in const [
          'não há itens',
          'nao ha itens',
          'nenhum item',
          'sem itens',
          'não possui itens',
          'nao possui itens',
          'não tem itens',
          'nao tem itens',
          'não consta nenhum',
        ]) {
          expect(
            lowered.contains(emptyClaim),
            isFalse,
            reason: 'a resposta não pode dizer que o orçamento não tem itens '
                '("$emptyClaim"); resposta: ${result.replyText}',
          );
        }
      });

      // ---------------------------------------------------------------- REAL 3
      test('TESTE REAL 3 — "E quem é o cliente?" resolve pelo contexto',
          () async {
        _requireReachable();
        surface.brain.startTurn();
        final first = await surface.pipeline.process(
          'Quais equipamentos estão no orçamento ${seed.focusNumber}?',
        );
        _record('turno 1 resposta: ${first.replyText}');
        _record(
          'sessao apos turno 1: ${surface.conversation.session.toDeterministicMap()}',
        );

        surface.brain.startTurn();
        final second = await surface.pipeline.process('E quem é o cliente?');

        for (final line in surface.boundary('TESTE REAL 3 — pipeline completo')) {
          _record(line);
        }
        _record('turno 2 resposta: ${second.replyText}');
        _record('turno 2 tools: ${surface.brain.turnToolNames}');
        _record('turno 2 decisoes: ${surface.brain.turnDecisions}');

        expect(second.agentCoreUsed, isTrue);
        expect(surface.legacy.calls, 0);
        expect(
          second.replyText,
          contains('João'),
          reason: 'o cliente do orçamento em contexto precisa ser respondido '
              'sem o usuário repetir o número',
        );
      });
    },
    skip: _configured ? null : _skipReason,
  );
}
