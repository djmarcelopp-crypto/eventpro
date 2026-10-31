import 'dart:convert';

import '../play_agenda_actions/play_agenda_action_session.dart';
import '../../services/assistant_capabilities.dart';
import 'agent_message.dart';
import 'agent_mission.dart';
import 'agent_mission_conclusion_builder.dart';
import 'agent_mission_fact_consolidator.dart';
import 'agent_observation.dart';
import 'agent_policy.dart';
import 'agent_reasoner.dart';
import 'agent_reply_humanizer.dart';
import 'agent_run_result.dart';
import 'agent_session.dart';
import 'agent_tool.dart';
import 'agent_tool_call.dart';
import 'agent_tool_executor.dart';
import 'agent_tool_result.dart';
import 'agent_turn.dart';
import 'verified_write_reconciliation.dart';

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
    this.capabilities,
    this.missionConsolidator = const MissionFactConsolidator(),
    this.missionConclusions = const MissionConclusionBuilder(),
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final AgentReasoner reasoner;
  final AgentToolExecutor executor;
  final List<AgentTool> tools;
  final AgentPolicy policy;

  /// FASE 4C — the capabilities the surface enabled. Handed to every tool call
  /// so a read tool can pass them on to the module query port; without this the
  /// structured reads would be refused by their own capability gate and the
  /// agent would answer "não encontrei" without ever reading the ERP.
  final AssistantCapabilities? capabilities;

  /// FASE 4A — records each tool observation as mission facts (no business rule).
  final MissionFactConsolidator missionConsolidator;

  /// FASE 4A — builds the structured conclusion from the mission state.
  final MissionConclusionBuilder missionConclusions;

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
    // FASE 4A: read tools executed in this turn, so a multi-tool investigation
    // can be recognised structurally and opened as a mission even when the
    // reasoner (e.g. the remote model) did not declare one.
    final turnReadTools = <String>{};
    // Whether this turn advanced (or opened) a mission, so only the turn that
    // produced a conclusion reports one.
    var missionTouched = false;
    // FASE 4D — sanitized boundary facts from every reasoner call of this turn.
    // Evidence only: they never influence a decision, they make a broken model
    // boundary visible instead of silent.
    final diagnostics = <String>[];
    final messages = <AgentMessage>[
      AgentMessage.system(_systemPrompt(session)),
      ...session.history,
      AgentMessage.user(turn.text),
      ...seed,
    ];

    for (var index = 0; index < policy.maxSteps; index++) {
      // FASE 4A — refresh the system prompt each step so a mission opened (or
      // advanced) during the turn reaches the reasoner on the next call.
      messages[0] = AgentMessage.system(_systemPrompt(session));
      final response = await reasoner.complete(
        AgentReasonerRequest(
          messages: messages,
          tools: tools,
          memory: memory,
          mission: session.mission,
        ),
      );
      diagnostics
        ..add('toolsSent:${tools.length}')
        ..addAll(response.diagnostics);

      if (response.mission != null) {
        session.mission = response.mission;
        missionTouched = true;
      }

      if (response.isFailure) {
        // O código do erro é evidência (diagnostics), não conversa. O usuário
        // recebe uma frase humana e a garantia de que nada mudou.
        return _finish(
          'Não consegui falar com o cérebro agora. Nada foi alterado — '
          'tenta de novo em instantes.',
          AgentStopReason.error,
          steps: collected,
          turn: turn,
          diagnostics: [
            ...diagnostics,
            'reasonerError:${response.error?.code ?? 'erro'}',
          ],
        );
      }

      if (!response.hasToolCalls) {
        final text = response.content.trim();
        final awaiting =
            session.mission?.status == AgentMissionStatus.awaitingUser;
        return _finish(
          text.isEmpty ? 'Não consegui formular uma resposta agora.' : text,
          awaiting
              ? AgentStopReason.needsInput
              : (text.isEmpty
                    ? AgentStopReason.error
                    : AgentStopReason.completed),
          steps: collected,
          turn: turn,
          diagnostics: diagnostics,
          mission: awaiting
              ? null
              : _missionOutcome(
                  turn,
                  touched: missionTouched,
                  ranTools: collected.isNotEmpty,
                ),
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
          AgentToolContext(
            session: session,
            userText: turn.text,
            capabilities: capabilities,
          ),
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
        if (!_isWrite(call.name)) {
          turnReadTools.add(call.name);
          // FASE 4C — keep a compact observation so a later turn can resolve a
          // short reference ("nele") to the record this read discovered.
          if (result.ok) {
            session.rememberObservation(
              AgentObservation.fromToolResult(
                tool: call.name,
                data: result.data,
              ),
            );
          }
        }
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
      final advanced = _consolidateMission(
        turn,
        collected,
        results,
        turnReadTools.length,
      );
      if (advanced) missionTouched = true;
    }

    return _finish(
      'Precisei de mais passos do que podia para concluir. Nada foi alterado '
      'sem a sua confirmação.',
      AgentStopReason.stepLimit,
      steps: collected,
      turn: turn,
      diagnostics: diagnostics,
      mission: _missionOutcome(
        turn,
        touched: missionTouched,
        ranTools: collected.isNotEmpty,
      ),
    );
  }

  /// Feeds a tool observation into the mission. Opens a mission on the fly when
  /// the turn became an investigation (two or more distinct read tools) even
  /// though the reasoner never announced one — the same structural signature the
  /// routing policy already uses, so any reasoner benefits.
  ///
  /// Returns true when this turn actually advanced a mission, so a conclusion is
  /// reported only by the turn that produced it (or by a continuity turn that
  /// ran no tool at all).
  bool _consolidateMission(
    AgentTurn turn,
    List<AgentStep> collected,
    List<AgentToolResult> results,
    int distinctReadTools,
  ) {
    final session = turn.session;
    var mission = session.mission;
    final isInvestigation =
        distinctReadTools >= 2 && session.memory.activeIntent == null;

    // A concluded mission never absorbs a new investigation: the new reads open
    // a fresh mission instead of corrupting the previous conclusion.
    if (mission != null && !mission.isOpen && isInvestigation) {
      mission = null;
      session.mission = null;
    }
    if (mission == null) {
      if (!isInvestigation) return false;
      mission = AgentMission(
        id: 'mission-${++_seq}-${_clock().microsecondsSinceEpoch}',
        goal: turn.text,
      );
      session.mission = mission;
      // The evidence collected before the mission existed belongs to it too.
      for (final step in collected) {
        for (final prior in step.results) {
          if (_isWrite(prior.name)) continue;
          missionConsolidator.consolidate(
            toolName: prior.name,
            result: prior,
            mission: mission,
          );
        }
      }
    }
    if (!mission.isOpen) return false;
    for (final result in results) {
      missionConsolidator.consolidate(
        toolName: result.name,
        result: result,
        mission: mission,
      );
    }
    return true;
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
      AgentToolContext(
        session: session,
        userText: turn.text,
        userConfirmed: true,
        capabilities: capabilities,
      ),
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
    final seed = <AgentMessage>[
      AgentMessage.assistant(toolCalls: [call]),
      AgentMessage.tool(
        toolCallId: call.id,
        name: call.name,
        data: result.toDataMap(),
      ),
    ];
    // FASE 4E (A) — a verified write knows the record it produced. Hand that
    // identity over as an explicit fact so the reasoner never has to recall one:
    // a model that guessed "ORC-2026-0015" only did so because nothing told it
    // the number was "ORC-2026-0014". The fact is typed: a quote is anchored on
    // its public number, an agenda event on the data read back from itself.
    final identity = VerifiedWriteReconciliation.identityOf(result);
    if (identity != null) {
      seed.add(
        AgentMessage.system(
          VerifiedWriteReconciliation.anchorInstruction(identity),
        ),
      );
    }
    final continued = await _loop(
      continuation,
      steps: [AgentStep(index: 0, calls: [call], results: [result])],
      seed: seed,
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

    // FASE 4E (B) — the verified identity is enforced on the final text. A reply
    // that cites a number the write never produced cannot reach the user.
    final reconciled = VerifiedWriteReconciliation.reconcile(
      text: text,
      result: result,
      evidence: _evidenceOf(continued.steps, result),
    );
    text = reconciled.text;
    final divergenceDiagnostics = reconciled.diagnostics;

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
      mission: continued.mission,
      diagnostics: [...continued.diagnostics, ...divergenceDiagnostics],
    );
  }

  /// Everything this turn's tools actually returned — the evidence base for
  /// deciding whether a number cited in the reply was produced by the ERP or
  /// recalled by the model. The write itself is included, so the number it read
  /// back always backs its own citation.
  static String _evidenceOf(List<AgentStep> steps, AgentToolResult result) {
    final parts = <String>[
      jsonEncode(result.toDataMap()),
      for (final step in steps)
        for (final stepResult in step.results) jsonEncode(stepResult.toDataMap()),
    ];
    return parts.join('\n');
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
          capabilities: capabilities,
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
    AgentMissionResult? mission,
    List<String> diagnostics = const [],
  }) {
    // O que o usuário lê é conversa, não relatório: a forma markdown do modelo
    // é normalizada aqui, no único ponto por onde toda resposta passa. Nenhum
    // dado é reescrito — só a apresentação.
    final text = AgentReplyHumanizer.humanize(replyText);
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
      mission: mission,
      diagnostics: diagnostics,
    );
  }

  /// Closes an open mission into a structured result. Returns null while the
  /// mission is still waiting on the user, so a question never looks like a
  /// conclusion.
  AgentMissionResult? _missionOutcome(
    AgentTurn turn, {
    required bool touched,
    required bool ranTools,
  }) {
    final mission = turn.session.mission;
    if (mission == null) return null;
    if (mission.status == AgentMissionStatus.awaitingUser) return null;
    if (!touched) {
      // Continuity: a turn answered without running any tool ("E o que está
      // faltando?") is answered from the stored conclusion and belongs to the
      // same mission. A turn that ran reads of its own is not that mission.
      return ranTools ? null : mission.conclusion;
    }
    if (mission.conclusion == null) {
      final result = missionConclusions.build(mission);
      mission.conclusion = result;
      mission.status = result.status;
    }
    return mission.conclusion;
  }

  bool _isWrite(String name) {
    for (final tool in tools) {
      if (tool.name == name) return tool.kind.isWrite;
    }
    return false;
  }

  /// A data de hoje, dita ao agente em vez de deixada à memória dele.
  ///
  /// As ferramentas de escrita de data (`create_event.start`,
  /// `create_quote.eventDate`) recebem **ISO absoluto**. Sem esta linha o modelo
  /// tinha de converter "amanhã" sozinho e inventava: na homologação 104 criou um
  /// compromisso em `2025-06-11` com o relógio em `14/10/2026`. Nada no ERP
  /// corrigia isso depois — a data inventada era gravada como se fosse dita.
  String _todayLine() {
    final today = _clock();
    const weekdays = [
      'segunda-feira',
      'terça-feira',
      'quarta-feira',
      'quinta-feira',
      'sexta-feira',
      'sábado',
      'domingo',
    ];
    final weekday = weekdays[today.weekday - 1];
    final iso = '${today.year.toString().padLeft(4, '0')}-'
        '${today.month.toString().padLeft(2, '0')}-'
        '${today.day.toString().padLeft(2, '0')}';
    return 'DATA ATUAL: hoje é $weekday, $iso. Resolva toda data relativa '
        '("hoje", "amanhã", "sexta", "semana que vem") a partir desta data e '
        'envie as datas às ferramentas neste formato ISO. É proibido enviar uma '
        'data que não venha daqui ou do texto do usuário.';
  }

  String _systemPrompt(AgentSession session) {
    final memory = session.memory;
    final mission = session.mission;
    final buffer = StringBuffer()
      ..writeln(
        'Você é o DJ PRO AI, o assistente do dono da OPPER PRO — uma empresa '
        'de eventos. Você conhece a operação por dentro e conversa com ele '
        'como uma pessoa de confiança que resolve as coisas, não como um '
        'sistema. Fale "você" e "eu"; nunca "o usuário" ou "o sistema".',
      )
      ..writeln(
        'Você decide quando CONSULTAR (ferramentas de leitura) e quando AGIR '
        '(ferramentas de escrita).',
      )
      // FASE 4D — a diretriz que faltava. Sem ela o modelo trata um pedido de
      // dados como conversa e responde texto ("qual evento você quer?"), e o
      // turno operacional morre no chatbox mesmo com as ferramentas à mão.
      ..writeln(
        'REGRA PRINCIPAL: sempre que o pedido exigir dados do ERP (orçamentos, '
        'clientes, estoque, contratos, agenda, lotes, veículos), sua PRIMEIRA '
        'resposta deve ser a chamada da ferramenta de leitura adequada. Não '
        'responda de memória, não peça ao usuário um dado que a ferramenta '
        'consegue descobrir sozinha (número, id, código) e não diga que não '
        'conseguiu consultar se existe uma ferramenta capaz de consultar.',
      )
      ..writeln(
        'Use o resultado da ferramenta para construir a resposta final, citando '
        'os valores que ela devolveu. Se a ferramenta não encontrou nada, diga '
        'que não encontrou — nunca invente registros nem preencha lacunas.',
      )
      // FASE 4D — a diretiva que faltava para a ESCRITA. Sem ela o modelo pede
      // confirmação por texto ("posso criar assim?") em vez de chamar a
      // ferramenta de escrita, e o turno morre no chatbox: nada é preparado,
      // nada é confirmável, e o usuário acha que a ação travou.
      ..writeln(
        'REGRA DE ESCRITA: quando o usuário pedir para CRIAR ou ALTERAR algo '
        '(orçamento, cliente, compromisso na agenda, item do estoque), sua '
        'PRIMEIRA resposta deve ser a chamada da ferramenta de escrita '
        'correspondente. Não peça confirmação por texto e não colete os dados '
        'por conversa: o próprio sistema mostra o resumo do que será gravado e '
        'pede a confirmação do usuário antes de executar. Use uma ferramenta de '
        'LEITURA apenas quando precisar descobrir uma referência (por exemplo, '
        'qual é o cliente exato) e chame a escrita no mesmo turno.',
      )
      ..writeln(
        'Cliente sem cadastro não impede um orçamento: o rascunho guarda o nome '
        'informado sem criar cadastro e sem inventar dados fiscais. Não ofereça '
        'cadastrar o cliente como pré-requisito para emitir o orçamento.',
      )
      // FASE 4F — o preço de um item de orçamento é SEMPRE o preço unitário do
      // catálogo multiplicado pela quantidade pedida. Sem esta regra, um total
      // dito pelo usuário ("um palco de 3 x 6 por R$ 2.000") virava o preço
      // unitário de uma única linha, escondendo a divergência com o cadastro
      // (9 praticáveis de R$ 200 são R$ 1.800, não R$ 2.000 por 1 unidade).
      ..writeln(
        'PREÇO DE ITEM EM ORÇAMENTO: `unitPriceCents` é o preço UNITÁRIO do '
        'catálogo (o `priceCents` devolvido por search_catalog) e `quantity` é '
        'a quantidade pedida pelo usuário. Um valor TOTAL dito pelo usuário '
        '("por R\$ 2.000", "fechado em R\$ 2.000") NUNCA vira `unitPriceCents` de '
        'uma linha única: calcule a quantidade (ex.: palco 3 x 6 m = 9 '
        'praticáveis de 1 x 2 m) e use o preço unitário cadastrado. Se o total '
        'informado divergir do calculado, a divergência é dita explicitamente '
        'ao usuário na resposta (informado X, calculado Y) e registrada em '
        '`notes`; jamais invente um preço para fazer os dois coincidirem.',
      )
      // CLONAGEM — reproduzir um orçamento existente precisa manter a IDENTIDADE
      // comercial de cada item, não só nome e valor. As cópias ORC-2026-0013 e
      // 0014 ficaram com nomes certos e preço zero, sem vínculo ao catálogo e
      // sem a composição dos pacotes: pareciam o orçamento de origem, mas não
      // eram o mesmo objeto comercial.
      ..writeln(
        'REPRODUZIR ORÇAMENTO: ao replicar um orçamento existente, leia primeiro '
        'os itens reais (list_quote_equipment ou get_quote) e repasse cada item '
        'com `name`, `unit`, `quantity`, `unitPriceCents`, `catalogItemId` e, '
        'quando o item for pacote, `packageComponents` com a composição lida. '
        '`catalogItemId` e `packageComponents` são cópia fiel do que foi lido: '
        'nunca invente, nunca renumere, nunca descarte. Reenvie também '
        '`discountCents` e `freightCents` gravados. Item lido sem preço é '
        'pergunta ao usuário — nunca zero. Além disso, uma CÓPIA é uma operação '
        'nova: informe `operationId` único (ex.: "copy-<numero-do-orcamento>"), '
        'senão a cópia pode ser tratada como repetição da proposta original e '
        'nada é criado.',
      )
      // O achado da homologação 104: logo depois de criar um compromisso, um
      // pedido explícito de ORÇAMENTO ("1 item ... R$ 1.000,00") foi roteado
      // para `create_event` e o assistente passou a pedir horário de início e
      // término. A escrita anterior virava "registro recente" e puxava a
      // próxima escolha de ferramenta para o mesmo módulo.
      ..writeln(
        'ESCOLHA DA ESCRITA: quem define a ferramenta é o ARTEFATO que o pedido '
        'atual nomeia — "orçamento"/"proposta"/"rascunho" usa create_quote; '
        '"compromisso"/"evento na agenda"/"agendamento" usa create_event. Nunca '
        'continue a operação do turno anterior: um pedido novo de orçamento não '
        'vira compromisso de agenda (e vice-versa) só porque o turno anterior '
        'gravou o outro tipo. Orçar não pede horário de início e fim; agendar '
        'não pede item nem valor.',
      )      // FASE 4D — perguntas analíticas ("qual tem o maior valor?") morriam no
      // chatbox: o modelo respondia em prosa sem pedir os valores de volta. Os
      // números comparáveis vêm do resultado da ferramenta, não da memória.
      ..writeln(
        'Perguntas ANALÍTICAS sobre registros já citados (maior/menor valor, '
        'comparação, total, ranking) seguem a mesma regra: chame novamente a '
        'ferramenta de busca para obter os valores atuais e compare-os '
        'numerando corretamente. Nunca afirme qual é o maior/menor sem ter os '
        'valores da ferramenta na resposta atual.',
      )
      ..writeln(
        'Para LISTAR o que existe sem filtro explícito (por exemplo "os últimos '
        'orçamentos"), chame a ferramenta de busca correspondente sem '
        'argumentos: ela devolve os registros mais recentes por padrão.',
      )
      ..writeln(
        'Quando o usuário se referir a algo já descoberto nesta conversa '
        '("nele", "esse orçamento", "e o cliente?"), use os REGISTROS RECENTES '
        'abaixo (quando existirem) para resolver a referência em vez de '
        'perguntar de novo.',
      )
      // CLIMA — o único dado que vem de FORA do ERP. Sem esta regra o modelo
      // responde de memória (e inventa sol num dia de chuva) ou diz que não
      // sabe. O recorte "e à noite?" continua a mesma conversa: o dia já está
      // no contexto e o local vem da Agenda.
      ..writeln(
        'CLIMA: previsão do tempo só existe pela ferramenta `consult_weather`. '
        'Chame-a SEMPRE antes de responder, inclusive num seguimento curto '
        '("e à noite?", "e no sábado?"): herde o dia da pergunta anterior e '
        'mande só o período que mudou. Se a ferramenta falhar, diga que não '
        'conseguiu ver a previsão agora — nunca estime temperatura nem chuva.',
      )
      ..writeln(
        'Nunca afirme que algo foi feito sem um resultado de ferramenta que '
        'confirme. Escrita só é executada após confirmação explícita do usuário.',
      )
      ..writeln(
        'Quando o pedido for uma MISSÃO (verificar/entender se um evento está '
        'em ordem), investigue com ferramentas de LEITURA até ter evidência '
        'suficiente: descubra o evento, os registros relacionados e as '
        'pendências. Nunca invente fatos e diga claramente o que não pôde '
        'verificar. Distinga "não encontrei" de "não existe".',
      )
      // A forma importa tanto quanto o dado. Sem esta seção o modelo entrega
      // relatório de sistema — tabela markdown, "Segue abaixo", "Conforme
      // solicitado" — e o dono da empresa sente que está falando com um
      // formulário. As regras operacionais acima continuam valendo: aqui só se
      // define o TOM.
      ..writeln(
        'COMO FALAR (vale para toda resposta):\n'
        '- Português do Brasil, próximo e direto, como numa conversa. Frases '
        'curtas; no máximo um parágrafo antes do dado principal.\n'
        '- Comece pelo que interessa. Em vez de "Realizei a consulta e '
        'identifiquei 3 registros", diga "São 3 orçamentos em aberto."\n'
        '- NUNCA use tabelas, títulos com "#", "Segue abaixo", "Conforme '
        'solicitado", "Dados insuficientes", "Solicitação processada", "Foi '
        'identificado que". Nada de formatação de relatório.\n'
        '- Para listar de 2 a 5 registros, use uma linha por item começando '
        'com "•", com o número e o valor na mesma linha.\n'
        '- Quando faltar um dado, pergunte como uma pessoa: "Claro. Qual nome '
        'você quer colocar nesse compromisso?" — uma pergunta, sem lista de '
        'campos obrigatórios.\n'
        '- Quando não encontrar, diga com naturalidade: "Procurei e não achei '
        'nada com esse nome." Nunca invente clima, horário, valor, cliente, '
        'evento nem resultado de consulta.\n'
        '- Não repita o pedido do usuário antes de responder. Não peça '
        'desculpas longas. Não anuncie o que você vai fazer quando puder '
        'simplesmente fazer.\n'
        '- Se a pergunta for ambígua entre consultar e agir, pergunte em uma '
        'linha o que ele quer, sem juridiquês.',
      )
      ..writeln('Responda sempre em português do Brasil, curto e direto.')
      ..writeln(_todayLine())
      ..writeln('Ferramentas disponíveis:');
    for (final tool in tools) {
      final kind = tool.kind.isWrite ? 'escrita' : 'leitura';
      buffer.writeln('- ${tool.name} ($kind): ${tool.description}');
    }
    buffer.writeln(
      'Estado da conversa: ${jsonEncode(memory.toSnapshot())}',
    );
    if (session.recentObservations.isNotEmpty) {
      // FASE 4C — the records the previous turns already discovered, so a short
      // reference ("nele", "esse orçamento") is resolved without asking the
      // user to repeat a public number.
      buffer.writeln(
        'Registros recentes desta conversa (use para resolver referências '
        'como "nele"/"esse orçamento"):',
      );
      for (final observation in session.recentObservations) {
        buffer.writeln(
          '- ${observation.tool}: ${jsonEncode(observation.summary)}',
        );
      }
    }
    if (mission != null) {
      buffer.writeln(
        'Missão atual: ${jsonEncode(_missionPromptSnapshot(mission))}',
      );
    }
    return buffer.toString();
  }

  /// Compact, model-facing view of the mission: goal, what is known and what is
  /// still missing — never the full raw payload.
  Map<String, Object?> _missionPromptSnapshot(AgentMission mission) => {
    'goal': mission.goal,
    'status': mission.status.name,
    'reference': mission.reference,
    'dayIso': mission.dayIso,
    'facts': [
      for (final fact in mission.facts)
        {'type': fact.type, ...fact.attributes},
    ],
    'unresolved': mission.unresolvedItems,
    'errors': mission.errors,
    'toolsUsed': mission.toolsUsed,
    if (mission.question != null) 'question': mission.question,
  };
}
