import 'package:eventpro/features/assistant/domain/agent_core/agent_core.dart';
import 'package:eventpro/features/assistant/domain/tool_registry/play_tool_registry.dart';
import 'package:eventpro/features/assistant/services/agent_core/agent_core_play_bridge.dart';
import 'package:eventpro/features/assistant/services/agent_core/agent_core_routing_policy.dart';
import 'package:eventpro/features/assistant/services/agent_core/agent_tool_router.dart';
import 'package:eventpro/features/assistant/services/agent_core/deterministic_agent_reasoner.dart';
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
    test('leitura com uma única tool NÃO é missão', () {
      final result = _completed(['query_agenda']);
      expect(policy.isMission(result), isFalse);
      expect(policy.ownsReply(result), isFalse);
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

  group('FASE 2.1 — bridge: escopos de propriedade da resposta', () {
    AgentCorePlayBridge bridge(AgentCoreReplyScope scope) => AgentCorePlayBridge(
      engine: _unusedEngine(),
      scope: scope,
      routing: catalogueAware,
    );

    test('routed: missão de leitura é decisiva, leitura simples não', () {
      final b = bridge(AgentCoreReplyScope.routed);
      expect(b.isDecisive(_completed(['query_agenda'])), isFalse);
      expect(
        b.isDecisive(
          _completed(['query_agenda', 'check_equipment_availability']),
        ),
        isTrue,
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
    });
  });
}
