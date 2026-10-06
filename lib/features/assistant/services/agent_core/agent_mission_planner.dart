import '../../domain/agent_core/agent_core.dart';
import '../../domain/play_agenda_actions/play_agenda_action_intent_resolver.dart';
import '../../utils/assistant_text_normalizer.dart';
import 'agent_agenda_slot_parser.dart';

/// FASE 4A — the Agent Core's **mission planner**.
///
/// Given a mission in progress, it decides the *next best step* from what is
/// already known — never from a fixed script. The plan is data-driven: it looks
/// at the facts the mission already discovered and picks the read tool that can
/// still advance it, or concludes when evidence is sufficient.
///
/// This is the deterministic fallback brain. The production brain
/// ([DeepSeekAgentReasoner]) reaches the same state by native tool calling; the
/// mission state and the conclusion builder are shared by both, so the answer is
/// structured either way.
///
/// Goal detection is structural: an **event anchor** (a specific event noun, or
/// a client name together with a date) plus a **grammatical** signal — a
/// verification verb ("verific-", "checa-") or an interrogative marker ("como",
/// "quando"). There is **no** word list tied to a particular event, client or
/// date: "casamento", "show" and "formatura" are treated identically, no
/// completeness phrase ("está tudo certo") is matched, and different data yields
/// a different tool sequence.
class AgentMissionPlanner {
  AgentMissionPlanner({
    AgentAgendaSlotParser? parser,
    MissionConclusionBuilder conclusionBuilder = const MissionConclusionBuilder(),
  }) : _parser = parser ?? AgentAgendaSlotParser(),
       _conclusions = conclusionBuilder;

  final AgentAgendaSlotParser _parser;
  final MissionConclusionBuilder _conclusions;

  /// Specific event nouns. Generic ones ("evento") are deliberately excluded
  /// from the match reference because they are too weak to identify a record.
  static const Set<String> _eventNouns = {
    'casamento',
    'festa',
    'show',
    'aniversario',
    'formatura',
    'batizado',
    'churrasco',
    'bodas',
    'enlace',
    'recepcao',
    'cerimonia',
    'comemoracao',
    'confraternizacao',
    'festividade',
    'espetaculo',
    'apresentacao',
    'baile',
    'evento',
  };

  /// Generic anchor nouns: they make a turn an investigation, but never enter
  /// the match reference on their own.
  static const Set<String> _genericEventNouns = {'evento', 'eventos'};

  /// Morphological **verification-intent verb stems** — the grammatical action
  /// of checking/verifying. A verb family, not a phrase list: nothing here is
  /// tied to a particular event type, client or scenario.
  static const Set<String> _verificationVerbs = {
    'verific',
    'confere',
    'confira',
    'conferir',
    'checa',
    'checar',
    'checou',
    'revisa',
    'revisar',
    'analisa',
    'analisar',
    'investiga',
    'investigar',
    'valida',
    'validar',
    'audita',
    'auditar',
  };

  /// **Grammatical** interrogative markers (function words). Combined with an
  /// event anchor they express "tell me about this entity's state", which is a
  /// mission — without matching any completeness phrase like "está tudo certo".
  static const Set<String> _questionMarkers = {
    'como',
    'qual',
    'quais',
    'quanto',
    'quantos',
    'quanta',
    'quantas',
    'quando',
    'onde',
    'algum',
    'alguma',
    'alguns',
    'algumas',
  };

  /// Focused-module cues. When present, the turn belongs to the FASE 2 focused
  /// missions (equipment/contract), which own that narrower workflow.
  static const Set<String> _specificModuleCues = {
    'equipament',
    'estoque',
    'inventario',
    'contrato',
    'orcamento',
    'orçamento',
  };

  /// Follow-up acts about an **already concluded** mission: asking what is
  /// still pending. Recognises the conversational act, not an event scenario —
  /// consulted only when a mission already has a conclusion.
  static const Set<String> _pendingCues = {
    'faltando',
    'falta',
    'pendencia',
    'pendências',
    'pendencias',
    'esta faltando',
    'o que falta',
    'faltou',
  };

  /// Follow-up acts about an already concluded mission: asking what must be
  /// fixed. Also act-level, never scenario-level.
  static const Set<String> _resolveCues = {
    'resolver',
    'precisa ser resolvido',
    'precisa resolver',
    'problema',
    'corrigir',
    'a resolver',
    'o que fazer',
  };

  static const Set<String> _dayWordNoise = {
    'hoje',
    'amanha',
    'ontem',
    'semana',
    'mes',
    'segunda',
    'terca',
    'quarta',
    'quinta',
    'sexta',
    'sabado',
    'domingo',
    'janeiro',
    'fevereiro',
    'marco',
    'abril',
    'maio',
    'junho',
    'julho',
    'agosto',
    'setembro',
    'outubro',
    'novembro',
    'dezembro',
    'dia',
  };

  // --------------------------------------------------------------- goal parse

  /// Detects an investigation goal structurally, or null when the turn is not
  /// one. A goal needs an anchor — a specific event noun, or a client name
  /// together with a date — **and** an investigation cue, and must not be a
  /// focused module request (those keep their own FASE 2 mission).
  AgentMissionGoal? parseGoal(String text) {
    final folded = _fold(text);
    if (folded.isEmpty) return null;

    // A create command ("agenda/marca/anota...") owns the turn; the mission is
    // only for turns that ask to understand what already exists.
    if (_hasCreateVerb(folded)) return null;

    final parsed = _parser.parse(text);
    final person = _extractPersonReference(text);
    final hasEventNoun = _containsAny(folded, _eventNouns);
    final hasDay = parsed.slots.dayIso != null;
    final hasAnchor = hasEventNoun || (person != null && hasDay);
    if (!hasAnchor) return null;

    if (!_containsAny(folded, _verificationVerbs) &&
        !_containsAny(folded, _questionMarkers)) {
      return null;
    }

    // A registry lookup ("verifica se o cliente João está cadastrado") is not an
    // event mission unless an event noun frames it.
    if (!hasEventNoun &&
        _containsAny(folded, const {'cliente', 'cadastro', 'cadastrad'})) {
      return null;
    }

    // A focused module request ("os equipamentos do casamento") belongs to the
    // narrower FASE 2 mission, unless the user is explicitly asking for
    // *everything* to be checked.
    if (_containsAny(folded, _specificModuleCues) &&
        !_containsAny(folded, const {'tudo', 'geral', 'completo'})) {
      return null;
    }

    return AgentMissionGoal(
      text: text,
      reference: _buildReference(folded, person),
      dayIso: parsed.slots.dayIso,
    );
  }

  /// Opens a mission from a goal. Kept here so the reasoner never builds the
  /// state by hand.
  AgentMission open(AgentMissionGoal goal, {required String id}) =>
      AgentMission.open(goal, id: id);

  /// Refines an open mission with the user's clarification ("O casamento").
  /// Only context is updated — the discovered facts are preserved, so the
  /// mission continues instead of restarting.
  void refine({required AgentMission mission, required String text}) {
    final parsed = _parser.parse(text);
    final day = parsed.slots.dayIso;
    if (day != null && day != mission.dayIso) {
      // The anchor changed: the events scanned for the previous day are stale.
      mission.dayIso = day;
      mission.facts.removeWhere((fact) => fact.type == 'event');
      mission.probes
        ..remove('agenda:day')
        ..remove('agenda:title');
    }

    final reference = _extractReferenceOnly(text);
    if (reference != null) mission.reference = reference;

    mission.status = AgentMissionStatus.investigating;
    mission.question = null;
  }

  /// True when the turn is a follow-up about an already-concluded mission
  /// ("E o que está faltando?").
  bool isFollowUp(String text, AgentMission mission) {
    if (!mission.hasConclusion) return false;
    final folded = _fold(text);
    if (folded.isEmpty) return false;
    return _containsAny(folded, _pendingCues) ||
        _containsAny(folded, _resolveCues);
  }

  /// Answers a follow-up from the stored conclusion — never a fresh query.
  String answerFollowUp(String text, AgentMission mission) {
    final result = mission.conclusion!;
    final folded = _fold(text);
    if (_containsAny(folded, _resolveCues)) {
      return _conclusions.describeToResolve(result);
    }
    return _conclusions.describePending(result);
  }

  // ---------------------------------------------------------------- next step

  /// The next reasoner action for an open mission: a read tool call or the
  /// final answer. Chosen from the mission's current facts, not a script.
  AgentReasonerResponse nextStep({
    required AgentMission mission,
    required AgentReasonerRequest request,
  }) {
    mission.steps++;

    // -------- Phase 1: identify the event.
    if (mission.factOf('event_selected') == null) {
      final events = mission.factsOf('event');
      if (events.isEmpty) {
        return _locateEvent(mission);
      }
      final matches = _bestMatches(events, mission.reference);
      if (matches.length == 1) {
        mission.addFact(matches.single.copyWith(type: 'event_selected'));
      } else if (matches.length > 1) {
        return _askWhichEvent(mission, matches);
      } else {
        // Scanned the day but nothing matched the reference: widen by title.
        if (mission.reference != null &&
            mission.probes.add('agenda:title')) {
          return _call(mission, 'query_agenda', {
            'titleContains': mission.reference,
          });
        }
        return _conclude(mission);
      }
    }

    final event = mission.factOf('event_selected');
    if (event == null) return _conclude(mission);
    final title = event.attributes['title']?.toString();

    // -------- Phase 2: investigate the records behind the event.
    final quote = mission.factOf('quote');
    if (quote == null) {
      if (title != null && title.trim().isNotEmpty && mission.probes.add('quote')) {
        return _call(mission, 'find_quote', {
          'eventContains': title,
          if (mission.dayIso != null) 'dateFrom': mission.dayIso,
          if (mission.dayIso != null) 'dateTo': mission.dayIso,
        });
      }
      return _conclude(mission);
    }

    final quoteNumber = quote.attributes['quoteNumber']?.toString();
    if (!mission.hasFact('contract') && !mission.hasFact('contract_absence')) {
      if (quoteNumber != null && mission.probes.add('contract')) {
        return _call(mission, 'check_event_contract', {
          'quoteNumber': quoteNumber,
        });
      }
      return _conclude(mission);
    }

    if (!mission.hasFact('equipment_demand')) {
      if (quoteNumber != null && mission.probes.add('demand')) {
        return _call(mission, 'list_quote_equipment', {
          'quoteNumber': quoteNumber,
        });
      }
      return _conclude(mission);
    }

    final demand = mission.factOf('equipment_demand')!;
    final names = demand.attributes['departmentNames'];
    if (!mission.hasFact('equipment_availability') &&
        names is List &&
        names.isNotEmpty &&
        mission.probes.add('availability')) {
      return _call(mission, 'check_equipment_availability', {
        'equipmentNames': names.join(', '),
      });
    }

    // -------- Phase 3: operations — the event's operational lot.
    if (!mission.hasFact('event_lots') && !mission.hasFact('lot_absence')) {
      if (quoteNumber != null && mission.probes.add('lots')) {
        return _call(mission, 'list_event_lots', {'quoteNumber': quoteNumber});
      }
      return _conclude(mission);
    }

    // -------- Phase 4: logistics — the vehicles planned for the event.
    if (!mission.hasFact('event_vehicles') &&
        !mission.hasFact('vehicle_absence')) {
      if (quoteNumber != null && mission.probes.add('vehicles')) {
        return _call(mission, 'list_event_vehicles', {
          'quoteNumber': quoteNumber,
        });
      }
      return _conclude(mission);
    }

    return _conclude(mission);
  }

  /// Closes the mission with a structured conclusion and the derived answer.
  AgentReasonerResponse _conclude(AgentMission mission) {
    final result = _conclusions.build(mission);
    mission.conclusion = result;
    mission.status = result.status;
    return AgentReasonerResponse(
      content: _conclusions.describe(mission, result),
    );
  }

  /// Locates the event: by day first (most reliable), then by reference.
  AgentReasonerResponse _locateEvent(AgentMission mission) {
    if (mission.dayIso != null && mission.probes.add('agenda:day')) {
      return _call(mission, 'query_agenda', {
        'dateFrom': mission.dayIso,
        'dateTo': mission.dayIso,
      });
    }
    if (mission.reference != null && mission.probes.add('agenda:title')) {
      return _call(mission, 'query_agenda', {
        'titleContains': mission.reference,
      });
    }
    if (mission.dayIso == null && mission.reference == null) {
      return _awaitUser(
        mission,
        'Qual evento você quer que eu verifique? Me diga o nome ou a data.',
      );
    }
    return _conclude(mission);
  }

  AgentReasonerResponse _askWhichEvent(
    AgentMission mission,
    List<AgentMissionFact> matches,
  ) {
    if (mission.probes.add('asked:ambiguous')) {
      final titles = [
        for (final match in matches) match.attributes['title']?.toString(),
      ].whereType<String>().toList();
      return _awaitUser(
        mission,
        'Encontrei mais de um evento possível (${titles.join(', ')}). '
        'Qual deles você quer que eu verifique?',
      );
    }
    return _conclude(mission);
  }

  AgentReasonerResponse _awaitUser(AgentMission mission, String question) {
    mission.status = AgentMissionStatus.awaitingUser;
    mission.question = question;
    return AgentReasonerResponse(content: question);
  }

  AgentReasonerResponse _call(
    AgentMission mission,
    String tool,
    Map<String, Object?> arguments,
  ) => AgentReasonerResponse(
    toolCalls: [
      AgentToolCall(
        id: 'mission-${mission.id}-${mission.steps}',
        name: tool,
        arguments: arguments,
      ),
    ],
  );

  // ----------------------------------------------------------------- matching

  /// Events best matching the reference. Returns the single best when there is
  /// a clear winner; several when tied (ambiguous, never picked arbitrarily);
  /// none when nothing matches.
  ///
  /// The agenda can expose the same event from more than one source (a
  /// commercial block and the event record), so facts are first collapsed by
  /// title — an event is never ambiguous with itself.
  List<AgentMissionFact> _bestMatches(
    List<AgentMissionFact> events,
    String? reference,
  ) {
    final byTitle = <String, AgentMissionFact>{};
    for (final event in events) {
      final title = _fold(event.attributes['title']?.toString() ?? '');
      final existing = byTitle[title];
      if (existing == null ||
          _startKey(event).compareTo(_startKey(existing)) > 0) {
        byTitle[title] = event;
      }
    }
    final candidates = byTitle.values.toList();

    final tokens = _tokens(reference);
    if (tokens.isEmpty) return candidates;
    var best = 0;
    final scores = <AgentMissionFact, int>{};
    for (final event in candidates) {
      final title = _fold(event.attributes['title']?.toString() ?? '');
      final score = tokens.where(title.contains).length;
      scores[event] = score;
      if (score > best) best = score;
    }
    if (best == 0) return const [];
    return [
      for (final event in candidates)
        if (scores[event] == best) event,
    ];
  }

  static String _startKey(AgentMissionFact fact) =>
      fact.attributes['startIso']?.toString() ?? '';

  /// Builds the match reference from the specific event noun(s) and the person
  /// name. Generic nouns are dropped so a title is not matched by "evento".
  String? _buildReference(String folded, String? person) {
    final parts = <String>[];
    for (final noun in _eventNouns) {
      if (_genericEventNouns.contains(noun)) continue;
      if (RegExp('(^|[^a-z])$noun([^a-z]|\$)').hasMatch(folded)) {
        parts.add(noun);
      }
    }
    if (person != null) parts.add(person);
    if (parts.isEmpty) return null;
    return parts.join(' ');
  }

  /// Reference without requiring an investigation cue (for clarifications).
  String? _extractReferenceOnly(String text) {
    final folded = _fold(text);
    final person = _extractPersonReference(text);
    return _buildReference(folded, person);
  }

  /// A client-name-like token: a capitalized word right after "do/da/de",
  /// excluding day/month words and event nouns.
  String? _extractPersonReference(String text) {
    for (final match in RegExp(
      r'\b(?:d[oa]s?|de)\s+([A-ZÀ-Þ][a-zà-ÿ]{2,})',
    ).allMatches(text)) {
      final name = match.group(1)!;
      final folded = _fold(name);
      if (_dayWordNoise.contains(folded)) continue;
      if (_eventNouns.contains(folded)) continue;
      return folded;
    }
    return null;
  }

  static List<String> _tokens(String? text) {
    if (text == null) return const [];
    final folded = _fold(text);
    return [
      for (final token in folded.split(RegExp(r'[^a-z0-9]+')))
        if (token.length >= 4 && !_dayWordNoise.contains(token)) token,
    ];
  }

  static bool _containsAny(String folded, Set<String> cues) {
    for (final cue in cues) {
      if (folded.contains(cue)) return true;
    }
    return false;
  }

  static bool _hasCreateVerb(String folded) {
    for (final word in folded.split(RegExp(r'[^a-z0-9]+'))) {
      if (word.isEmpty) continue;
      if (PlayAgendaActionIntentResolver.isCreateVerb(word)) return true;
    }
    return false;
  }

  static String _fold(String text) =>
      AssistantTextNormalizer.fold(text).trim().toLowerCase();
}
