import '../context_memory/conversation_context.dart';
import '../play_date_resolution/play_date_resolution_model.dart';
import '../play_module_query/play_module.dart';
import '../play_query_planner/play_query_planner.dart';
import '../../utils/assistant_text_normalizer.dart';
import 'operational_conversation_state.dart';
import 'operational_continuation.dart';

/// C5.10 — deterministic operational conversation memory.
///
/// Decides, from the raw user turn and the [OperationalConversationState]
/// recorded after the previous turn, whether the turn is a short continuation
/// (authorization, confirmation, temporal/entity continuity, correction) and
/// rewrites the effective text deterministically. The LLM is never used to
/// build or reconstruct this state — everything is rule-based and auditable.
class LocalOperationalConversationMemory {
  LocalOperationalConversationMemory();

  OperationalConversationState _state = const OperationalConversationState();

  OperationalConversationState get state => _state;

  /// Deterministic continuation decision for the current user turn.
  OperationalContinuation detectContinuation(String sourceText) {
    final folded = _fold(sourceText);
    final s = _state;

    if (_isExplicitCorrection(folded)) {
      return OperationalContinuation(
        kind: OperationalContinuationKind.explicitCorrection,
        rewriteReason: 'correção explícita de referência anterior',
      );
    }

    if (s.pendingAuthorization) {
      if (_isNegation(folded)) {
        return OperationalContinuation(
          kind: OperationalContinuationKind.authorizationDenied,
          rewriteReason: 'autorização negada — pendência cancelada',
        );
      }
      if (_isAffirmation(folded)) {
        return OperationalContinuation(
          kind: OperationalContinuationKind.authorizationGranted,
          rewrittenText: s.pendingSourceText,
          rewriteReason:
              'autorização concedida — reexecuta a consulta pendente',
        );
      }
    }

    final temporal = _temporalExpression(folded);
    if (temporal != null &&
        s.currentModule != null &&
        s.currentModule != PlayModule.equipment) {
      return OperationalContinuation(
        kind: OperationalContinuationKind.temporalShift,
        rewrittenText: _rewriteTemporal(s, temporal),
        shiftDateLabel: temporal,
        rewriteReason:
            'continuidade temporal sobre o módulo atual ${s.currentModule!.name}',
      );
    }

    // C5.11 — equipment continuity. "E quais?" keeps the status filter of the
    // previous inventory turn; "E o QSC?" applies a specific item to the same
    // status intent. Both stay in the Estoque module.
    if (s.currentModule == PlayModule.equipment &&
        _isEquipmentListingContinuation(folded)) {
      return OperationalContinuation(
        kind: OperationalContinuationKind.entityContinuation,
        rewrittenText: _rewriteEquipmentListing(s),
        rewriteReason:
            'continuidade de listagem no módulo ${s.currentModule!.name}',
      );
    }
    if (s.currentModule == PlayModule.equipment &&
        _isEquipmentItemContinuation(folded)) {
      return OperationalContinuation(
        kind: OperationalContinuationKind.entityContinuation,
        rewrittenText: _rewriteEquipmentItem(folded, s),
        rewriteReason:
            'continuidade de item de estoque no módulo ${s.currentModule!.name}',
      );
    }

    if (_isEntityContinuation(folded)) {
      if (s.currentEntityLabel != null && s.currentEntityLabel!.isNotEmpty) {
        return OperationalContinuation(
          kind: OperationalContinuationKind.entityContinuation,
          rewrittenText: _rewriteEntity(folded, s),
          rewriteReason:
              'continuidade de entidade ${s.currentEntityKind ?? ''}',
        );
      }
      return OperationalContinuation(
        kind: OperationalContinuationKind.ambiguousReference,
        rewriteReason: 'referência a entidade sem âncora no contexto',
      );
    }

    if (_isAmbiguousReference(folded)) {
      return OperationalContinuation(
        kind: OperationalContinuationKind.ambiguousReference,
        rewriteReason: 'referência ambígua sem âncora no contexto',
      );
    }

    return const OperationalContinuation();
  }

  /// Deterministic detection of an authorization request in an assistant turn
  /// (e.g. "Se você me autorizar, posso consultar X."). Rule-based — the LLM
  /// is never used to build this state.
  bool detectAuthorizationRequest(String assistantText) {
    final folded = _fold(assistantText);
    // An opening/introduction ("Sou o DJ PRO AI... Posso consultar sua agenda,
    // orçamentos, clientes, estoque e contratos") lists everything the
    // assistant can do — it is not asking permission for a specific consult, so
    // it never creates a pendency.
    if (folded.contains('sou o dj pro ai')) return false;
    if (folded.contains('se você me autorizar') ||
        folded.contains('se me autorizar') ||
        folded.contains('se voce me autorizar') ||
        folded.contains('me autorize') ||
        folded.contains('me autoriza') ||
        folded.contains('quer que eu') ||
        folded.contains('deseja que eu') ||
        folded.contains('quer que eu consulte') ||
        folded.contains('quer que eu verifique') ||
        folded.contains('quer que eu busque') ||
        folded.contains('quer que eu acesse') ||
        folded.contains('quer que eu procure') ||
        folded.contains('deseja que eu consulte') ||
        folded.contains('deseja que eu verifique') ||
        folded.contains('deseja que eu busque') ||
        folded.contains('deseja que eu procure') ||
        folded.contains('deseja que eu acesse') ||
        folded.contains('quer que eu faça') ||
        folded.contains('quer que eu faca') ||
        folded.contains('deseja que eu faça') ||
        folded.contains('deseja que eu faca') ||
        folded.contains('posso consultar') ||
        folded.contains('posso verificar') ||
        folded.contains('posso buscar') ||
        folded.contains('posso acessar') ||
        folded.contains('posso checar') ||
        folded.contains('posso verificar isso') ||
        folded.contains('posso verificar para você') ||
        folded.contains('posso verificar para voce') ||
        folded.contains('posso fazer essa consulta') ||
        folded.contains('posso fazer essa verificação') ||
        folded.contains('posso fazer essa verificacao') ||
        folded.contains('posso buscar essas informações') ||
        folded.contains('posso buscar essas informacoes') ||
        folded.contains('posso consultar isso') ||
        folded.contains('posso executar') ||
        folded.contains('autorizar') ||
        folded.contains('autoriza a consulta') ||
        folded.contains('devo consultar') ||
        folded.contains('devo verificar') ||
        folded.contains('devo buscar') ||
        folded.contains('faça essa verificação') ||
        folded.contains('faca essa verificacao') ||
        folded.contains('faço essa verificação') ||
        folded.contains('faco essa verificacao') ||
        folded.contains('fazer essa verificação') ||
        folded.contains('fazer essa verificacao') ||
        folded.contains('faça essa consulta') ||
        folded.contains('faca essa consulta') ||
        folded.contains('vou verificar') ||
        folded.contains('posso fazer a verificação') ||
        folded.contains('posso fazer a verificacao') ||
        folded.contains('posso fazer a consulta')) {
      return true;
    }
    return false;
  }

  /// Clears the outstanding pendency (after the user answered it) without
  /// discarding the current topic facts.
  void clearPending() {
    if (!_state.pendingAuthorization) return;
    _state = _state.withoutPending();
  }

  /// Resets the whole operational memory (new conversation / explicit reset).
  void clear() {
    _state = const OperationalConversationState();
  }

  /// Records the deterministic facts of a completed turn.
  void recordTurn({
    required String rawText,
    required String intentTypeName,
    required PlayDateResolution dateResolution,
    required PlayQueryPlannerExecutionResult? execution,
    required ConversationContext conversation,
    required String assistantText,
    required bool authorizationRequested,
    String? queryText,
    int? turnSeq,
    bool reset = false,
    bool isSocialTurn = false,
  }) {
    // Explicit correction: the previous operational context is invalid and the
    // correction turn itself must not re-register a module derived from the
    // clarification plan. The state stays clean for the next real turn.
    if (reset) {
      _state = const OperationalConversationState();
      return;
    }

    final plan = execution?.plan;
    final hasSteps = plan != null && plan.steps.isNotEmpty;
    var module = hasSteps
        ? plan.steps.first.module
        : (plan != null && plan.candidateModules.isNotEmpty
              ? _moduleFromName(plan.candidateModules.first)
              : null);

    // A social turn ("oi", "valeu", "quem é você?") never carries an
    // operational topic: the greeting lists the modules it can consult
    // ("estoque", "orçamentos"), and reading that as a pending action would
    // poison the next turn — "e a equipe?" would look like an inventory
    // question. Its state is handled by the casual path below, which keeps the
    // previous entity context and never creates a pendency.
    if (!isSocialTurn && authorizationRequested && module == null) {
      // When the assistant asked for authorization but the plan carried no
      // module (e.g. an unsupported module like Equipamentos), derive the module
      // deterministically from the words the user and assistant used. This never
      // invents data — it only names the module for the pending action.
      module = _moduleFromText('$rawText $assistantText');
    }

    final topic = _topicFor(intentTypeName);
    final isCasual =
        isSocialTurn ||
        (intentTypeName == 'unknown' &&
            module == null &&
            (plan == null || plan.candidateModules.isEmpty));

    final entity =
        conversation.session.currentClient ??
        conversation.session.currentEvent ??
        conversation.session.currentProposal;

    final base = OperationalConversationState(
      currentTopic: topic.$1,
      currentTopicLabel: topic.$2,
      currentModule: module,
      currentIntentTypeName: intentTypeName,
      currentEntityKind: entity?.kind.name,
      currentEntityLabel: entity?.label,
      currentDateFrom: dateResolution.resolved ? dateResolution.dateFrom : null,
      currentDateTo: dateResolution.resolved ? dateResolution.dateTo : null,
      currentDateLabel: dateResolution.resolved ? dateResolution.label : null,
      lastQueryText: queryText ?? rawText,
      lastQueryResultKind: _resultKind(execution),
      lastAssistantTurn: _truncate(assistantText, 400),
      lastUserTurn: _truncate(rawText, 200),
    );

    if (authorizationRequested && module != null) {
      // The pending question is the *effective* text of the turn (the original
      // question re-executed after "autorizado", never the raw "autorizado").
      // A new pendency always REPLACES any older one (C5.10-R3): old pending
      // module/question from a previous topic must never survive as authority
      // for the next "autorizado".
      final pendingText = queryText ?? rawText;
      _state = base.copyWith(
        pendingAuthorization: true,
        pendingActionLabel: 'consultar ${module.labelPt}',
        pendingModule: module,
        pendingQuestion: pendingText,
        pendingSourceText: pendingText,
        pendingIntentTypeName: intentTypeName,
        pendingSourceTurn: turnSeq,
        pendingDateFrom: dateResolution.resolved
            ? dateResolution.dateFrom
            : null,
        pendingDateTo: dateResolution.resolved ? dateResolution.dateTo : null,
        pendingDateLabel: dateResolution.resolved ? dateResolution.label : null,
      );
      return;
    }

    if (isCasual) {
      // Casual turns must not carry an unrelated operational topic. The
      // pending pendency (if any) is preserved — it never self-authorizes.
      _state = base.copyWith(
        pendingAuthorization: _state.pendingAuthorization,
        pendingActionLabel: _state.pendingActionLabel,
        pendingModule: _state.pendingModule,
        pendingQuestion: _state.pendingQuestion,
        pendingSourceText: _state.pendingSourceText,
        pendingIntentTypeName: _state.pendingIntentTypeName,
        pendingSourceTurn: _state.pendingSourceTurn,
        pendingDateFrom: _state.pendingDateFrom,
        pendingDateTo: _state.pendingDateTo,
        pendingDateLabel: _state.pendingDateLabel,
      );
      return;
    }

    // A new independent operational turn invalidates any older pendency
    // (C5.10-R3). Without a detected authorization in THIS turn, there is no
    // pending authority for a later "autorizado" — the old one must not
    // survive as a stale reference.
    _state = base.copyWith(
      pendingAuthorization: false,
      pendingActionLabel: null,
      pendingModule: null,
      pendingQuestion: null,
      pendingSourceText: null,
      pendingIntentTypeName: null,
      pendingSourceTurn: null,
      pendingDateFrom: null,
      pendingDateTo: null,
      pendingDateLabel: null,
    );
  }

  // --- deterministic helpers -------------------------------------------------

  static (String?, String?) _topicFor(String intentTypeName) {
    switch (intentTypeName) {
      case 'checkschedule':
      case 'checkavailability':
        return ('agenda', null);
      case 'quotestatusread':
      case 'readquote':
        return ('orçamento', 'orçamento');
      case 'searchclient':
        return ('cliente', null);
      case 'createevent':
        return ('evento', 'evento');
      case 'createquote':
        return ('orçamento', 'orçamento');
      case 'equipmentread':
        return ('estoque', 'equipamento');
      default:
        return (null, null);
    }
  }

  // --- C5.11 equipment continuity helpers --------------------------------

  /// "E quais?" / "Quais?" after an inventory turn — keep the same status
  /// intent and list the matching items.
  static bool _isEquipmentListingContinuation(String folded) {
    return RegExp(
      r'^(e\s+)?(quais|quais sao|quais são|quais equipamentos|que equipamentos)\??\s*$',
    ).hasMatch(folded);
  }

  static String _rewriteEquipmentListing(OperationalConversationState s) {
    final past = AssistantTextNormalizer.fold(
      '${s.lastUserTurn} ${s.lastQueryText}',
    );
    if (past.contains('manutencao')) {
      return 'Quais equipamentos estão em manutenção?';
    }
    if (past.contains('indisponivel')) {
      return 'Quais equipamentos estão indisponíveis?';
    }
    if (past.contains('alugado') || past.contains('reservado')) {
      return 'Quais equipamentos estão alugados?';
    }
    if (past.contains('disponivel') || past.contains('livre')) {
      return 'Quais equipamentos estão disponíveis?';
    }
    return 'Quais equipamentos existem no estoque?';
  }

  /// "E o QSC?" / "E o 12.2?" after an inventory turn — apply the item to the
  /// same status intent.
  static bool _isEquipmentItemContinuation(String folded) {
    return RegExp(
      r'^e\s+(o|a|os|as|um|uma|este|esta|esse|essa)\s+.+?\??\s*$',
    ).hasMatch(folded);
  }

  static String _rewriteEquipmentItem(
    String folded,
    OperationalConversationState s,
  ) {
    final m = RegExp(
      r'^e\s+(o|a|os|as|um|uma|este|esta|esse|essa)\s+(.+?)\??\s*$',
    ).firstMatch(folded);
    final item = (m?.group(2) ?? '').trim();
    if (item.isEmpty) return 'O equipamento está disponível?';
    final past = AssistantTextNormalizer.fold(
      '${s.lastUserTurn} ${s.lastQueryText}',
    );
    if (past.contains('manutencao')) return 'O $item está em manutenção?';
    if (past.contains('indisponivel')) return 'O $item está indisponível?';
    if (past.contains('alugado') || past.contains('reservado')) {
      return 'O $item está alugado?';
    }
    return 'O $item está disponível?';
  }

  static String? _resultKind(PlayQueryPlannerExecutionResult? execution) {
    if (execution == null || !execution.executed) return 'unsupported';
    final results = execution.results.values;
    if (results.isEmpty) return 'empty';
    final kinds = results.map((r) => r.kind.name).toSet();
    if (kinds.contains('found')) return 'found';
    if (kinds.contains('notFound')) return 'empty';
    if (kinds.contains('capabilityDisabled')) return 'capabilityMissing';
    return 'error';
  }

  static PlayModule? _moduleFromName(String name) {
    for (final m in PlayModule.values) {
      if (m.name == name) return m;
    }
    return null;
  }

  /// Deterministic module name from the words in a text. Used only to name a
  /// pending authorization action when the C3 plan had no module candidates.
  static PlayModule? _moduleFromText(String? text) {
    final t = (text ?? '').toLowerCase();
    if (t.contains('equipamento') || t.contains('estoque')) {
      return PlayModule.equipment;
    }
    if (t.contains('orçamento') ||
        t.contains('orcamento') ||
        t.contains('cotação') ||
        t.contains('cotacao') ||
        t.contains('proposta')) {
      return PlayModule.quote;
    }
    if (t.contains('agenda') || t.contains('compromisso')) {
      return PlayModule.agenda;
    }
    if (t.contains('cliente')) return PlayModule.client;
    if (t.contains('contrato')) return PlayModule.contract;
    if (t.contains('catálogo') || t.contains('catalogo')) {
      return PlayModule.catalog;
    }
    if (t.contains('equipe')) return PlayModule.team;
    if (t.contains('lote') || t.contains('operação') || t.contains('operacao')) {
      return PlayModule.operationalLot;
    }
    if (t.contains('veículo') ||
        t.contains('veiculo') ||
        t.contains('frota') ||
        t.contains('logística') ||
        t.contains('logistica')) {
      return PlayModule.vehicle;
    }
    return null;
  }

  static bool _isExplicitCorrection(String folded) {
    if (folded.contains('estou falando do outro')) return true;
    if (folded.contains('estou falando de outro')) return true;
    if (folded.contains('estou me referindo ao outro')) return true;
    if (folded.contains('estou me referindo a outro')) return true;
    if (folded.contains('não é o outro') || folded.contains('nao e o outro')) {
      return true;
    }
    return RegExp(
          r'não é (esse|essa|este|esta|esse evento|esse cliente)',
        ).hasMatch(folded) ||
        RegExp(r'nao e (esse|essa|este|esta)').hasMatch(folded);
  }

  static bool _isNegation(String folded) {
    return RegExp(
      r'\b(não|nao|dispensa|dispense|nada disso|deixa para lá|deixa pra lá|não precisa|nao precisa|não quero|nao quero|não autorizo|nao autorizo|não autorizado|nao autorizado)\b',
    ).hasMatch(folded);
  }

  static bool _isAffirmation(String folded) {
    return RegExp(
      r'\b(sim|pode sim|pode|ok|okay|claro|confirmo|confirmado|autorizado|autorizo|autoriza|faça isso|faca isso|faça a consulta|faca a consulta|pode consultar|pode verificar|pode buscar|pode acessar|pode fazer|pode executar|pode ver|pode checar|vai em frente|manda ver)\b',
      caseSensitive: false,
    ).hasMatch(folded);
  }

  /// Temporal expression in a short continuity turn like "e amanhã?".
  static String? _temporalExpression(String folded) {
    final m = RegExp(
      r'^e\s*(depois de amanhã|depois de amanha|amanhã|amanha|hoje|esta semana|essa semana|na próxima semana|na proxima semana|semana que vem|no próximo mês|no proximo mes|próximo mês|proximo mes|mês que vem|mes que vem|no fim de semana|no final de semana|próximo evento|proximo evento)\??\s*$',
    ).firstMatch(folded);
    if (m != null) return _normalizeTemporal(m.group(1)!);
    return null;
  }

  static String _normalizeTemporal(String raw) {
    final t = raw.trim().toLowerCase();
    if (t == 'depois de amanha') return 'depois de amanhã';
    if (t == 'amanha') return 'amanhã';
    if (t == 'essa semana') return 'esta semana';
    if (t == 'na proxima semana' || t == 'semana que vem') {
      return 'na próxima semana';
    }
    if (t == 'proximo mes' || t == 'mes que vem') return 'no próximo mês';
    if (t == 'proximo evento') return 'próximo evento';
    return t;
  }

  static String _rewriteTemporal(OperationalConversationState s, String expr) {
    switch (s.currentModule) {
      case PlayModule.agenda:
        return 'Como está minha agenda $expr?';
      case PlayModule.quote:
        return 'Como estão os orçamentos para $expr?';
      case PlayModule.client:
        return 'Quais clientes para $expr?';
      default:
        final topic = s.currentTopic ?? 'agenda';
        return 'Como está $topic $expr?';
    }
  }

  static bool _isEntityContinuation(String folded) {
    if (folded.contains('dele') || folded.contains('dela')) return true;
    if (RegExp(
      r'\bdesse\s+(cliente|evento|orçamento|orcamento|proposta)\b',
    ).hasMatch(folded)) {
      return true;
    }
    if (RegExp(r'\b(qual|qual e|qual é|e)\s+o\s+status').hasMatch(folded)) {
      return true;
    }
    return RegExp(
      r'\b(esse|essa|este|esta)\s+(cliente|evento)\b',
    ).hasMatch(folded);
  }

  static String _rewriteEntity(String folded, OperationalConversationState s) {
    final kindLabel = switch (s.currentEntityKind) {
      'client' => 'cliente',
      'event' => 'evento',
      'proposal' => 'proposta',
      _ => 'registro',
    };
    final entity = s.currentEntityLabel!;
    final objectLabel = s.currentTopicLabel ?? 'registro';

    if (RegExp(r'\b(qual|qual e|qual é|e)\s+o\s+status').hasMatch(folded)) {
      return 'qual o status do $objectLabel do $kindLabel $entity?';
    }
    var out = folded
        .replaceAll('desse cliente', 'do cliente $entity')
        .replaceAll('dessa cliente', 'da cliente $entity')
        .replaceAll('desse evento', 'do evento $entity')
        .replaceAll('desse orçamento', 'do orçamento do $kindLabel $entity')
        .replaceAll('desse orcamento', 'do orçamento do $kindLabel $entity')
        .replaceAll('esse cliente', 'do cliente $entity')
        .replaceAll('essa cliente', 'da cliente $entity')
        .replaceAll('esse evento', 'do evento $entity');
    if (out != folded) return out;
    out = folded.replaceAll('dele', 'do $kindLabel $entity');
    out = out.replaceAll('dela', 'do $kindLabel $entity');
    return out;
  }

  static bool _isAmbiguousReference(String folded) {
    return RegExp(
          r'^(e\s+)?(o outro|a outra|o restante)\??\s*$',
        ).hasMatch(folded) ||
        RegExp(r'^qual (e|é) o outro\??\s*$').hasMatch(folded);
  }

  static String _fold(String text) => text.trim().toLowerCase();

  static String _truncate(String? text, int max) {
    if (text == null) return '';
    final t = text.trim();
    if (t.length <= max) return t;
    return '${t.substring(0, max)}…';
  }
}
