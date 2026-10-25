import 'dart:convert';

import '../../domain/agent_core/agent_core.dart';
import '../../utils/assistant_text_normalizer.dart';
import 'agent_agenda_slot_parser.dart';
import 'agent_erp_write_parser.dart';
import 'agent_mission_planner.dart';

/// FASE 1 — deterministic offline reasoner.
///
/// It is the **fallback brain** used when the secure backend is not configured
/// (and by the deterministic acceptance tests). Its decision is structural —
/// date/time signals + a place phrase + the remaining content, plus the
/// conversation's open intent — never a list of example sentences.
///
/// The production brain is [DeepSeekAgentReasoner], which uses native tool
/// calling; both satisfy the same [AgentReasoner] port, so the loop, the Write
/// Guard, the executor and the verification are identical.
class DeterministicAgentReasoner implements AgentReasoner {
  DeterministicAgentReasoner({
    DateTime Function()? clock,
    AgentAgendaSlotParser? parser,
  }) : _parser = parser ?? AgentAgendaSlotParser(clock: clock) {
    _missionPlanner = AgentMissionPlanner(parser: _parser);
  }

  static const String createEventTool = 'create_event';

  /// FASE 2 — mission tools (multi-module).
  static const String queryAgendaTool = 'query_agenda';
  static const String findQuoteTool = 'find_quote';
  static const String listQuoteEquipmentTool = 'list_quote_equipment';
  static const String checkEquipmentTool = 'check_equipment_availability';
  static const String checkContractTool = 'check_event_contract';

  /// FASE 3 — operational write tools.
  static const String createClientTool = 'create_client';
  static const String updateClientTool = 'update_client';
  static const String updateEquipmentTool = 'update_equipment';
  static const String searchClientTool = 'search_client';

  /// FASE 2 — open missions, stored in [AgentIntentMemory.activeIntent].
  static const String equipmentMission = 'mission.event_equipment';
  static const String contractMission = 'mission.event_contract';

  /// FASE 2.1 — a turn that asks for both verifications in one breath
  /// ("confere o contrato e os equipamentos do casamento"). Detected from the
  /// two cues together, never from a sentence.
  static const String combinedMission = 'mission.event_contract_equipment';

  /// Cues that turn a plain read into a multi-module mission. Structural, not a
  /// sentence list: a resource/contract topic plus an event anchor.
  static const Set<String> _equipmentCues = {
    'equipament',
    'estoque',
    'inventario',
  };
  static const Set<String> _contractCues = {'contrato'};

  final AgentAgendaSlotParser _parser;

  /// FASE 4A — the structural mission planner (goal detection + next best step).
  late final AgentMissionPlanner _missionPlanner;

  /// FASE 3 — structural write-intent extractor (clients / inventory).
  final AgentErpWriteParser _writeParser = const AgentErpWriteParser();
  int _seq = 0;

  /// The message carrying the conversational outcome: the last one that is not a
  /// system note. Anchoring facts about a verified write are appended as system
  /// messages, so the outcome can no longer be assumed to be at the very end.
  static AgentMessage? _outcomeMessage(List<AgentMessage> messages) {
    for (final message in messages.reversed) {
      if (message.role != AgentRole.system) return message;
    }
    return null;
  }

  @override
  Future<AgentReasonerResponse> complete(AgentReasonerRequest request) async {
    final memory = request.memory ?? AgentIntentMemory();
    final messages = request.messages;

    // O desfecho conversacional é a última mensagem que NÃO é uma nota de
    // sistema. Fatos de ancoragem de uma escrita verificada são anexados como
    // mensagens de sistema, e uma delas ao final não pode esconder o resultado
    // da ferramenta que diz o que realmente aconteceu — sem isso o turno volta a
    // planejar do zero e pergunta de novo por dados que já foram gravados.
    final outcome = _outcomeMessage(messages);
    if (outcome != null && outcome.role.isTool) {
      // FASE 4A — the open read-only mission owns the next step.
      final open = request.mission;
      if (open != null && open.isOpen) {
        return _missionPlanner.nextStep(mission: open, request: request);
      }
      final mission = memory.activeIntent;
      if (mission == equipmentMission ||
          mission == contractMission ||
          mission == combinedMission) {
        return _missionStep(request, mission!);
      }
      final write = _afterErpWrite(request, memory);
      if (write != null) return write;
      return _afterToolResult(outcome, memory);
    }

    final writeStep = _erpWriteStep(request, memory);
    if (writeStep != null) return writeStep;

    // FASE 4A — continue an open mission that was waiting on the user.
    final openMission = request.mission;
    if (openMission != null &&
        openMission.status == AgentMissionStatus.awaitingUser) {
      _missionPlanner.refine(
        mission: openMission,
        text: request.lastUserText,
      );
      return _missionPlanner.nextStep(
        mission: openMission,
        request: request,
      );
    }

    // FASE 4A — a new investigation goal opens a mission. The mission state is
    // handed to the engine, which adopts it for the conversation.
    final goal = _missionPlanner.parseGoal(request.lastUserText);
    if (goal != null) {
      memory.activeIntent = null;
      memory.slots = {};
      final opened = _missionPlanner.open(goal, id: 'mission-${++_seq}');
      return _withMission(
        _missionPlanner.nextStep(mission: opened, request: request),
        opened,
      );
    }

    // FASE 4A — a follow-up about an already-concluded mission is answered from
    // the stored conclusion, never by a fresh investigation.
    if (openMission != null &&
        _missionPlanner.isFollowUp(request.lastUserText, openMission)) {
      return AgentReasonerResponse(
        content: _missionPlanner.answerFollowUp(
          request.lastUserText,
          openMission,
        ),
      );
    }

    final parsed = _parser.parse(request.lastUserText);

    final mission = _detectMission(request.lastUserText);
    if (mission != null) {
      memory.activeIntent = mission;
      memory.slots = {};
      return _missionStep(request, mission);
    }

    // An open creation keeps its intent across turns — even when the new turn
    // says "buscar", which is not a creation verb but is clearly part of the
    // same request. An unambiguous consultation ("O que tenho amanhã?") is the
    // exception: it is answered as a read, and the draft simply stays pending.
    if (memory.activeIntent == createEventTool && !parsed.isClearRead) {
      memory.mergeSlots(parsed.slots.toMemorySlots());
      final slots = AgentAgendaSlots.fromMemory(memory.slots);
      return _tool(createEventTool, slots.toToolArguments());
    }

    if (parsed.isAction) {
      memory.beginIntent(createEventTool);
      memory.mergeSlots(parsed.slots.toMemorySlots());
      final slots = AgentAgendaSlots.fromMemory(memory.slots);
      if (slots.hasDay && slots.hasStart) {
        return _checkAvailability(slots);
      }
      // Not enough to check availability yet: ask exactly what is missing
      // through the write tool's own preparation stage.
      return _tool(createEventTool, slots.toToolArguments());
    }

    if (parsed.isRead) {
      final slots = parsed.slots;
      if (parsed.wantsAvailability && slots.hasDay) {
        return _tool('check_availability', {'date': slots.dayIso});
      }
      return _tool('query_agenda', {
        if (slots.dayIso != null) 'dateFrom': slots.dayIso,
        if (slots.dayIso != null) 'dateTo': slots.dayIso,
      });
    }

    return AgentReasonerResponse(content: _casualReply());
  }

  // -------------------------------------------------------------- tool calls

  AgentReasonerResponse _checkAvailability(AgentAgendaSlots slots) {
    final start = slots.start!;
    final end = slots.end ?? start.add(const Duration(minutes: 60));
    return _tool('check_availability', {
      'date': slots.dayIso,
      'periodStart': _iso(start),
      'periodEnd': _iso(end),
    });
  }

  AgentReasonerResponse _tool(String name, Map<String, Object?> arguments) =>
      AgentReasonerResponse(
        toolCalls: [
          AgentToolCall(
            id: 'local-$name-${++_seq}',
            name: name,
            arguments: arguments,
          ),
        ],
      );

  /// FASE 4A — hands the newly opened mission to the engine, preserving the
  /// step the planner already decided.
  AgentReasonerResponse _withMission(
    AgentReasonerResponse response,
    AgentMission mission,
  ) => AgentReasonerResponse(
    content: response.content,
    toolCalls: response.toolCalls,
    error: response.error,
    finishReason: response.finishReason,
    usage: response.usage,
    mission: mission,
  );

  // ------------------------------------------------------- FASE 3 write flow

  /// Plans the first step of a clients/inventory write from the user turn, or
  /// null when the turn is not one of those commands. Continuations of an open
  /// intent (slot filling across turns) are handled here too, so the context is
  /// never lost.
  AgentReasonerResponse? _erpWriteStep(
    AgentReasonerRequest request,
    AgentIntentMemory memory,
  ) {
    final text = request.lastUserText;
    final open = memory.activeIntent;

    if (open == createClientTool) {
      final name =
          AgentErpWriteParser.extractName(text) ??
          AgentErpWriteParser.extractBareName(text);
      if (name == null) return null;
      memory.mergeSlots({'name': name});
      return _tool(createClientTool, memory.slots);
    }

    if (open == updateClientTool || open == updateEquipmentTool) {
      final tool = open!;
      final intent = _writeParser.parse(text);
      if (intent != null && intent.tool == tool) {
        memory.mergeSlots(intent.arguments);
      } else {
        final bare = AgentErpWriteParser.extractBareName(text);
        if (bare == null) return null;
        memory.mergeSlots({
          tool == updateClientTool
              ? 'clientNameContains'
              : 'equipmentNameContains': bare,
        });
      }
      return _tool(tool, memory.slots);
    }

    final intent = _writeParser.parse(text);
    if (intent == null) return null;
    memory.beginIntent(intent.tool);
    memory.mergeSlots(intent.arguments);

    // Update resolution is a READ: locate the exact client before proposing an
    // alteration. The write only happens after the target is confirmed.
    if (intent.tool == updateClientTool) {
      final target = memory.slots['clientNameContains'];
      if (target == null) return _tool(updateClientTool, memory.slots);
      return _tool(searchClientTool, {'nameContains': target});
    }
    return _tool(intent.tool, memory.slots);
  }

  /// Continues a clients/inventory write from a tool result, or null when the
  /// result does not belong to one of those flows.
  AgentReasonerResponse? _afterErpWrite(
    AgentReasonerRequest request,
    AgentIntentMemory memory,
  ) {
    final last = _outcomeMessage(request.messages) ?? request.messages.last;
    final tool = last.name ?? '';
    final envelope = _decode(last.content);
    final data = envelope['data'];

    // Target resolution for an update: a READ result decides whether the write
    // can be proposed at all.
    if (memory.activeIntent == updateClientTool && tool == searchClientTool) {
      final reference = memory.slots['clientNameContains'];
      final records = data is Map ? data['records'] : null;
      if (records is List && records.isNotEmpty) {
        return _tool(updateClientTool, memory.slots);
      }
      memory.clear();
      final suffix = reference == null ? '' : ' com esse nome ("$reference")';
      return AgentReasonerResponse(
        content:
            'Não encontrei nenhum cliente$suffix no cadastro. Nada foi '
            'alterado. Pode me dizer o nome exato?',
      );
    }

    switch (tool) {
      case createClientTool:
      case updateClientTool:
        memory.clear();
        return _clientWriteConclusion(tool, envelope);
      case updateEquipmentTool:
        memory.clear();
        return _equipmentWriteConclusion(envelope);
    }
    return null;
  }

  AgentReasonerResponse _clientWriteConclusion(
    String tool,
    Map<String, Object?> envelope,
  ) {
    final ok = envelope['ok'] == true && envelope['verified'] == true;
    final data = envelope['data'];
    final record = data is Map ? data['record'] : null;
    final name = (record is Map ? record['name'] : null)?.toString().trim();

    if (ok) {
      final label = (name == null || name.isEmpty) ? 'O cliente' : 'Cliente $name';
      return AgentReasonerResponse(
        content: tool == createClientTool
            ? '$label foi cadastrado e confirmado no sistema.'
            : 'Pronto! Os dados de ${name ?? 'o cliente'} foram atualizados e '
                  'confirmados no sistema.',
      );
    }

    if (envelope['mutatesErp'] == true) {
      return AgentReasonerResponse(
        content:
            'A alteração chegou a ser enviada, mas não consegui confirmar no '
            'cadastro (${_writeError(envelope)}). Confira antes de contar com '
            'ela.',
      );
    }
    return AgentReasonerResponse(
      content:
          'Não consegui concluir essa operação no cliente (${_writeError(envelope)}). '
          'Nada foi alterado.',
    );
  }

  AgentReasonerResponse _equipmentWriteConclusion(
    Map<String, Object?> envelope,
  ) {
    final ok = envelope['ok'] == true && envelope['verified'] == true;
    final data = envelope['data'];
    final record = data is Map ? data['record'] : null;
    final name = (record is Map ? record['name'] : null)?.toString().trim();

    if (ok) {
      return AgentReasonerResponse(
        content:
            'O item "${name ?? 'do estoque'}" foi atualizado e confirmado no '
            'estoque.',
      );
    }
    if (envelope['mutatesErp'] == true) {
      return AgentReasonerResponse(
        content:
            'A alteração do estoque foi enviada, mas não consegui confirmar '
            '(${_writeError(envelope)}). Confira antes de contar com ela.',
      );
    }
    return AgentReasonerResponse(
      content:
          'Não consegui atualizar o estoque (${_writeError(envelope)}). '
          'Nada foi alterado.',
    );
  }

  static String _writeError(Map<String, Object?> envelope) {
    final raw = envelope['error']?.toString();
    return switch (raw) {
      null || '' => 'o sistema não confirmou a operação',
      'write_not_verified' => 'não consegui confirmar a gravação no cadastro',
      'write_failed' => 'houve um erro ao gravar',
      'write_not_completed' => 'a operação não foi concluída',
      _ => raw,
    };
  }

  // ------------------------------------------------------- mission planning

  /// Structural mission detection: a resource/contract topic plus an event
  /// anchor (a day, an agenda noun or a name). Never a sentence match.
  String? _detectMission(String text) {
    final folded = _fold(text);
    if (folded.isEmpty) return null;
    final parsed = _parser.parse(text);
    final hasAnchor =
        parsed.slots.dayIso != null ||
        parsed.slots.hasTitle ||
        _containsAny(folded, const {
          'evento',
          'agenda',
          'casamento',
          'show',
          'festa',
          'aniversario',
        });
    if (!hasAnchor) return null;

    if (_containsAny(folded, _equipmentCues)) {
      final wantsContract = _containsAny(folded, _contractCues);
      return wantsContract ? combinedMission : equipmentMission;
    }
    if (_containsAny(folded, _contractCues)) return contractMission;
    return null;
  }

  /// Plans the next step of an open mission from the results already collected.
  /// The next tool is chosen from **what came back**, so a missing quote or an
  /// empty agenda terminates the mission instead of guessing.
  AgentReasonerResponse _missionStep(
    AgentReasonerRequest request,
    String mission,
  ) {
    final memory = request.memory ?? AgentIntentMemory();
    final results = _toolResults(request.messages);
    final parsed = _parser.parse(request.lastUserText);
    final day = parsed.slots.dayIso;
    final title = parsed.slots.title;

    // Step 1 — consult the agenda to locate the event.
    if (!results.containsKey(queryAgendaTool)) {
      return _tool(queryAgendaTool, {
        'dateFrom': ?day,
        'dateTo': ?day,
        if (day == null && title != null) 'titleContains': title,
      });
    }

    // Step 2 — find the quote behind that event.
    final quotes = results[findQuoteTool];
    if (quotes == null) {
      return _tool(findQuoteTool, {
        'dateFrom': ?day,
        'dateTo': ?day,
        if (day == null && title != null) 'eventContains': title,
      });
    }
    final records = quotes['records'];
    if (records is! List || records.isEmpty) {
      memory.activeIntent = null;
      return AgentReasonerResponse(
        content:
            'Consultei a agenda e não encontrei um orçamento vinculado a esse '
            'evento, então não consegui verificar ${_missingPhrase(mission)}.',
      );
    }
    final quote = (records.first as Map).cast<String, Object?>();
    final quoteNumber = quote['quoteNumber']?.toString();

    final wantsEquipment =
        mission == equipmentMission || mission == combinedMission;
    final wantsContract =
        mission == contractMission || mission == combinedMission;

    // Equipment leg: demand first, then the real availability snapshot.
    if (wantsEquipment) {
      final demand = results[listQuoteEquipmentTool];
      if (demand == null) {
        return _tool(listQuoteEquipmentTool, {'quoteNumber': ?quoteNumber});
      }
      final names = _equipmentNames(demand);
      if (names.isNotEmpty && !results.containsKey(checkEquipmentTool)) {
        return _tool(checkEquipmentTool, {'equipmentNames': names.join(', ')});
      }
      if (names.isEmpty && !wantsContract) {
        memory.activeIntent = null;
        return AgentReasonerResponse(
          content:
              'O orçamento ${quoteNumber ?? ''} não tem equipamentos previstos, '
              'então não há estoque a verificar.',
        );
      }
    }

    // Contract leg.
    if (wantsContract && !results.containsKey(checkContractTool)) {
      return _tool(checkContractTool, {'quoteNumber': ?quoteNumber});
    }

    memory.activeIntent = null;
    final equipmentEnvelope = results[checkEquipmentTool];
    final contractEnvelope = results[checkContractTool];
    if (wantsEquipment && wantsContract && equipmentEnvelope != null) {
      return AgentReasonerResponse(
        content: _combinedConclusion(
          quote: quote,
          availability: equipmentEnvelope,
          hasEquipment: _equipmentNames(
            results[listQuoteEquipmentTool] ?? const {},
          ).isNotEmpty,
          contract: contractEnvelope,
        ),
      );
    }
    if (wantsContract && contractEnvelope != null) {
      return AgentReasonerResponse(
        content: _contractConclusion(quote, contractEnvelope),
      );
    }
    return AgentReasonerResponse(
      content: _equipmentConclusion(quote, results[checkEquipmentTool] ?? {}),
    );
  }

  /// What a mission failed to verify, said from its own scope.
  static String _missingPhrase(String mission) => switch (mission) {
    contractMission => 'o contrato',
    combinedMission => 'o contrato nem os equipamentos',
    _ => 'os equipamentos',
  };

  /// Conclusion for the turn that asked for both verifications at once.
  String _combinedConclusion({
    required Map<String, Object?> quote,
    required Map<String, Object?> availability,
    required bool hasEquipment,
    required Map<String, Object?>? contract,
  }) {
    final equipmentText = hasEquipment
        ? _equipmentConclusion(quote, availability)
        : 'O orçamento não tem equipamentos previstos.';
    final contractText = _contractConclusion(quote, contract ?? const {});
    return '$equipmentText $contractText';
  }

  String _equipmentConclusion(
    Map<String, Object?> quote,
    Map<String, Object?> availability,
  ) {
    final event = quote['eventName']?.toString() ?? 'esse evento';
    final ready = availability['ready'] == true;
    final missing = _stringList(availability['missing']);
    final items = availability['items'];
    final names = <String>[];
    if (items is List) {
      for (final raw in items) {
        if (raw is Map) {
          final name = raw['equipmentName']?.toString().trim();
          if (name != null && name.isNotEmpty) names.add(name);
        }
      }
    }
    if (ready) {
      return 'Sim. Os equipamentos previstos para $event estão disponíveis: '
          '${names.join(', ')}.';
    }
    final available = names.where((n) => !missing.contains(n)).toList();
    final buffer = StringBuffer(
      'Atenção: para $event, ${missing.length == 1 ? 'falta' : 'faltam'} '
      '${missing.join(', ')}.',
    );
    if (available.isNotEmpty) {
      buffer.write(
        ' Os demais itens estão disponíveis: ${available.join(', ')}.',
      );
    }
    return buffer.toString();
  }

  String _contractConclusion(
    Map<String, Object?> quote,
    Map<String, Object?> envelope,
  ) {
    final event = quote['eventName']?.toString() ?? 'esse evento';
    if (envelope['found'] != true) {
      return 'Não há contrato vinculado a $event ainda.';
    }
    final status = envelope['status']?.toString() ?? 'desconhecido';
    final number = envelope['contractNumber']?.toString() ?? '';
    return 'O contrato de $event é $number e está com status "$status".';
  }

  List<String> _equipmentNames(Map<String, Object?> demand) {
    final items = demand['items'];
    final names = <String>[];
    if (items is List) {
      for (final raw in items) {
        if (raw is! Map) continue;
        final name = (raw['name'] ?? raw['equipmentName'])?.toString().trim();
        if (name != null && name.isNotEmpty) names.add(name);
      }
    }
    return names;
  }

  static List<String> _stringList(Object? raw) {
    if (raw is! List) return const [];
    return [
      for (final item in raw)
        if (item != null && item.toString().trim().isNotEmpty) item.toString(),
    ];
  }

  /// Structured tool observations keyed by tool name (last result wins).
  static Map<String, Map<String, Object?>> _toolResults(
    List<AgentMessage> messages,
  ) {
    final out = <String, Map<String, Object?>>{};
    for (final message in messages) {
      if (!message.role.isTool) continue;
      final envelope = _decode(message.content);
      final name = (envelope['tool'] ?? message.name ?? '').toString();
      if (name.isEmpty) continue;
      final data = envelope['data'];
      out[name] = data is Map
          ? data.cast<String, Object?>()
          : <String, Object?>{};
    }
    return out;
  }

  static bool _containsAny(String folded, Set<String> cues) {
    for (final cue in cues) {
      if (folded.contains(cue)) return true;
    }
    return false;
  }

  static String _fold(String text) => AssistantTextNormalizer.fold(text).trim();

  // ------------------------------------------------------- final composition

  AgentReasonerResponse _afterToolResult(
    AgentMessage toolMessage,
    AgentIntentMemory memory,
  ) {
    final envelope = _decode(toolMessage.content);
    final ok = envelope['ok'] == true;
    final payload = envelope['data'];
    final toolName = toolMessage.name ?? '';

    switch (toolName) {
      case 'check_availability':
        if (memory.activeIntent == createEventTool && ok) {
          final slots = AgentAgendaSlots.fromMemory(memory.slots);
          return _tool(createEventTool, slots.toToolArguments());
        }
        return AgentReasonerResponse(
          content: _availabilityText(payload, ok: ok, envelope: envelope),
        );
      case 'query_agenda':
        return AgentReasonerResponse(
          content: _agendaListText(payload, ok: ok, envelope: envelope),
        );
      case createEventTool:
        if (ok) {
          final summary = _summaryOf(payload);
          return AgentReasonerResponse(
            content: 'Pronto! Evento criado com sucesso: $summary.',
          );
        }
        return AgentReasonerResponse(
          content:
              'Não consegui criar o evento porque '
              '${envelope['error'] ?? 'a agenda não confirmou a gravação'}. '
              'Nada foi alterado.',
        );
      default:
        if (!ok) {
          return AgentReasonerResponse(
            content:
                'Não consegui concluir essa consulta agora. Nada foi alterado.',
          );
        }
        return AgentReasonerResponse(content: _genericText(payload));
    }
  }

  String _availabilityText(
    Object? payload, {
    required bool ok,
    required Map<String, Object?> envelope,
  }) {
    if (!ok) {
      return 'Não consegui verificar a agenda agora '
          '(${envelope['error'] ?? 'indisponível'}).';
    }
    final status = (payload is Map) ? payload['status'] : null;
    if (status == 'free') return 'Esse horário está livre na sua agenda.';
    if (status == 'busy') {
      return 'Esse horário não está livre: já existe compromisso na agenda.';
    }
    return 'Esse horário está parcialmente ocupado na sua agenda.';
  }

  String _agendaListText(
    Object? payload, {
    required bool ok,
    required Map<String, Object?> envelope,
  }) {
    if (!ok) {
      return 'Não consegui consultar a agenda agora '
          '(${envelope['error'] ?? 'indisponível'}).';
    }
    final records = (payload is Map ? payload['records'] : null);
    if (records is! List || records.isEmpty) {
      return 'Você não tem compromissos na agenda nesse dia.';
    }
    final parts = <String>[];
    for (final raw in records) {
      if (raw is! Map) continue;
      final title = (raw['title'] ?? raw['displayName'] ?? '')
          .toString()
          .trim();
      if (title.isEmpty) continue;
      final time = _hhmmFromIso(raw['startIso']?.toString());
      final venue = raw['venue']?.toString().trim();
      final buffer = StringBuffer(title);
      if (time != null) buffer.write(' às $time');
      if (venue != null && venue.isNotEmpty) buffer.write(' ($venue)');
      parts.add(buffer.toString());
    }
    if (parts.isEmpty) {
      return 'Você não tem compromissos na agenda nesse dia.';
    }
    return 'Na sua agenda: ${parts.join('; ')}.';
  }

  String _genericText(Object? payload) {
    if (payload is Map) {
      final records = payload['records'];
      if (records is List && records.isNotEmpty) {
        final names = <String>[];
        for (final raw in records) {
          if (raw is! Map) continue;
          final name = (raw['displayName'] ?? raw['title'] ?? '').toString();
          if (name.trim().isNotEmpty) names.add(name.trim());
        }
        if (names.isNotEmpty) return 'Encontrei: ${names.join(', ')}.';
      }
    }
    return 'Consultei o OPPER PRO e não encontrei registros para isso.';
  }

  String _summaryOf(Object? payload) {
    if (payload is Map) {
      final summary = payload['summary']?.toString();
      if (summary != null && summary.trim().isNotEmpty) return summary.trim();
    }
    return 'o registro foi confirmado na agenda';
  }

  String _casualReply() =>
      'Sou o DJ PRO AI. Posso consultar sua agenda, clientes, orçamentos e '
      'estoque — e criar compromissos com a sua confirmação.';

  // ------------------------------------------------------------------ helpers

  static Map<String, Object?> _decode(String content) {
    try {
      final decoded = jsonDecode(content);
      if (decoded is Map) return decoded.cast<String, Object?>();
    } catch (_) {
      // Fall through to an empty envelope.
    }
    return const {};
  }

  static String? _hhmmFromIso(String? iso) {
    if (iso == null) return null;
    final parsed = DateTime.tryParse(iso);
    if (parsed == null) return null;
    final h = parsed.hour.toString().padLeft(2, '0');
    final m = parsed.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  static String _iso(DateTime value) {
    final y = value.year.toString().padLeft(4, '0');
    final mo = value.month.toString().padLeft(2, '0');
    final d = value.day.toString().padLeft(2, '0');
    final h = value.hour.toString().padLeft(2, '0');
    final mi = value.minute.toString().padLeft(2, '0');
    return '$y-$mo-${d}T$h:$mi:00';
  }
}
