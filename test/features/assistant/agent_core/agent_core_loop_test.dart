import 'package:eventpro/features/assistant/domain/agent_core/agent_core.dart';
import 'package:eventpro/features/assistant/services/agent_core/agent_tool_router.dart';
import 'package:flutter_test/flutter_test.dart';

/// FASE 1 — deterministic reasoner double. It plays the role of the LLM: it
/// returns exactly the tool calls the model would return, so the loop, the
/// Write Guard, the executor and the verification are exercised for real.
class _ScriptedReasoner implements AgentReasoner {
  _ScriptedReasoner(this.responses);

  final List<AgentReasonerResponse> responses;
  final List<AgentReasonerRequest> requests = [];
  int _index = 0;

  @override
  Future<AgentReasonerResponse> complete(AgentReasonerRequest request) async {
    requests.add(request);
    if (_index < responses.length) return responses[_index++];
    return const AgentReasonerResponse(content: 'fim');
  }
}

class _FakeReadTool implements AgentToolHandler {
  _FakeReadTool(this.name, {this.throws = false});

  @override
  final String name;
  final bool throws;
  int calls = 0;

  @override
  AgentToolKind get kind => AgentToolKind.read;

  @override
  Future<AgentToolResult> handle(
    AgentToolCall call,
    AgentToolContext context,
  ) async {
    calls++;
    if (throws) throw StateError('boom');
    return AgentToolResult(
      callId: call.id,
      name: name,
      ok: true,
      data: const {
        'records': [
          {'title': 'Passagem de som Rancho', 'startIso': '2026-10-05T17:05:00'},
        ],
      },
    );
  }
}

class _FakeWriteTool extends AgentWriteToolHandler {
  _FakeWriteTool({this.prepareResult, this.handleResult});

  final AgentWritePreparation? prepareResult;
  final AgentToolResult? handleResult;
  int prepareCalls = 0;
  int handleCalls = 0;
  bool? confirmedSeen;
  Map<String, Object?>? lastArguments;

  @override
  String get name => 'create_event';

  @override
  Future<AgentWritePreparation> prepare(
    AgentToolCall call,
    AgentToolContext context,
  ) async {
    prepareCalls++;
    lastArguments = call.arguments;
    return prepareResult ??
        const AgentWritePreparation(
          canProceed: true,
          summary: 'Posso criar o evento. Posso gravar?',
        );
  }

  @override
  Future<AgentToolResult> handle(
    AgentToolCall call,
    AgentToolContext context,
  ) async {
    handleCalls++;
    confirmedSeen = context.userConfirmed;
    return handleResult ??
        AgentToolResult(
          callId: call.id,
          name: name,
          ok: true,
          verified: true,
          mutatesErp: true,
          data: const {'summary': "o evento 'X' foi confirmado"},
        );
  }
}

AgentTool _readTool(String name) =>
    AgentTool(name: name, description: 'fake read', kind: AgentToolKind.read);

AgentTool _writeTool(String name) =>
    AgentTool(name: name, description: 'fake write', kind: AgentToolKind.write);

void main() {
  group('Agent Core — loop de raciocínio', () {
    test('seleciona a tool, executa, recebe o resultado estruturado e conclui',
        () async {
      final read = _FakeReadTool('query_agenda');
      final reasoner = _ScriptedReasoner([
        AgentReasonerResponse(
          toolCalls: [
            const AgentToolCall(
              id: 'c1',
              name: 'query_agenda',
              arguments: {'dateFrom': '2026-10-05'},
            ),
          ],
        ),
        const AgentReasonerResponse(content: 'Na sua agenda: Passagem de som Rancho.'),
      ]);
      final engine = AgentCoreEngine(
        reasoner: reasoner,
        executor: AgentToolRouter([read]),
        tools: [_readTool('query_agenda')],
      );

      final result = await engine.run(AgentTurn(text: 'Como está minha agenda hoje?', session: AgentSession()));

      expect(result.stopReason, AgentStopReason.completed);
      expect(result.calledTools, ['query_agenda']);
      expect(result.toolResults.single.ok, isTrue);
      expect(result.replyText, contains('Passagem de som Rancho'));
      expect(read.calls, 1);

      // O resultado voltou ao reasoner como DADO estruturado (não como prosa).
      final secondRequest = reasoner.requests[1];
      final toolMessages = secondRequest.messages
          .where((m) => m.role.isTool)
          .toList();
      expect(toolMessages, hasLength(1));
      expect(toolMessages.single.content, contains('Passagem de som Rancho'));
      expect(toolMessages.single.content, contains('"records"'));
    });

    test('múltiplos passos: read e depois write na mesma missão', () async {
      final availability = _FakeReadTool('check_availability');
      final write = _FakeWriteTool();
      final reasoner = _ScriptedReasoner([
        const AgentReasonerResponse(
          toolCalls: [
            AgentToolCall(id: 'c1', name: 'check_availability', arguments: {}),
          ],
        ),
        const AgentReasonerResponse(
          toolCalls: [
            AgentToolCall(
              id: 'c2',
              name: 'create_event',
              arguments: {'title': 'Buscar Isabella'},
            ),
          ],
        ),
        const AgentReasonerResponse(content: 'Evento criado com sucesso.'),
      ]);
      final engine = AgentCoreEngine(
        reasoner: reasoner,
        executor: AgentToolRouter([availability, write]),
        tools: [_readTool('check_availability'), _writeTool('create_event')],
      );

      final session = AgentSession();
      final first = await engine.run(
        AgentTurn(text: 'Agenda hoje buscar a Isabella às 11h.', session: session),
      );

      expect(first.calledTools, ['check_availability', 'create_event']);
      expect(first.stopReason, AgentStopReason.needsConfirmation);
      expect(write.handleCalls, 0, reason: 'write só após confirmação');

      final second = await engine.run(AgentTurn(text: 'sim', session: session));

      expect(second.stopReason, AgentStopReason.completed);
      expect(second.executes, isTrue);
      expect(second.altersErp, isTrue);
      expect(second.verified, isTrue);
      expect(write.handleCalls, 1);
      expect(write.confirmedSeen, isTrue);
    });

    test('write guard: sem confirmação a tool de escrita não é executada',
        () async {
      final write = _FakeWriteTool();
      final reasoner = _ScriptedReasoner([
        const AgentReasonerResponse(
          toolCalls: [
            AgentToolCall(id: 'c1', name: 'create_event', arguments: {}),
          ],
        ),
      ]);
      final engine = AgentCoreEngine(
        reasoner: reasoner,
        executor: AgentToolRouter([write]),
        tools: [_writeTool('create_event')],
      );

      final result = await engine.run(
        AgentTurn(text: 'marca uma reunião', session: AgentSession()),
      );

      expect(result.stopReason, AgentStopReason.needsConfirmation);
      expect(result.altersErp, isFalse);
      expect(result.executes, isFalse);
      expect(write.prepareCalls, 1);
      expect(write.handleCalls, 0);
      expect(result.replyText, contains('Posso gravar?'));
    });

    test('write guard: confirmação executa e só então afirma sucesso', () async {
      final write = _FakeWriteTool();
      final reasoner = _ScriptedReasoner([
        const AgentReasonerResponse(
          toolCalls: [
            AgentToolCall(id: 'c1', name: 'create_event', arguments: {}),
          ],
        ),
        const AgentReasonerResponse(content: 'Pronto! Evento criado.'),
      ]);
      final engine = AgentCoreEngine(
        reasoner: reasoner,
        executor: AgentToolRouter([write]),
        tools: [_writeTool('create_event')],
      );

      final session = AgentSession();
      await engine.run(AgentTurn(text: 'marca uma reunião', session: session));
      final confirmed = await engine.run(
        AgentTurn(text: 'sim', session: session),
      );

      expect(confirmed.executes, isTrue);
      expect(confirmed.verified, isTrue);
      expect(write.handleCalls, 1);
      expect(write.confirmedSeen, isTrue);
    });

    test('write guard: recusa explícita descarta o rascunho e não grava',
        () async {
      final write = _FakeWriteTool();
      final reasoner = _ScriptedReasoner([
        const AgentReasonerResponse(
          toolCalls: [
            AgentToolCall(id: 'c1', name: 'create_event', arguments: {}),
          ],
        ),
      ]);
      final engine = AgentCoreEngine(
        reasoner: reasoner,
        executor: AgentToolRouter([write]),
        tools: [_writeTool('create_event')],
      );

      final session = AgentSession();
      await engine.run(AgentTurn(text: 'marca uma reunião', session: session));
      final denied = await engine.run(
        AgentTurn(text: 'não, deixa pra lá', session: session),
      );

      expect(denied.stopReason, AgentStopReason.refused);
      expect(write.handleCalls, 0);
      expect(session.memory.hasPendingWrite, isFalse);
    });

    test('slots faltando: pergunta o que falta e mantém a intenção', () async {
      final write = _FakeWriteTool(
        prepareResult: AgentWritePreparation.blocked(
          question: 'Qual será o nome do compromisso?',
          missingSlots: const ['title'],
        ),
      );
      final reasoner = _ScriptedReasoner([
        const AgentReasonerResponse(
          toolCalls: [
            AgentToolCall(id: 'c1', name: 'create_event', arguments: {}),
          ],
        ),
      ]);
      final engine = AgentCoreEngine(
        reasoner: reasoner,
        executor: AgentToolRouter([write]),
        tools: [_writeTool('create_event')],
      );

      final session = AgentSession();
      final result = await engine.run(
        AgentTurn(text: 'consegue marcar um compromisso?', session: session),
      );

      expect(result.stopReason, AgentStopReason.needsInput);
      expect(result.replyText, contains('nome do compromisso'));
      expect(session.memory.activeIntent, 'create_event');
      expect(session.memory.missingSlots, contains('title'));
    });

    test('falha da tool não vira sucesso nem derruba o loop', () async {
      final read = _FakeReadTool('query_agenda', throws: true);
      final reasoner = _ScriptedReasoner([
        const AgentReasonerResponse(
          toolCalls: [AgentToolCall(id: 'c1', name: 'query_agenda', arguments: {})],
        ),
        const AgentReasonerResponse(content: 'Não consegui consultar agora.'),
      ]);
      final engine = AgentCoreEngine(
        reasoner: reasoner,
        executor: AgentToolRouter([read]),
        tools: [_readTool('query_agenda')],
      );

      final result = await engine.run(
        AgentTurn(text: 'como está minha agenda?', session: AgentSession()),
      );

      expect(result.stopReason, AgentStopReason.completed);
      expect(result.toolResults.single.ok, isFalse);
      expect(result.toolResults.single.error, 'tool_failed');
      expect(result.executes, isFalse);
    });

    test('read-back reprovado: write que não verificou não afirma sucesso',
        () async {
      final write = _FakeWriteTool(
        handleResult: const AgentToolResult(
          callId: 'c1',
          name: 'create_event',
          ok: false,
          error: 'o evento não apareceu na agenda depois de gravar',
        ),
      );
      final reasoner = _ScriptedReasoner([
        const AgentReasonerResponse(
          toolCalls: [
            AgentToolCall(id: 'c1', name: 'create_event', arguments: {}),
          ],
        ),
        const AgentReasonerResponse(
          content:
              'Não consegui criar o evento porque a agenda não confirmou. '
              'Nada foi alterado.',
        ),
      ]);
      final engine = AgentCoreEngine(
        reasoner: reasoner,
        executor: AgentToolRouter([write]),
        tools: [_writeTool('create_event')],
      );

      final session = AgentSession();
      await engine.run(AgentTurn(text: 'marca uma reunião', session: session));
      final result = await engine.run(AgentTurn(text: 'sim', session: session));

      expect(result.stopReason, AgentStopReason.error);
      expect(result.executes, isFalse);
      expect(result.altersErp, isFalse);
      expect(result.verified, isFalse);
    });

    test('limite de passos: encerra com segurança e nunca inventa sucesso',
        () async {
      final read = _FakeReadTool('query_agenda');
      final reasoner = _ScriptedReasoner([
        for (var i = 0; i < 10; i++)
          AgentReasonerResponse(
            toolCalls: [
              AgentToolCall(id: 'c$i', name: 'query_agenda', arguments: const {}),
            ],
          ),
      ]);
      final engine = AgentCoreEngine(
        reasoner: reasoner,
        executor: AgentToolRouter([read]),
        tools: [_readTool('query_agenda')],
        policy: const AgentPolicy(maxSteps: 3),
      );

      final result = await engine.run(
        AgentTurn(text: 'loop', session: AgentSession()),
      );

      expect(result.stopReason, AgentStopReason.stepLimit);
      expect(read.calls, 3);
      expect(result.executes, isFalse);
      expect(result.altersErp, isFalse);
    });

    test('tool inexistente é reportada como indisponível', () async {
      final reasoner = _ScriptedReasoner([
        const AgentReasonerResponse(
          toolCalls: [AgentToolCall(id: 'c1', name: 'nope', arguments: {})],
        ),
        const AgentReasonerResponse(content: 'Não consigo fazer isso.'),
      ]);
      final engine = AgentCoreEngine(
        reasoner: reasoner,
        executor: AgentToolRouter(const []),
        tools: const [],
      );

      final result = await engine.run(
        AgentTurn(text: 'x', session: AgentSession()),
      );

      expect(result.toolResults.single.error, 'tool_not_available');
      expect(result.stopReason, AgentStopReason.completed);
    });
  });
}
