import 'dart:convert';

import 'package:eventpro/features/assistant/domain/agent_core/agent_core.dart';
import 'package:eventpro/features/assistant/domain/model_provider/assistant_model.dart';
import 'package:eventpro/features/assistant/domain/model_provider/assistant_model_provider_port.dart';
import 'package:eventpro/features/assistant/domain/play_module_query/play_module_query.dart';
import 'package:eventpro/features/assistant/domain/play_query_planner/play_query_planner.dart';
import 'package:eventpro/features/assistant/domain/tool_registry/play_tool_registry.dart';
import 'package:eventpro/features/assistant/presentation/play/play_local_pipeline.dart';
import 'package:eventpro/features/assistant/services/agent_core/agent_core_gateway.dart';
import 'package:eventpro/features/assistant/services/agent_core/agent_core_routing_policy.dart';
import 'package:eventpro/features/assistant/services/agent_core/agent_tool_router.dart';
import 'package:eventpro/features/assistant/services/agent_core/erp_module_agent_tools.dart';
import 'package:eventpro/features/assistant/services/agent_core/module_read_agent_tool.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:eventpro/features/assistant/services/local_assistant_read_gateway.dart';
import 'package:eventpro/features/assistant/services/local_play_model_orchestrator.dart';
import 'package:eventpro/features/assistant/services/local_play_module_query_service.dart';
import 'package:eventpro/features/equipment/models/equipment.dart';
import 'package:eventpro/features/equipment/models/equipment_status.dart';
import 'package:eventpro/features/equipment/models/quote_equipment.dart';
import 'package:eventpro/features/quotes/assistant/quote_assistant_read_adapter.dart';
import 'package:eventpro/features/quotes/models/quote.dart';
import 'package:eventpro/features/quotes/models/quote_client_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_client_type.dart';
import 'package:eventpro/features/quotes/models/quote_event_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_status.dart';
import 'package:eventpro/features/quotes/models/quote_status_history_entry.dart';
import 'package:eventpro/features/quotes/utils/quote_query_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import '../../equipment/fakes/fake_equipment_repository.dart';
import '../../equipment/fakes/fake_quote_equipment_repository.dart';
import '../../quotes/fakes/fake_quote_repository.dart';

final _clock = DateTime(2026, 10, 5, 12);
final _saturday = DateTime(2026, 10, 10);

Quote _quote({
  String id = 'q1',
  String number = 'ORC-2026-0005',
  String client = 'João',
  String event = 'Casamento João',
  DateTime? date,
}) => Quote(
  id: id,
  number: number,
  status: QuoteStatus.draft,
  clientSnapshot: QuoteClientSnapshot(
    sourceClientId: 'client-1',
    type: QuoteClientType.individual,
    displayName: client,
  ),
  eventSnapshot: QuoteEventSnapshot(name: event, date: date ?? _saturday),
  items: const [],
  subtotalCents: 0,
  discountCents: 0,
  freightCents: 0,
  totalCents: 250000,
  statusHistory: [
    QuoteStatusHistoryEntry(
      previousStatus: null,
      newStatus: QuoteStatus.draft,
      changedAt: _clock,
    ),
  ],
  createdAt: _clock,
  updatedAt: _clock,
);

Equipment _equipment(String id, String name, int total) => Equipment(
  id: id,
  name: name,
  categoryId: 'cat',
  totalQuantity: total,
  status: EquipmentStatus.available,
  createdAt: _clock,
  updatedAt: _clock,
);

QuoteEquipment _line(String id, String quoteId, String equipmentId, int qty) =>
    QuoteEquipment(
      id: id,
      quoteId: quoteId,
      equipmentId: equipmentId,
      quantity: qty,
      createdAt: _clock,
      updatedAt: _clock,
    );

/// The last tool observation of the current turn, decoded, or null when the
/// reasoner is being asked for the first decision of the turn.
Map<String, Object?>? _lastToolData(AgentReasonerRequest request) {
  for (var i = request.messages.length - 1; i >= 0; i--) {
    final message = request.messages[i];
    if (!message.role.isTool) continue;
    try {
      final decoded = jsonDecode(message.content);
      if (decoded is Map) {
        final inner = decoded['data'];
        return inner is Map
            ? inner.cast<String, Object?>()
            : decoded.cast<String, Object?>();
      }
    } catch (_) {
      // Ignore a malformed payload; the test reasoner sees null.
    }
    return null;
  }
  return null;
}

typedef _Decide =
    AgentReasonerResponse Function(
      String userText,
      Map<String, Object?>? toolData,
      String systemPrompt,
    );

/// Stands in for the real model: it decides **from the conversation state** and,
/// once a tool result comes back, phrases the answer from the payload — the two
/// decisions [DeepSeekAgentReasoner] makes. Used so the routing, the loop, the
/// executor and the result feedback can be asserted without a network call.
class _FakeModelReasoner implements AgentReasoner {
  _FakeModelReasoner(this._decide);

  final _Decide _decide;

  /// Every call the loop made, so the tests can prove the tool result reached
  /// the reasoner again (Teste C).
  final List<AgentReasonerRequest> calls = [];

  @override
  Future<AgentReasonerResponse> complete(AgentReasonerRequest request) async {
    calls.add(request);
    final system = request.messages.isEmpty
        ? ''
        : request.messages.first.content;
    return _decide(request.lastUserText, _lastToolData(request), system);
  }
}

/// Records whether the legacy model path was reached at all (it must not be,
/// once the brain owns an operational turn) — Teste A.
class _RecordingModelPort implements AssistantModelProviderPort {
  int calls = 0;

  @override
  Future<AssistantModelResponse> complete(AssistantModelRequest request) async {
    calls++;
    throw http.ClientException('o caminho legado não deveria ser consultado');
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

/// The whole operational surface: MENSAGEM → PlayLocalPipeline (ROUTER) →
/// AgentCoreConversation → AgentCoreEngine → tools reais → repository →
/// resultado → reasoner → resposta.
///
/// Only the model (a scripted stand-in) and the in-memory repositories are
/// faked; the router, the loop, the tools, the module query port and the
/// capability plumbing are the production ones.
class _Surface {
  _Surface({required List<Quote> quotes, List<QuoteEquipment> lines = const [], List<Equipment> equipment = const []}) {
    final quoteRepo = FakeQuoteRepository(initialQuotes: quotes);
    final linesRepo = FakeQuoteEquipmentRepository(initialItems: lines);
    final equipmentRepo = FakeEquipmentRepository(initialEquipment: equipment);

    final modulePort = LocalPlayModuleQueryService(
      gateway: LocalAssistantReadGateway(
        quoteAdapter: QuoteAssistantReadAdapter(
          QuoteQueryService(quoteRepo),
        ),
      ),
    );
    this.modulePort = modulePort;

    final capabilities = AssistantCapabilities.localPlayUi(demoFriendly: true)
        .copyWith(
          canPlayModelContext: true,
          canPlayDiagnosticSurfaces: false,
        );
    this.capabilities = capabilities;

    final toolModules = <String, String>{
      for (final tool in PlayToolRegistry.tools)
        tool.wireName: tool.module.name,
    };

    engine = AgentCoreEngine(
      reasoner: reasoner,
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
        FindQuoteAgentTool(quoteRepo),
        ListQuoteEquipmentAgentTool(quoteRepo, linesRepo, equipmentRepo),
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
        port: modelPort,
        moduleQueryPort: modulePort,
      ),
      clock: () => _clock,
    );
  }

  /// Reads [_decide] at call time, so a test can install the "model" behaviour
  /// after the surface (and its engine) were built.
  late final _FakeModelReasoner reasoner = _FakeModelReasoner(
    (text, data, system) => _decide(text, data, system),
  );
  final _RecordingModelPort modelPort = _RecordingModelPort();

  late final AgentCoreEngine engine;
  late final AgentCoreConversation conversation;
  late final PlayLocalPipeline pipeline;
  late final PlayModuleQueryPort modulePort;
  late final AssistantCapabilities capabilities;

  /// Overridden per test: the "model" behaviour.
  _Decide _decide = (text, data, system) =>
      const AgentReasonerResponse(content: 'sem plano');
}

void main() {
  group('Teste A — roteamento: o Agent Core recebe a leitura', () {
    test(
        '"Liste os últimos orçamentos" é respondido pelo cérebro, não pelo legado',
        () async {
      final s = _Surface(quotes: [_quote()]);
      s._decide = (text, data, system) {
        if (data == null) {
          return const AgentReasonerResponse(
            toolCalls: [
              AgentToolCall(id: 'c1', name: 'search_quotes', arguments: {}),
            ],
          );
        }
        final records = data['records'] as List? ?? const [];
        final numbers = [
          for (final raw in records)
            if (raw is Map) (raw['displayName'] ?? '').toString(),
        ];
        return AgentReasonerResponse(content: 'Orçamentos: ${numbers.join(', ')}');
      };

      final result = await s.pipeline.process('Liste os últimos orçamentos.');

      expect(result.agentCoreUsed, isTrue);
      expect(result.toolId, 'search_quotes');
      // O caminho conversacional legado não foi consultado.
      expect(
        s.modelPort.calls,
        0,
        reason: 'o turno operacional não pode cair no chatbox legado',
      );
      expect(result.replyText, contains('ORC-2026-0005'));
    });
  });

  group('Teste B/C — tool calling + resultado devolvido ao agente', () {
    test('o modelo escolhe search_quotes, a tool executa e o dado real volta', () async {
      final s = _Surface(
        quotes: [
          _quote(number: 'ORC-2026-0001'),
          _quote(id: 'q2', number: 'ORC-2026-0005'),
        ],
      );
      s._decide = (text, data, system) {
        if (data == null) {
          return const AgentReasonerResponse(
            toolCalls: [
              AgentToolCall(
                id: 'c1',
                name: 'search_quotes',
                arguments: {'limit': 5},
              ),
            ],
          );
        }
        final records = data['records'] as List? ?? const [];
        final numbers = [
          for (final raw in records)
            if (raw is Map) (raw['displayName'] ?? '').toString(),
        ];
        return AgentReasonerResponse(
          content: 'Encontrei ${records.length} orçamento(s): '
              '${numbers.join(', ')}.',
        );
      };

      final result = await s.pipeline.process('Me mostre os 5 últimos orçamentos.');

      // B — a tool foi escolhida pelo reasoner e executada contra o repository.
      expect(s.reasoner.calls.first.tools.map((t) => t.name), contains('search_quotes'));
      // C — o resultado voltou ao agente (uma segunda decisão foi pedida).
      expect(s.reasoner.calls.length, greaterThanOrEqualTo(2));
      expect(
        s.reasoner.calls.last.messages.any((m) => m.role.isTool),
        isTrue,
        reason: 'o tool result precisa voltar ao reasoner',
      );
      // O texto final vem do dado real (não de hardcode).
      expect(result.replyText, contains('ORC-2026-0001'));
      expect(result.replyText, contains('ORC-2026-0005'));
    });
  });

  group('Teste D — "evento" como campo, não como intenção', () {
    const input =
        'Liste os 5 últimos orçamentos cadastrados no OPPER PRO, informando '
        'número, cliente, evento e valor.';

    test('a enumeração de campos não vira needsClarification', () {
      final plan = const PlayQueryPlanner().plan(
        PlayQueryPlannerInput(
          sourceText: input,
          intentTypeName: 'unknown',
          capabilities: AssistantCapabilities.localPlayUi(),
        ),
      );

      expect(plan.kind, PlayQueryPlannerKind.query);
      expect(plan.needsClarification, isFalse);
      expect(plan.steps.map((s) => s.module), contains(PlayModule.quote));
    });

    test('"Como está meu evento?" continua pedindo esclarecimento', () {
      final plan = const PlayQueryPlanner().plan(
        PlayQueryPlannerInput(
          sourceText: 'Como está meu evento?',
          intentTypeName: 'unknown',
          capabilities: AssistantCapabilities.localPlayUi(),
        ),
      );

      expect(plan.kind, PlayQueryPlannerKind.needsClarification);
      expect(plan.steps, isEmpty);
    });

    test('o mesmo pedido, ponta a ponta, responde com orçamentos', () async {
      final s = _Surface(quotes: [_quote(number: 'ORC-2026-0005')]);
      s._decide = (text, data, system) {
        if (data == null) {
          return const AgentReasonerResponse(
            toolCalls: [
              AgentToolCall(
                id: 'c1',
                name: 'search_quotes',
                arguments: {'limit': 5},
              ),
            ],
          );
        }
        return const AgentReasonerResponse(
          content: 'ORC-2026-0005 — cliente João — Casamento João — R\$ 2.500,00.',
        );
      };

      final result = await s.pipeline.process(input);

      expect(result.agentCoreUsed, isTrue);
      expect(result.replyText, isNot(contains('Qual evento')));
      expect(result.replyText, contains('ORC-2026-0005'));
    });
  });

  group('Teste E — equipamentos de um orçamento', () {
    test(
        '"Quais equipamentos estão no orçamento ORC-2026-0005?" usa '
        'list_quote_equipment', () async {
      final s = _Surface(
        quotes: [_quote(number: 'ORC-2026-0005')],
        lines: [_line('l1', 'q1', 'eq1', 2)],
        equipment: [_equipment('eq1', 'Caixa de Som', 5)],
      );
      s._decide = (text, data, system) {
        if (data == null) {
          return const AgentReasonerResponse(
            toolCalls: [
              AgentToolCall(
                id: 'c1',
                name: 'list_quote_equipment',
                arguments: {'quoteNumber': 'ORC-2026-0005'},
              ),
            ],
          );
        }
        final items = data['items'] as List? ?? const [];
        final names = [
          for (final raw in items)
            if (raw is Map) (raw['name'] ?? raw['equipmentName'] ?? '').toString(),
        ];
        return AgentReasonerResponse(
          content: 'No orçamento ${data['quoteNumber']} estão: ${names.join(', ')}.',
        );
      };

      final result = await s.pipeline.process(
        'Quais equipamentos estão no orçamento ORC-2026-0005?',
      );

      expect(result.agentCoreUsed, isTrue);
      expect(result.toolId, 'list_quote_equipment');
      expect(result.replyText, contains('Caixa de Som'));
    });
  });

  group('Teste F — memória contextual de curto prazo', () {
    test('"Quais equipamentos estão nele?" resolve o orçamento do turno anterior',
        () async {
      final s = _Surface(
        quotes: [_quote(number: 'ORC-2026-0005', event: 'Casamento João')],
        lines: [_line('l1', 'q1', 'eq1', 2)],
        equipment: [_equipment('eq1', 'Caixa de Som', 5)],
      );
      final quoteNumberPattern = RegExp(r'ORC-\d{4}-\d{4}');

      s._decide = (text, data, system) {
        if (data == null) {
          // Primeira pergunta: localizar o orçamento do casamento.
          if (text.toLowerCase().contains('equipamentos')) {
            // Segunda pergunta: "nele" só pode ser resolvido pelo contexto que
            // o cérebro colocou no prompt (registros recentes da conversa).
            final match = quoteNumberPattern.firstMatch(system);
            if (match == null) {
              return const AgentReasonerResponse(
                content: 'Não sei a qual orçamento você se refere.',
              );
            }
            return AgentReasonerResponse(
              toolCalls: [
                AgentToolCall(
                  id: 'c2',
                  name: 'list_quote_equipment',
                  arguments: {'quoteNumber': match.group(0)!},
                ),
              ],
            );
          }
          return const AgentReasonerResponse(
            toolCalls: [
              AgentToolCall(
                id: 'c1',
                name: 'find_quote',
                arguments: {'eventContains': 'casamento'},
              ),
            ],
          );
        }

        if (text.toLowerCase().contains('equipamentos')) {
          final items = data['items'] as List? ?? const [];
          final names = [
            for (final raw in items)
              if (raw is Map) (raw['name'] ?? raw['equipmentName'] ?? '').toString(),
          ];
          return AgentReasonerResponse(
            content: 'No orçamento ${data['quoteNumber']} estão: ${names.join(', ')}.',
          );
        }
        final records = data['records'] as List? ?? const [];
        final numbers = [
          for (final raw in records)
            if (raw is Map) (raw['quoteNumber'] ?? '').toString(),
        ];
        return AgentReasonerResponse(
          content: 'Encontrei o orçamento ${numbers.join(', ')}.',
        );
      };

      final first = await s.pipeline.process(
        'Qual é o orçamento do casamento de sábado?',
      );
      expect(first.agentCoreUsed, isTrue);
      expect(first.replyText, contains('ORC-2026-0005'));
      expect(
        s.conversation.session.recentObservations, isNotEmpty,
        reason: 'o cérebro guarda o registro descoberto para o próximo turno',
      );

      final second = await s.pipeline.process('Quais equipamentos estão nele?');

      expect(second.agentCoreUsed, isTrue);
      expect(second.toolId, 'list_quote_equipment');
      expect(
        second.replyText,
        contains('ORC-2026-0005'),
        reason: 'a segunda pergunta usou o orçamento encontrado na primeira',
      );
      expect(second.replyText, contains('Caixa de Som'));
    });
  });
}
