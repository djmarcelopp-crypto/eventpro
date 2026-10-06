import 'package:eventpro/features/assistant/domain/agent_core/agent_core.dart';
import 'package:eventpro/features/assistant/domain/tool_registry/play_conversational_fallback.dart';
import 'package:eventpro/features/assistant/domain/tool_registry/play_tool_registry.dart';
import 'package:eventpro/features/assistant/services/agent_core/agent_core_play_bridge.dart';
import 'package:eventpro/features/assistant/services/agent_core/agent_core_routing_policy.dart';
import 'package:eventpro/features/assistant/services/agent_core/agent_tool_router.dart';
import 'package:eventpro/features/assistant/services/agent_core/deterministic_agent_reasoner.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:flutter_test/flutter_test.dart';

AgentToolCall _call(String name) =>
    AgentToolCall(id: 'c-$name', name: name, arguments: const {});

AgentRunResult _completed(
  List<String> tools, {
  bool mutates = false,
  bool executes = false,
}) => AgentRunResult(
  replyText: 'resposta',
  stopReason: AgentStopReason.completed,
  altersErp: executes || mutates,
  executes: executes,
  steps: [
    AgentStep(
      index: 0,
      calls: [for (final t in tools) _call(t)],
      results: [
        for (final t in tools)
          AgentToolResult(
            callId: 'c-$t',
            name: t,
            ok: true,
            mutatesErp: mutates,
          ),
      ],
    ),
  ],
);

AgentRunResult _terminal(
  AgentStopReason reason, {
  List<String> tools = const [],
}) => AgentRunResult(
  replyText: 'estado',
  stopReason: reason,
  steps: [
    if (tools.isNotEmpty)
      AgentStep(index: 0, calls: [for (final t in tools) _call(t)]),
  ],
);

/// The bridge only needs a non-null engine to exist; `isDecisive` never runs it.
AgentCoreEngine _unusedEngine() => AgentCoreEngine(
  reasoner: DeterministicAgentReasoner(),
  executor: AgentToolRouter([]),
  tools: const [],
);

void main() {
  final registryModules = <String, String>{
    for (final tool in PlayToolRegistry.tools) tool.wireName: tool.module.name,
  };
  const policy = AgentCoreRoutingPolicy();
  final catalogueAware = AgentCoreRoutingPolicy(toolModules: registryModules);

  group('FASE 2.1 — política de roteamento (sinais estruturais)', () {
    test('leitura com uma única tool não é missão, mas é do agente', () {
      final result = _completed(['query_agenda']);
      // O número de tools deixou de ser critério de roteamento: uma leitura
      // simples continua sendo uma operação do agente.
      expect(policy.isMission(result), isFalse);
      expect(policy.ownsReply(result), isTrue);
    });

    test('duas tools (mesmo módulo) já são missão', () {
      final result = _completed(['query_agenda', 'check_availability']);
      expect(policy.isMission(result), isTrue);
      expect(policy.ownsReply(result), isTrue);
    });

    test('missão cross-module nomeia os módulos pelo catálogo', () {
      final result = _completed([
        'query_agenda',
        'find_quote',
        'list_quote_equipment',
        'check_equipment_availability',
      ]);
      expect(catalogueAware.isMission(result), isTrue);
      expect(
        catalogueAware.missionModules(result),
        containsAll(['agenda', 'quote', 'equipment']),
      );
    });

    test('estados terminais sempre assumem (confirmação, input, recusa)', () {
      for (final reason in [
        AgentStopReason.needsConfirmation,
        AgentStopReason.needsInput,
        AgentStopReason.refused,
        AgentStopReason.stepLimit,
      ]) {
        expect(policy.ownsReply(_terminal(reason)), isTrue, reason: reason.name);
      }
    });

    test('escrita executada assume a resposta', () {
      expect(
        policy.ownsReply(_completed(['create_event'], executes: true)),
        isTrue,
      );
    });

    test('erro só assume quando houve tool chamada', () {
      expect(policy.ownsReply(_terminal(AgentStopReason.error)), isFalse);
      expect(
        policy.ownsReply(
          _terminal(AgentStopReason.error, tools: ['query_agenda']),
        ),
        isTrue,
      );
    });
  });

  group('FASE 4D — continuidade aterrada em dados já observados', () {
    test('continuação com dados observados assume; sem eles, vai ao legado', () {
      final result = _completed(const []);
      // Primeiro turno de conversa: nada lido ainda → legado.
      expect(policy.ownsReply(result), isFalse);
      // Follow-up ("qual desses tem o maior valor?") respondido a partir dos
      // registros que a conversa já leu → é operacional, o cérebro assume.
      expect(policy.ownsReply(result, hasGroundedContext: true), isTrue);
    });

    test('não-resposta continua no legado, mesmo com dados observados', () {
      const empty = AgentRunResult(
        replyText: '   ',
        stopReason: AgentStopReason.completed,
      );
      expect(policy.ownsReply(empty, hasGroundedContext: true), isFalse);

      final nonAnswer = _completed(const []);
      final fallback = PlayConversationalFallback().compose(
        capabilities: AssistantCapabilities.localPlayUi(),
        sourceText: 'qual orçamento tem o maior valor?',
      );
      expect(
        policy.ownsReply(
          AgentRunResult(
            replyText: fallback,
            stopReason: AgentStopReason.completed,
          ),
          hasGroundedContext: true,
        ),
        isFalse,
      );
      expect(nonAnswer.calledTools, isEmpty);
    });

    test('erro sem operação continua no legado, mesmo com dados observados', () {
      expect(
        policy.ownsReply(
          _terminal(AgentStopReason.error),
          hasGroundedContext: true,
        ),
        isFalse,
      );
    });

    test('a conversa alimenta a decisão com a própria sessão', () {
      final conversation = AgentCoreConversation(
        engine: _unusedEngine(),
        routing: catalogueAware,
      );
      final followUp = _completed(const []);

      // Sessão limpa: conversa pura, legado.
      expect(conversation.ownsReply(followUp), isFalse);

      // Depois de uma leitura real nesta conversa, a continuação é do cérebro.
      conversation.session.rememberObservation(
        const AgentObservation(
          tool: 'search_quotes',
          summary: {'records': []},
        ),
      );
      expect(conversation.ownsReply(followUp), isTrue);
    });
  });

  group('FASE 2.1 — bridge: escopos de propriedade da resposta', () {
    AgentCorePlayBridge bridge(AgentCoreReplyScope scope) => AgentCorePlayBridge(
      engine: _unusedEngine(),
      scope: scope,
      routing: catalogueAware,
    );

    test('routed: qualquer turno operacional é decisivo', () {
      final b = bridge(AgentCoreReplyScope.routed);
      // FASE 4C — uma leitura de uma única tool é operação: o cérebro assume.
      expect(b.isDecisive(_completed(['query_agenda'])), isTrue);
      expect(
        b.isDecisive(
          _completed(['query_agenda', 'check_equipment_availability']),
        ),
        isTrue,
      );
      // Turno sem tool nenhuma continua sendo conversa (fallback do legado).
      expect(
        b.isDecisive(
          const AgentRunResult(
            replyText: 'oi',
            stopReason: AgentStopReason.completed,
          ),
        ),
        isFalse,
      );
    });

    test('allTurns: qualquer leitura respondida é decisiva', () {
      final b = bridge(AgentCoreReplyScope.allTurns);
      expect(b.isDecisive(_completed(['query_agenda'])), isTrue);
    });

    test('actionsOnly: leitura simples e missão continuam no legado', () {
      final b = bridge(AgentCoreReplyScope.actionsOnly);
      expect(b.isDecisive(_completed(['query_agenda'])), isFalse);
      expect(
        b.isDecisive(_completed(['query_agenda', 'find_quote'])),
        isFalse,
      );
    });  });
}
