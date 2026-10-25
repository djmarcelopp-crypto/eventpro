import 'dart:convert';

import 'package:eventpro/features/assistant/domain/agent_core/agent_core.dart';
import 'package:eventpro/features/assistant/domain/tool_registry/play_tool_registry.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Agent Core — contrato de tool calling', () {
    test('fromJson decodifica o shape OpenAI/DeepSeek (arguments como string)',
        () {
      final call = AgentToolCall.fromJson({
        'id': 'call_abc',
        'type': 'function',
        'function': {
          'name': 'create_event',
          'arguments': '{"title":"Buscar Isabella","start":"2026-10-05T11:00:00"}',
        },
      });

      expect(call, isNotNull);
      expect(call!.id, 'call_abc');
      expect(call.name, 'create_event');
      expect(call.arguments['title'], 'Buscar Isabella');
      expect(call.arguments['start'], '2026-10-05T11:00:00');
    });

    test('fromJson aceita arguments já decodificado e ausente', () {
      final decoded = AgentToolCall.fromJson({
        'id': 'c1',
        'function': {'name': 'query_agenda', 'arguments': {'dateFrom': '2026-10-05'}},
      });
      expect(decoded!.arguments['dateFrom'], '2026-10-05');

      final noArgs = AgentToolCall.fromJson({
        'function': {'name': 'check_availability'},
      });
      expect(noArgs, isNotNull);
      expect(noArgs!.id, 'call-check_availability');
      expect(noArgs.arguments, isEmpty);
    });

    test('fromJson devolve null quando não há nome de função', () {
      expect(AgentToolCall.fromJson({'id': 'x'}), isNull);
      expect(AgentToolCall.fromJson({'function': {'arguments': '{}'}}), isNull);
      expect(AgentToolCall.fromJson('nope'), isNull);
    });

    test('decodeArguments nunca lança com payload inválido', () {
      expect(AgentToolCall.decodeArguments('{isso não é json'), isEmpty);
      expect(AgentToolCall.decodeArguments(''), isEmpty);
      expect(AgentToolCall.decodeArguments(null), isEmpty);
      expect(AgentToolCall.decodeArguments('[1,2]'), isEmpty);
    });

    test('toOpenAiMap mantém id/type/function exigidos pelo provider', () {
      const call = AgentToolCall(
        id: 'c9',
        name: 'create_event',
        arguments: {'title': 'X'},
      );
      final map = call.toOpenAiMap();
      expect(map['id'], 'c9');
      expect(map['type'], 'function');
      expect((map['function']! as Map)['name'], 'create_event');
      // O provider (OpenAI/DeepSeek) exige `arguments` como STRING JSON — a
      // mensagem do assistant volta no request seguinte, então um objeto aqui
      // reprovaria a chamada antes de o tool result chegar ao modelo.
      final sent = (map['function']! as Map)['arguments'];
      expect(sent, isA<String>());
      expect(jsonDecode(sent! as String), {'title': 'X'});
      // Round-trip: o que sai pode ser lido de volta por fromJson.
      final echo = AgentToolCall.fromJson({
        'id': map['id'],
        'type': map['type'],
        'function': map['function'],
      });
      expect(echo!.arguments, {'title': 'X'});
    });

    test('toFunctionSchema emite o JSON Schema do catálogo', () {
      const tool = AgentTool(
        name: 'create_event',
        description: 'cria um compromisso',
        kind: AgentToolKind.write,
        parameters: {
          'type': 'object',
          'properties': {
            'title': {'type': 'string'},
          },
        },
      );
      final schema = tool.toFunctionSchema();
      expect(schema['type'], 'function');
      final function = schema['function']! as Map;
      expect(function['name'], 'create_event');
      expect((function['parameters']! as Map)['type'], 'object');
    });

    test('tool sem parâmetros ainda emite um objeto vazio válido', () {
      const tool = AgentTool(
        name: 'noop',
        description: 'nada',
        kind: AgentToolKind.read,
      );
      final parameters =
          (tool.toFunctionSchema()['function']! as Map)['parameters']! as Map;
      expect(parameters['type'], 'object');
      expect(parameters['properties'], isEmpty);
    });

    test('tool messages serializam o resultado como DADO, não como prosa', () {
      final message = AgentMessage.tool(
        toolCallId: 'c1',
        name: 'query_agenda',
        data: const {
          'tool': 'query_agenda',
          'ok': true,
          'data': {
            'records': [
              {'title': 'Passagem de som Rancho', 'startIso': '2026-10-05T17:05:00'},
            ],
          },
        },
      );

      expect(message.role, AgentRole.tool);
      expect(message.toolCallId, 'c1');
      final decoded = jsonDecode(message.content) as Map;
      expect(decoded['ok'], true);
      expect(
        ((decoded['data']! as Map)['records']! as List).first,
        containsPair('title', 'Passagem de som Rancho'),
      );
    });

    test('AgentMessage.toOpenAiMap inclui tool_calls e tool_call_id', () {
      final assistant = AgentMessage.assistant(
        toolCalls: const [
          AgentToolCall(id: 'c1', name: 'query_agenda', arguments: {}),
        ],
      );
      expect(assistant.toOpenAiMap()['tool_calls'], isA<List>());

      final tool = AgentMessage.tool(
        toolCallId: 'c1',
        name: 'query_agenda',
        data: const {'ok': true},
      );
      final map = tool.toOpenAiMap();
      expect(map['tool_call_id'], 'c1');
      expect(map['name'], 'query_agenda');
    });
  });

  group('Agent Core — PlayToolRegistry é a fonte única de verdade', () {
    test('cada tool do catálogo vira exatamente um AgentTool', () {
      const registry = AgentToolRegistry();
      final all = registry.all();

      expect(all, hasLength(PlayToolRegistry.tools.length));
      for (final definition in PlayToolRegistry.tools) {
        final agentTool = registry.byName(definition.wireName);
        expect(agentTool, isNotNull, reason: definition.wireName);
        expect(agentTool!.catalogId, definition.id);
        expect(
          agentTool.kind == AgentToolKind.write,
          definition.kind.isWrite,
          reason: definition.wireName,
        );
      }
    });

    test('não inventa tools fora do catálogo', () {
      const registry = AgentToolRegistry();
      expect(registry.byName('drop_database'), isNull);
      expect(registry.byName('email_everyone'), isNull);
    });

    test('create_quote existe no catálogo, mas só é oferecida com a capability',
        () {
      const registry = AgentToolRegistry();
      final tool = registry.byName('create_quote')!;
      expect(tool.kind, AgentToolKind.write);
      expect(registry.isWrite('create_quote'), isTrue);
      expect((tool.parameters['properties']! as Map).keys, contains('items'));

      final withoutCapability = registry.enabled(
        capabilities: AssistantCapabilities.localPlayUi(),
      );
      expect(
        withoutCapability.map((entry) => entry.name),
        isNot(contains('create_quote')),
      );

      final withCapability = registry.enabled(
        capabilities: AssistantCapabilities.localPlayUi().copyWith(
          canExecuteCreateQuote: true,
        ),
      );
      expect(
        withCapability.map((entry) => entry.name),
        contains('create_quote'),
      );
    });

    test('create_event é write e traz o schema do catálogo', () {
      const registry = AgentToolRegistry();
      final tool = registry.byName('create_event')!;
      expect(tool.kind.isWrite, isTrue);
      expect(registry.isWrite('create_event'), isTrue);
      expect((tool.parameters['properties']! as Map).keys, contains('title'));
      expect(tool.toFunctionSchema(), isA<Map<String, Object?>>());
    });

    test('enabled respeita as capabilities: sem permissão, a write não aparece',
        () {
      const registry = AgentToolRegistry();
      final readOnly = registry.enabled(
        capabilities: AssistantCapabilities.localPlayUi(demoFriendly: true),
      );
      expect(
        readOnly.where((tool) => tool.kind.isWrite),
        isEmpty,
        reason: 'sem capability de escrita o agente é somente leitura',
      );

      final writable = registry.enabled(
        capabilities: AssistantCapabilities.localPlayUi(demoFriendly: true)
            .copyWith(canExecuteCreateEvent: true),
      );
      expect(
        writable.map((tool) => tool.name),
        contains('create_event'),
      );
    });
  });
}
