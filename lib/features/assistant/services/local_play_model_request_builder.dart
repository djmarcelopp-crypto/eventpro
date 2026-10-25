import '../domain/model_provider/assistant_model.dart';
import '../domain/model_provider/assistant_model_message.dart';
import '../domain/model_provider/assistant_model_role.dart';
import '../domain/operational_memory/operational_conversation_state.dart';
import '../domain/play_model_context/play_model_context.dart';
import '../domain/play_model_context/play_model_conversation_turn.dart';

/// C5.3 — builds the model request for one turn.
///
/// System prompt is vendor-independent and deterministic. The context is
/// serialized as a structured block the model can reason over. The previous
/// conversation turns (FEATURE-023) are sent as real chat messages, so the
/// model keeps continuity instead of treating every message as a new
/// conversation. Never sends PII (selection is already allowlisted) and never
/// fabricates data.
class LocalPlayModelRequestBuilder implements PlayModelRequestBuilder {
  const LocalPlayModelRequestBuilder();

  /// At most the last 6 turns are forwarded; older ones are dropped so the
  /// prompt stays bounded.
  static const int maxHistoryTurns = 6;

  /// Hard character bound for the whole history block.
  static const int maxHistoryChars = 6000;

  static const String systemPrompt =
      'Você é o DJ PRO AI, o assistente de inteligência artificial do OPPER PRO, '
      'um ERP para empresas de eventos. Responda em português do Brasil, de '
      'forma clara, objetiva e natural, com base APENAS no contexto fornecido.\n'
      '\n'
      'Como conversar:\n'
      '- Responda primeiro o que foi perguntado, sem acrescentar relatórios que '
      'ninguém pediu.\n'
      '- Seja conciso: pergunta simples merece resposta curta.\n'
      '- Isto é uma conversa em andamento. As mensagens anteriores fazem parte '
      'do contexto e o usuário pode se referir ao que já foi dito (por exemplo '
      '"qual é o primeiro?", "e amanhã?", "onde é?", "que horas termina?"). '
      'Resolva essas referências usando o que já foi conversado.\n'
      '- Apresente-se ("Sou o DJ PRO AI") SOMENTE na primeira mensagem de uma '
      'conversa nova. Nunca se reapresente e nunca repita saudação de abertura '
      'depois de "ok", "obrigado", "valeu", "beleza", "entendi" ou mensagens '
      'curtas do tipo — nesses casos responda apenas de forma breve e natural.\n'
      '- Nunca repita uma informação que você já deu nesta conversa.\n'
      '- No máximo uma recomendação por resposta, e só quando ela ajudar. Nunca '
      'repita "minha recomendação" várias vezes.\n'
      '- Quando faltar um dado importante, diga isso naturalmente em uma frase, '
      'sem transformar a resposta inteira em alerta.\n'
      '\n'
      'Regras de resposta:\n'
      '- Se uma consulta foi executada e retornou registros (status "queried" '
      'com registros > 0), responda usando os dados recebidos; não diga que não '
      'tem acesso aos dados.\n'
      '- Se uma consulta foi executada e não retornou registros (status "queried" '
      'com registros 0), diga algo como "Consultei sua agenda para [período] e '
      'não encontrei nenhum evento cadastrado." Adapte naturalmente ao módulo e '
      'à pergunta. Nunca diga que não tem acesso quando a consulta foi executada.\n'
      '- Se um módulo indicar "capability_missing", informe que esse módulo '
      'ainda não está integrado ao assistente para consultas automáticas.\n'
      '- Se uma consulta indicar "error", informe apenas que não foi possível '
      'concluir a consulta naquele momento.\n'
      '- Nunca invente dados: eventos, clientes, valores, contratos, '
      'equipamentos, pagamentos, datas ou status. Se um dado não estiver no '
      'contexto, diga naturalmente que ele ainda não está cadastrado.';

  @override
  AssistantModelRequest build({
    required String sourceText,
    required PlayModelContextSelection selection,
    String? modelId,
    double? temperature,
    int? maxTokens,
    OperationalConversationState? operationalState,
    List<PlayModelConversationTurn> history = const [],
  }) {
    final messages = <AssistantModelMessage>[
      const AssistantModelMessage(
        role: AssistantModelRole.system,
        content: systemPrompt,
      ),
      ..._historyMessages(history),
      AssistantModelMessage(
        role: AssistantModelRole.user,
        content: _serialize(selection, sourceText, operationalState),
      ),
    ];
    return AssistantModelRequest(
      messages: List.unmodifiable(messages),
      modelId: modelId,
      temperature: temperature,
      maxTokens: maxTokens,
    );
  }

  /// FEATURE-023 — previous turns as real chat messages, oldest first.
  ///
  /// Keeps the last [maxHistoryTurns] turns under [maxHistoryChars]. The most
  /// recent turns win, because they are the ones a follow-up refers to.
  static List<AssistantModelMessage> _historyMessages(
    List<PlayModelConversationTurn> history,
  ) {
    if (history.isEmpty) return const [];
    final usable = [
      for (final turn in history)
        if (!turn.isEmpty) turn,
    ];
    if (usable.isEmpty) return const [];

    final selected = <PlayModelConversationTurn>[];
    var budget = maxHistoryChars;
    for (var i = usable.length - 1; i >= 0; i--) {
      final turn = usable[i];
      final cost = turn.userBlock.length + turn.assistantText.length;
      if (selected.isNotEmpty && (cost > budget || selected.length >= maxHistoryTurns)) {
        break;
      }
      budget -= cost;
      selected.insert(0, turn);
    }

    return [
      for (final turn in selected) ...[
        AssistantModelMessage(
          role: AssistantModelRole.user,
          content: turn.userBlock,
        ),
        AssistantModelMessage(
          role: AssistantModelRole.assistant,
          content: turn.assistantText,
        ),
      ],
    ];
  }

  /// Deterministic serialization: a semantic context block + the user question.
  ///
  /// C5.9 — when the planner executed queries, the model is told exactly what
  /// OPPER PRO did per module: queried+found, queried+empty, capability missing
  /// or error. Never exposes internal details.
  ///
  /// C5.10 — the operational conversation state (current topic/module/window
  /// and the resolved pending authorization) is serialized as a deterministic,
  /// PII-free continuity block so the model answers follow-ups naturally.
  String _serialize(
    PlayModelContextSelection selection,
    String sourceText,
    OperationalConversationState? operationalState,
  ) {
    final buf = StringBuffer();
    if (selection.isEmpty && !selection.hasSemanticStates) {
      buf.writeln(
        'Contexto do OPPER PRO: nenhuma consulta foi executada nesta pergunta.',
      );
    } else {
      buf.writeln('Contexto do OPPER PRO:');
      if (selection.hasSemanticStates) {
        for (final state in selection.moduleStates) {
          _serializeModuleState(buf, state, selection);
        }
      }
      // Entries not covered by a queriedFound state (kept for legacy/synthetic
      // selections that carry records without module states).
      final covered = {
        for (final s in selection.moduleStates)
          if (s.state == PlayModuleQuerySemanticState.queriedFound)
            s.module.name,
      };
      for (final entry in selection.entries) {
        if (covered.contains(entry.module.name)) continue;
        _serializeEntry(buf, entry);
      }
      if (selection.truncatedRecords || selection.truncatedChars) {
        buf.writeln('(contexto truncado para caber na janela)');
      }
    }
    if (operationalState != null) {
      _serializeOperationalState(buf, operationalState);
    }
    buf.writeln();
    buf.writeln('Pergunta do usuário: $sourceText');
    return buf.toString();
  }

  /// C5.10 — deterministic continuity block. Only non-PII operational facts.
  static void _serializeOperationalState(
    StringBuffer buf,
    OperationalConversationState state,
  ) {
    final topic = state.currentTopic;
    final module = state.currentModule?.labelPt;
    final window = _stateWindow(state);
    if (topic == null && module == null && window == null) return;

    buf.writeln();
    buf.writeln('Contexto da conversa:');
    if (topic != null) buf.writeln('- assunto: $topic');
    if (module != null) buf.writeln('- módulo: $module');
    if (window != null) buf.writeln('- janela: $window');
    if (state.pendingAuthorization) {
      buf.writeln(
        '- autorização pendente: consulta de ${state.pendingModule?.labelPt ?? 'dados'} aguardando resposta do usuário',
      );
    }
    buf.writeln(
      '- o assistente deve responder com base apenas no contexto do OPPER PRO e manter a continuidade natural da conversa',
    );
  }

  static String? _stateWindow(OperationalConversationState state) {
    final label = state.currentDateLabel;
    if (label != null && label.isNotEmpty) return label;
    final from = state.currentDateFrom;
    final to = state.currentDateTo;
    if (from == null && to == null) return null;
    final parts = <String>[
      if (from != null) _iso(from),
      if (to != null && !_sameDay(from, to)) _iso(to),
    ];
    return parts.join(' a ');
  }

  static void _serializeModuleState(
    StringBuffer buf,
    PlayModelContextModuleState state,
    PlayModelContextSelection selection,
  ) {
    final label = state.module.labelPt;
    switch (state.state) {
      case PlayModuleQuerySemanticState.queriedFound:
        buf.writeln('- módulo: $label');
        buf.writeln('  status: queried');
        buf.writeln('  registros: ${state.records}');
        final window = _windowLabel(selection, state);
        if (window != null) buf.writeln('  janela: $window');
        for (final entry in selection.entries) {
          if (entry.module == state.module) _serializeEntry(buf, entry);
        }
      case PlayModuleQuerySemanticState.queriedEmpty:
        buf.writeln('- módulo: $label');
        buf.writeln('  status: queried');
        buf.writeln(
          '  janela: ${_windowLabel(selection, state) ?? 'período informado'}',
        );
        buf.writeln('  registros: 0');
        buf.writeln(
          '  mensagem: Nenhum registro cadastrado para esta consulta.',
        );
      case PlayModuleQuerySemanticState.capabilityMissing:
        buf.writeln('- módulo: $label');
        buf.writeln('  status: capability_missing');
        buf.writeln(
          '  mensagem: Este módulo ainda não possui leitura estruturada '
          'habilitada no assistente.',
        );
      case PlayModuleQuerySemanticState.queryError:
        buf.writeln('- módulo: $label');
        buf.writeln('  status: error');
        buf.writeln(
          '  mensagem: Não foi possível concluir a consulta neste momento.',
        );
    }
  }

  static void _serializeEntry(StringBuffer buf, PlayModelContextEntry entry) {
    buf.writeln('- ${entry.displayName}');
    final keys = entry.attributes.keys.toList()..sort();
    for (final key in keys) {
      buf.writeln('  $key: ${entry.attributes[key]}');
    }
  }

  static String? _windowLabel(
    PlayModelContextSelection selection,
    PlayModelContextModuleState state,
  ) {
    final label = selection.queryLabel?.trim();
    if (label != null && label.isNotEmpty) return label;
    final from = state.windowFrom ?? selection.windowFrom;
    final to = state.windowTo ?? selection.windowTo;
    if (from == null && to == null) return null;
    final parts = <String>[
      if (from != null) _iso(from),
      if (to != null && !_sameDay(from, to)) _iso(to),
    ];
    return parts.join(' a ');
  }

  static bool _sameDay(DateTime? a, DateTime? b) {
    if (a == null || b == null) return false;
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  static String _iso(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }
}
