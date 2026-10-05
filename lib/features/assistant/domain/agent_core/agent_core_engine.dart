import 'dart:convert';

import '../play_agenda_actions/play_agenda_action_session.dart';
import 'agent_intent_memory.dart';
import 'agent_message.dart';
import 'agent_policy.dart';
import 'agent_reasoner.dart';
import 'agent_run_result.dart';
import 'agent_tool.dart';
import 'agent_tool_call.dart';
import 'agent_tool_executor.dart';
import 'agent_tool_result.dart';
import 'agent_turn.dart';

/// FASE 1 — the Agent Core reasoning loop.
///
/// LANGUAGE → CONTEXT → REASONER → TOOL CALL → EXECUTION → RESULT → EVALUATION
/// → NEXT TOOL → VERIFICATION → FINAL ANSWER.
///
/// The loop never executes a write without an explicit confirmation, never
/// asserts success without a verified tool result, and always terminates: the
/// stop conditions are a final answer, a pending confirmation, a missing slot,
/// a tool/reasoner error, or the step budget.
class AgentCoreEngine {
  AgentCoreEngine({
    required this.reasoner,
    required this.executor,
    required this.tools,
    this.policy = const AgentPolicy(),
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final AgentReasoner reasoner;
  final AgentToolExecutor executor;
  final List<AgentTool> tools;
  final AgentPolicy policy;
  final DateTime Function() _clock;
  int _seq = 0;

  Future<AgentRunResult> run(AgentTurn turn) async {
    final memory = turn.session.memory;

    // Pending write continuation: file, deny or commit — decided here, before
    // the reasoner, so a "sim" from the user can never be dropped.
    if (memory.awaitingConfirmation && memory.hasPendingWrite) {
      if (PlayAgendaActionSession.isDenial(turn.text)) {
        memory.clear();
        return _finish(
          'Entendido. Não vou alterar nada.',
          AgentStopReason.refused,
          steps: const [],
          turn: turn,
        );
      }
      if (turn.userConfirmed ||
          PlayAgendaActionSession.isAffirmation(turn.text)) {
        return _commit(turn);
      }
      // Not a confirmation: the staged write steps aside and the turn is a
      // fresh request.
      memory.clearPending();
    }

    return _loop(turn);
  }

  Future<AgentRunResult> _loop(
    AgentTurn turn, {
    List<AgentStep> steps = const [],
    List<AgentMessage> seed = const [],
  }) async {
    final session = turn.session;
    final memory = session.memory;
    final collected = List<AgentStep>.of(steps);
    final base = collected.length;
    final messages = <AgentMessage>[
      AgentMessage.system(_systemPrompt(memory)),
      ...session.history,
      AgentMessage.user(turn.text),
      ...seed,
    ];

    for (var index = 0; index < policy.maxSteps; index++) {
      final response = await reasoner.complete(
        AgentReasonerRequest(
          messages: messages,
          tools: tools,
          memory: memory,
        ),
      );

      if (response.isFailure) {
        return _finish(
          'Não consegui raciocinar sobre isso agora '
          '(${response.error?.code ?? 'erro'}). Nada foi alterado.',
          AgentStopReason.error,
          steps: collected,
          turn: turn,
        );
      }

      if (!response.hasToolCalls) {
        final text = response.content.trim();
        return _finish(
          text.isEmpty ? 'Não consegui formular uma resposta agora.' : text,
          text.isEmpty ? AgentStopReason.error : AgentStopReason.completed,
          steps: collected,
          turn: turn,
        );
      }

      // WRITE GATE — a write is never executed without confirmation.
      final writeCall = _firstWrite(response.toolCalls);
      if (writeCall != null && !turn.userConfirmed) {
        final handler = executor.writeHandlerFor(writeCall.name);
        if (handler == null) {
          collected.add(AgentStep(index: base + index, calls: [writeCall]));
          return _finish(
            'Ainda não consigo executar essa ação. Nada foi alterado.',
            AgentStopReason.error,
            steps: collected,
            turn: turn,
          );
        }
        final preparation = await handler.prepare(
          writeCall,
          AgentToolContext(session: session, userText: turn.text),
        );
        collected.add(AgentStep(index: base + index, calls: [writeCall]));
        if (!preparation.canProceed) {
          final question =
              preparation.question ?? 'Preciso de mais informações.';
          memory.rememberMissing(
            toolName: writeCall.name,
            arguments: writeCall.arguments,
            question: question,
            missing: preparation.missingSlots,
          );
          return _finish(
            question,
            AgentStopReason.needsInput,
            steps: collected,
            turn: turn,
            intent: writeCall.name,
          );
        }
        memory.rememberPending(
          toolName: writeCall.name,
          arguments: writeCall.arguments,
          confirmationText: preparation.summary,
        );
        return _finish(
          preparation.summary,
          AgentStopReason.needsConfirmation,
          steps: collected,
          turn: turn,
          intent: writeCall.name,
        );
      }

      // Read calls (and pre-confirmed writes): execute, feed the structured
      // results back and continue the loop.
      messages.add(AgentMessage.assistant(toolCalls: response.toolCalls));
      final results = <AgentToolResult>[];
      for (final call in response.toolCalls) {
        final result = await _execute(call, turn);
        results.add(result);
        messages.add(
          AgentMessage.tool(
            toolCallId: call.id,
            name: call.name,
            data: result.toDataMap(),
          ),
        );
      }
      collected.add(
        AgentStep(
          index: base + index,
          calls: response.toolCalls,
          results: results,
        ),
      );
    }

    return _finish(
      'Precisei de mais passos do que podia para concluir. Nada foi alterado '
      'sem a sua confirmação.',
      AgentStopReason.stepLimit,
      steps: collected,
      turn: turn,
    );
  }

  /// Executes a staged write the user just confirmed, then lets the reasoner
  /// phrase the outcome **from the verified tool result**.
  Future<AgentRunResult> _commit(AgentTurn turn) async {
    final session = turn.session;
    final memory = session.memory;
    final name = memory.pendingToolName!;
    final arguments = Map<String, Object?>.from(memory.pendingArguments);
    memory.clear();

    final handler = executor.writeHandlerFor(name);
    final call = AgentToolCall(
      id: 'confirm-${++_seq}-${_clock().microsecondsSinceEpoch}',
      name: name,
      arguments: arguments,
    );
    if (handler == null) {
      return _finish(
        'Ainda não consigo executar essa ação. Nada foi alterado.',
        AgentStopReason.error,
        steps: const [],
        turn: turn,
      );
    }

    final result = await handler.handle(
      call,
      AgentToolContext(session: session, userText: turn.text, userConfirmed: true),
    );

    // Continue the same turn so a mission can chain the next step
    // (READ → WRITE → READ-BACK → next step). Every further write must be
    // confirmed again, so the confirmation given for this write never leaks
    // into the next one.
    final continuation = AgentTurn(
      text: turn.text,
      session: turn.session,
      userConfirmed: false,
      correlationId: turn.correlationId,
    );
    final continued = await _loop(
      continuation,
      steps: [AgentStep(index: 0, calls: [call], results: [result])],
      seed: [
        AgentMessage.assistant(toolCalls: [call]),
        AgentMessage.tool(
          toolCallId: call.id,
          name: call.name,
          data: result.toDataMap(),
        ),
      ],
    );

    var text = continued.replyText;
    if (continued.stopReason == AgentStopReason.error) {
      text = result.ok
          ? 'Pronto. A ação foi executada e confirmada.'
          : 'Não consegui concluir a ação porque '
                '${result.error ?? 'o sistema não confirmou a operação'}. '
                '${result.mutatesErp ? 'A alteração pode ter sido enviada; '
                      'confira antes de contar com ela.' : 'Nada foi alterado.'}';
    }

    // A failed / unverified write must never be reported as a completed turn —
    // even when the reasoner still phrased something after it. A pending next
    // step (needsConfirmation / needsInput) is preserved as-is.
    final pending = continued.stopReason == AgentStopReason.needsConfirmation ||
        continued.stopReason == AgentStopReason.needsInput;
    final stopReason = pending
        ? continued.stopReason
        : (result.ok ? continued.stopReason : AgentStopReason.error);

    return AgentRunResult(
      replyText: text,
      stopReason: stopReason,
      steps: continued.steps,
      altersErp: result.mutatesErp || continued.altersErp,
      executes: (result.ok && result.mutatesErp) || continued.executes,
      verified: result.verified || continued.verified,
      intent: continued.intent ?? name,
    );
  }

  Future<AgentToolResult> _execute(AgentToolCall call, AgentTurn turn) async {
    if (!executor.hasHandler(call.name)) {
      return AgentToolResult.failure(
        callId: call.id,
        name: call.name,
        error: 'tool_not_available',
      );
    }
    try {
      return await executor.execute(
        call,
        AgentToolContext(
          session: turn.session,
          userText: turn.text,
          userConfirmed: turn.userConfirmed,
        ),
      );
    } catch (_) {
      return AgentToolResult.failure(
        callId: call.id,
        name: call.name,
        error: 'tool_failed',
      );
    }
  }

  AgentToolCall? _firstWrite(List<AgentToolCall> calls) {
    for (final call in calls) {
      for (final tool in tools) {
        if (tool.name == call.name && tool.kind.isWrite) return call;
      }
    }
    return null;
  }

  AgentRunResult _finish(
    String replyText,
    AgentStopReason reason, {
    required List<AgentStep> steps,
    required AgentTurn turn,
    bool altersErp = false,
    bool executes = false,
    bool verified = false,
    String? intent,
  }) {
    final text = replyText.trim();
    if (text.isNotEmpty) {
      turn.session.rememberTurn(userText: turn.text, assistantText: text);
    }
    return AgentRunResult(
      replyText: text,
      stopReason: reason,
      steps: steps,
      altersErp: altersErp,
      executes: executes,
      verified: verified,
      intent: intent,
    );
  }

  String _systemPrompt(AgentIntentMemory memory) {
    final buffer = StringBuffer()
      ..writeln('Você é o agente operacional do OPPERAI (DJ PRO AI).')
      ..writeln(
        'Você decide quando CONSULTAR (ferramentas de leitura) e quando AGIR '
        '(ferramentas de escrita).',
      )
      ..writeln(
        'Nunca afirme que algo foi feito sem um resultado de ferramenta que '
        'confirme. Escrita só é executada após confirmação explícita do usuário.',
      )
      ..writeln('Responda sempre em português do Brasil, curto e direto.')
      ..writeln('Ferramentas disponíveis:');
    for (final tool in tools) {
      final kind = tool.kind.isWrite ? 'escrita' : 'leitura';
      buffer.writeln('- ${tool.name} ($kind): ${tool.description}');
    }
    buffer.writeln(
      'Estado da conversa: ${jsonEncode(memory.toSnapshot())}',
    );
    return buffer.toString();
  }
}
