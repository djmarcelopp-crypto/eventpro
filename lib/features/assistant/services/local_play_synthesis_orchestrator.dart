import '../domain/context_memory/context_memory.dart';
import '../domain/play_date_resolution/play_date_resolution.dart';
import '../domain/play_module_query/play_module_query.dart';
import '../domain/play_query_planner/play_query_planner.dart';
import '../domain/play_synthesis/play_synthesis.dart';
import 'play_synthesis_orchestrator.dart';

/// C4 — synthesis orchestrator (pure, deterministic, read-only).
///
/// Turns the structured pipeline output (C1 date resolution + C3 plan + C2
/// module results + conversation context) into a [PlaySynthesisInput]. It
/// answers the user's question — it does not dump tool results. Never touches
/// Supabase/DB/repositories/widgets/providers of presentation.
class LocalPlaySynthesisOrchestrator implements PlaySynthesisOrchestrator {
  const LocalPlaySynthesisOrchestrator();

  /// Builds the synthesis input for one PLAY turn.
  @override
  PlaySynthesisInput build({
    required PlayQueryPlannerExecutionResult? execution,
    PlayDateResolution? dateResolution,
    required ConversationContext context,
    required String sourceText,
    PlaySynthesisResponse? previousResponse,
    PlayFollowUpContext? followUpContext,
  }) {
    // FEATURE-024 — follow-ups that depend on what the previous turn really
    // presented ("qual é o primeiro?", "que horas termina?", "onde é o
    // aniversário?") resolve from the C2 records, not from the synthesized
    // response. This is what makes them work when the real model answered the
    // previous turn and C4 never ran.
    final followUp = const PlayFollowUpResolver().resolve(
      sourceText,
      followUpContext,
    );
    if (followUp != null) {
      // "o que vem depois desse evento?" is answered by the caller, which
      // queried the agenda tools — the presented page alone cannot know.
      if (followUp.kind == PlayFollowUpKind.nextAfter) {
        final answer = followUpContext?.resolvedAnswer;
        if (answer != null && answer.trim().isNotEmpty) {
          return PlaySynthesisInput(
            kind: PlaySynthesisKind.answered,
            summary: answer,
          );
        }
        return const PlaySynthesisInput(
          kind: PlaySynthesisKind.answered,
          summary:
              'Para saber o que vem depois eu preciso consultar a agenda — não consegui agora.',
        );
      }
      return PlaySynthesisInput(
        kind: PlaySynthesisKind.answered,
        summary: followUp.replyText,
      );
    }

    // Conversational follow-ups ("o primeiro", "a segunda") resolve against the
    // previous turn's synthesized response before any plan-based branching.
    final ordinalIndex = _ordinalIndex(sourceText);
    if (ordinalIndex != null &&
        previousResponse != null &&
        _hasItems(previousResponse)) {
      return _fromOrdinal(previousResponse, ordinalIndex);
    }

    if (execution == null) {
      return const PlaySynthesisInput(
        kind: PlaySynthesisKind.unsupported,
        summary:
            'Ainda não consigo executar essa solicitação. Posso consultar dados do OPPER PRO para você — por exemplo, agenda, orçamentos, clientes e catálogo.',
      );
    }

    final plan = execution.plan;

    if (plan.needsClarification) {
      return _clarification(context, sourceText);
    }

    if (plan.kind == PlayQueryPlannerKind.unsupported) {
      return _unsupported(plan);
    }

    return _fromResults(
      execution: execution,
      dateResolution: dateResolution,
      sourceText: sourceText,
    );
  }

  // ---------------------------------------------------------------- results

  PlaySynthesisInput _fromResults({
    required PlayQueryPlannerExecutionResult execution,
    PlayDateResolution? dateResolution,
    required String sourceText,
  }) {
    final results = execution.results;
    final found = results.values
        .where((r) => r.kind == PlayModuleQueryResultKind.found)
        .toList(growable: false);
    final errored = results.values
        .where(
          (r) =>
              r.kind == PlayModuleQueryResultKind.internalFallback ||
              r.kind == PlayModuleQueryResultKind.invalidRequest,
        )
        .toList(growable: false);

    if (errored.isNotEmpty && found.isEmpty) {
      return const PlaySynthesisInput(
        kind: PlaySynthesisKind.error,
        summary:
            'Tive um problema ao consultar essa informação. Tente novamente.',
      );
    }

    // FEATURE-025 — availability/conflict questions are answered by the agenda
    // tool's analysis, not by counting rows: a completely free day returns zero
    // records and is still a positive, useful answer.
    final fromAnalysis = _fromAnalysis(
      execution,
      dateResolution: dateResolution,
    );
    if (fromAnalysis != null) return fromAnalysis;

    if (execution.totalFoundRecords == 0) {
      return PlaySynthesisInput(
        kind: PlaySynthesisKind.emptyResults,
        summary: _emptySummary(execution, dateResolution),
      );
    }

    final conflicts = _detectConflicts(execution);
    if (conflicts.isNotEmpty) {
      return PlaySynthesisInput(
        kind: PlaySynthesisKind.conflict,
        summary:
            'Encontrei horários diferentes para esse evento. Preciso confirmar qual é o correto antes de considerar a informação definitiva.',
        alerts: conflicts,
        recommendations: const [
          PlaySynthesisRecommendation(
            id: 'rec-conflict-confirm',
            action: 'Confirme com o cliente qual horário é o correto.',
            basis: 'Registros de horários divergentes retornados pela agenda.',
          ),
        ],
        followUpQuestion:
            'Pode me confirmar qual horário é o correto para esse evento?',
      );
    }

    final sections = _buildSections(execution);
    final alerts = _buildAlerts(execution);
    final recommendations = _buildRecommendations(alerts, execution);
    final summary = _buildSummary(
      execution: execution,
      dateResolution: dateResolution,
    );

    return PlaySynthesisInput(
      kind: PlaySynthesisKind.answered,
      summary: summary,
      sections: sections,
      alerts: alerts,
      recommendations: recommendations,
    );
  }

  List<PlaySynthesisSectionView> _buildSections(
    PlayQueryPlannerExecutionResult execution,
  ) {
    final sections = <PlaySynthesisSectionView>[];
    for (final moduleName in execution.sequence) {
      final result = execution.results[moduleName];
      if (result == null || result.records.isEmpty) continue;
      final module = _moduleOf(moduleName);
      sections.add(
        PlaySynthesisSectionView(
          id: 'sec-$moduleName',
          title: module.labelPt,
          items: [
            for (final record in result.records.take(_maxItemsPerSection))
              _recordItem(module, record),
          ],
        ),
      );
    }
    return sections;
  }

  PlaySynthesisItemView _recordItem(
    PlayModule module,
    PlayModuleQueryRecord record,
  ) {
    final attrs = record.attributes;
    switch (module) {
      case PlayModule.agenda:
        final start = _timeOf(attrs['startIso']);
        final venue = _clean(attrs['venue']);
        final content = StringBuffer(record.displayName);
        if (start != null) content.write(' às $start');
        if (venue != null) content.write(' — $venue');
        return PlaySynthesisItemView(
          id: 'agenda-${_slug(record.displayName)}',
          content: content.toString(),
          sortRank: 1,
        );
      case PlayModule.quote:
        final statusLabel = _quoteStatusLabel(attrs['status']);
        final eventName = _clean(attrs['eventName']);
        final content = StringBuffer(record.displayName);
        if (statusLabel != null) content.write(' · $statusLabel');
        if (eventName != null) content.write(' — $eventName');
        final total = _totalBr(attrs['totalCents']);
        return PlaySynthesisItemView(
          id: 'quote-${_slug(record.displayName)}',
          content: content.toString(),
          detail: total != null ? 'Total: $total' : null,
          sortRank: 2,
        );
      case PlayModule.client:
        final city = _clean(attrs['city']);
        final content = StringBuffer(record.displayName);
        if (city != null) content.write(' — $city');
        return PlaySynthesisItemView(
          id: 'client-${_slug(record.displayName)}',
          content: content.toString(),
          sortRank: 3,
        );
      default:
        return PlaySynthesisItemView(
          id: '${module.name}-${_slug(record.displayName)}',
          content: record.displayName,
          sortRank: 9,
        );
    }
  }

  String _buildSummary({
    required PlayQueryPlannerExecutionResult execution,
    PlayDateResolution? dateResolution,
  }) {
    final byModule = <String, List<PlayModuleQueryRecord>>{};
    for (final moduleName in execution.sequence) {
      final result = execution.results[moduleName];
      if (result == null || result.records.isEmpty) continue;
      byModule[moduleName] = result.records;
    }

    final agenda = byModule[PlayModule.agenda.name];
    final quotes = byModule[PlayModule.quote.name];
    final clients = byModule[PlayModule.client.name];

    final parts = <String>[];

    if (agenda != null) {
      if (agenda.length == 1) {
        final record = agenda.first;
        final start = _timeOf(record.attributes['startIso']);
        final venue = _clean(record.attributes['venue']);
        final buf = StringBuffer('Encontrei ${record.displayName}');
        if (start != null) buf.write(' às $start');
        if (venue != null) buf.write(' em $venue');
        buf.write(_dateSuffix(dateResolution));
        parts.add(buf.toString());
      } else {
        parts.add(
          'Você tem ${agenda.length} compromissos'
          '${_periodPhrase(dateResolution)}.',
        );
      }
    }

    if (quotes != null) {
      if (quotes.length == 1) {
        final record = quotes.first;
        final statusLabel = _quoteStatusLabel(record.attributes['status']);
        final clientName = _clean(record.attributes['clientDisplayName']);
        final buf = StringBuffer('Encontrei o orçamento ${record.displayName}');
        if (statusLabel != null) buf.write(' ($statusLabel)');
        if (clientName != null) buf.write(' de $clientName');
        parts.add(buf.toString());
      } else {
        parts.add('Encontrei ${quotes.length} orçamentos nesse período.');
      }
    }

    if (clients != null && clients.isNotEmpty) {
      if (clients.length == 1) {
        parts.add('Encontrei o cliente ${clients.first.displayName}.');
      } else {
        parts.add('Encontrei ${clients.length} clientes com esse nome.');
      }
    }

    if (parts.isEmpty) return 'Encontrei as informações solicitadas.';
    return parts.join(' ');
  }

  List<PlaySynthesisAlert> _buildAlerts(
    PlayQueryPlannerExecutionResult execution,
  ) {
    final alerts = <PlaySynthesisAlert>[];

    final agenda = execution.results[PlayModule.agenda.name];
    if (agenda != null && agenda.kind == PlayModuleQueryResultKind.found) {
      for (final record in agenda.records) {
        if (_clean(record.attributes['venue']) == null &&
            _clean(record.attributes['localAddress']) == null) {
          alerts.add(
            PlaySynthesisAlert(
              id: 'alert-venue-${_slug(record.displayName)}',
              severityLabel: 'atenção',
              message:
                  'O evento ${record.displayName} ainda não tem local confirmado na agenda.',
            ),
          );
        }
      }
    }

    final quotes = execution.results[PlayModule.quote.name];
    if (quotes != null && quotes.kind == PlayModuleQueryResultKind.found) {
      for (final record in quotes.records) {
        final status = record.attributes['status'];
        if (status == 'sent' || status == 'draft') {
          final statusLabel = _quoteStatusLabel(status) ?? status;
          final client = _clean(record.attributes['clientDisplayName']);
          final suffix = client != null ? ' do cliente $client' : '';
          alerts.add(
            PlaySynthesisAlert(
              id: 'alert-quote-${_slug(record.displayName)}',
              severityLabel: status == 'sent' ? 'atenção' : 'informação',
              message:
                  'O orçamento ${record.displayName} está $statusLabel'
                  '$suffix e ainda não foi aprovado.',
            ),
          );
        }
      }
    }

    return alerts;
  }

  List<PlaySynthesisRecommendation> _buildRecommendations(
    List<PlaySynthesisAlert> alerts,
    PlayQueryPlannerExecutionResult execution,
  ) {
    final recommendations = <PlaySynthesisRecommendation>[];
    for (final alert in alerts) {
      if (alert.id.startsWith('alert-venue-')) {
        recommendations.add(
          PlaySynthesisRecommendation(
            id: 'rec-venue',
            action: 'Confirme o local do evento com o cliente.',
            basis: alert.message,
          ),
        );
      } else if (alert.id.startsWith('alert-quote-')) {
        recommendations.add(
          PlaySynthesisRecommendation(
            id: 'rec-quote',
            action:
                'Entre em contato com o cliente para acompanhar o orçamento.',
            basis: alert.message,
          ),
        );
      }
    }

    if (recommendations.isEmpty &&
        execution.results.containsKey(PlayModule.quote.name)) {
      final quotes = execution.results[PlayModule.quote.name];
      final pending = quotes?.records
          .where((r) => r.attributes['status'] == 'sent')
          .toList(growable: false);
      if (pending != null && pending.isNotEmpty) {
        recommendations.add(
          PlaySynthesisRecommendation(
            id: 'rec-quote-follow',
            action:
                'Acompanhe o orçamento ${pending.first.displayName} com o cliente.',
            basis:
                'O orçamento ${pending.first.displayName} foi enviado e está aguardando resposta.',
          ),
        );
      }
    }

    return recommendations;
  }

  // ------------------------------------------------------------- conflicts

  List<PlaySynthesisAlert> _detectConflicts(
    PlayQueryPlannerExecutionResult execution,
  ) {
    final alerts = <PlaySynthesisAlert>[];
    final agenda = execution.results[PlayModule.agenda.name];
    if (agenda == null || agenda.kind != PlayModuleQueryResultKind.found) {
      return alerts;
    }

    final byTitle = <String, Set<String>>{};
    for (final record in agenda.records) {
      final start =
          _timeOf(record.attributes['startIso']) ?? 'horário desconhecido';
      byTitle.putIfAbsent(record.displayName, () => <String>{}).add(start);
    }

    for (final entry in byTitle.entries) {
      if (entry.value.length > 1) {
        alerts.add(
          PlaySynthesisAlert(
            id: 'conflict-${_slug(entry.key)}',
            severityLabel: 'conflito',
            message:
                'Encontrei horários diferentes para ${entry.key}: '
                '${entry.value.toList()..sort()}',
          ),
        );
      }
    }
    return alerts;
  }

  // -------------------------------------------------------------- follow-ups

  PlaySynthesisInput _fromOrdinal(PlaySynthesisResponse previous, int index) {
    final item = _nthItem(previous, index);
    if (item == null) {
      return const PlaySynthesisInput(
        kind: PlaySynthesisKind.clarification,
        summary: 'Claro. Sobre qual item você quer saber mais?',
        followUpQuestion: 'Sobre qual item você quer saber mais?',
      );
    }
    final title = item.title?.isNotEmpty == true ? ' — ${item.title}' : '';
    final detail = item.detail?.isNotEmpty == true ? ' ${item.detail}' : '';
    return PlaySynthesisInput(
      kind: PlaySynthesisKind.answered,
      summary: 'O ${_ordinalLabel(index)} é ${item.content}.$title$detail',
    );
  }

  static PlaySynthesisItem? _nthItem(
    PlaySynthesisResponse response,
    int index,
  ) {
    var count = 0;
    for (final section in response.sections) {
      for (final item in section.items) {
        if (count == index) return item;
        count++;
      }
    }
    for (final item in response.items) {
      if (count == index) return item;
      count++;
    }
    return null;
  }

  static bool _hasItems(PlaySynthesisResponse response) {
    if (response.items.isNotEmpty) return true;
    return response.sections.any((s) => s.items.isNotEmpty);
  }

  static int? _ordinalIndex(String sourceText) {
    final folded = sourceText.trim().toLowerCase();
    const ordinals = <String, int>{
      'primeiro': 0,
      'primeira': 0,
      'segundo': 1,
      'segunda': 1,
      'terceiro': 2,
      'terceira': 2,
    };
    for (final entry in ordinals.entries) {
      if (folded.contains(entry.key)) return entry.value;
    }
    return null;
  }

  static String _ordinalLabel(int index) {
    return switch (index) {
      0 => 'primeiro',
      1 => 'segundo',
      _ => 'próximo',
    };
  }

  // ---------------------------------------------------------- clarification

  PlaySynthesisInput _clarification(
    ConversationContext context,
    String sourceText,
  ) {
    final event = context.session.currentEvent;
    if (event != null && event.label.trim().isNotEmpty) {
      return PlaySynthesisInput(
        kind: PlaySynthesisKind.clarification,
        summary: 'Claro. Você está falando do ${event.label}?',
        followUpQuestion:
            'Você está falando do ${event.label}? Pode confirmar para eu consultar os dados certos?',
      );
    }

    final recentSubjects = context.history.recentSubjects;
    if (recentSubjects.isNotEmpty) {
      final last = recentSubjects.last;
      return PlaySynthesisInput(
        kind: PlaySynthesisKind.clarification,
        summary: 'Claro. Para qual $last você quer verificar?',
        followUpQuestion: 'Para qual $last você quer verificar?',
      );
    }

    return const PlaySynthesisInput(
      kind: PlaySynthesisKind.clarification,
      summary: 'Claro. Qual evento você quer verificar?',
      followUpQuestion: 'Qual evento você quer verificar?',
    );
  }

  PlaySynthesisInput _unsupported(PlayQueryPlan plan) {
    if (plan.disabledCapabilities.isNotEmpty) {
      return PlaySynthesisInput(
        kind: PlaySynthesisKind.unsupported,
        summary:
            'A consulta que você pediu ainda não está disponível neste momento. Posso verificar agenda, orçamentos ou clientes para você.',
      );
    }
    return const PlaySynthesisInput(
      kind: PlaySynthesisKind.unsupported,
      summary:
          'Ainda não consigo executar essa solicitação. Posso consultar dados do OPPER PRO para você — por exemplo, agenda, orçamentos, clientes e catálogo.',
    );
  }

  // ------------------------------------------------------------------ utils

  static PlayModule _moduleOf(String name) {
    return PlayModule.values.firstWhere(
      (m) => m.name == name,
      orElse: () => PlayModule.client,
    );
  }

  /// FEATURE-025 — composes the answer for an availability/conflict question
  /// from the agenda tool's analysis. Returns null when the module carries no
  /// analysis, so ordinary listings keep the existing path.
  PlaySynthesisInput? _fromAnalysis(
    PlayQueryPlannerExecutionResult execution, {
    PlayDateResolution? dateResolution,
  }) {
    final analysis = execution.results[PlayModule.agenda.name]?.analysis;
    if (analysis == null) return null;
    final period = _periodPhrase(dateResolution);
    final window = _analysisWindowPhrase(analysis);

    final items = <PlaySynthesisItemView>[];
    for (final moduleName in execution.sequence) {
      final result = execution.results[moduleName];
      if (result == null) continue;
      final module = _moduleOf(moduleName);
      for (final record in result.records.take(_maxItemsPerSection)) {
        items.add(_recordItem(module, record));
      }
    }
    final sections = items.isEmpty
        ? const <PlaySynthesisSectionView>[]
        : [
            PlaySynthesisSectionView(
              id: 'sec-agenda-analysis',
              title: PlayModule.agenda.labelPt,
              items: items,
            ),
          ];

    switch (analysis.status) {
      case 'clear':
        return PlaySynthesisInput(
          kind: PlaySynthesisKind.answered,
          summary: 'Não encontrei conflitos de horário$period.',
        );
      case 'conflicts':
        return PlaySynthesisInput(
          kind: PlaySynthesisKind.answered,
          summary:
              'Encontrei ${analysis.conflictPairs.length} conflito(s) de '
              'horário$period.',
          alerts: [
            for (final pair in analysis.conflictPairs)
              PlaySynthesisAlert(
                id: 'alert-conflict-${_slug(pair)}',
                severityLabel: 'Conflito de horário',
                message: _conflictMessage(pair),
              ),
          ],
          sections: sections,
        );
      case 'free':
        return PlaySynthesisInput(
          kind: PlaySynthesisKind.answered,
          summary: 'Você está livre$period$window.',
          sections: sections,
        );
      case 'busy':
        return PlaySynthesisInput(
          kind: PlaySynthesisKind.answered,
          summary:
              'Você não tem horário livre$period$window — '
              '${analysis.occupancyCount} compromisso(s) ocupam esse período.',
          sections: sections,
        );
      case 'partial':
        final free = analysis.freeIntervals
            .map(_formatInterval)
            .join(', ');
        return PlaySynthesisInput(
          kind: PlaySynthesisKind.answered,
          summary:
              'Você tem ${analysis.occupancyCount} compromisso(s)$period$window. '
              'Horário livre: $free.',
          sections: sections,
        );
    }
    return null;
  }

  static String _conflictMessage(String pair) {
    final parts = pair.split('|');
    if (parts.length < 2) return 'Horários sobrepostos: $pair';
    return '${parts[0]} e ${parts[1]} têm horários sobrepostos.';
  }

  /// Only a fully free interval describes the queried window with certainty, so
  /// the phrase is only produced there — never guessed otherwise.
  static String _analysisWindowPhrase(PlayModuleQueryAnalysis analysis) {
    if (analysis.status != 'free') return '';
    if (analysis.freeIntervals.length != 1) return '';
    return ' das ${_formatInterval(analysis.freeIntervals.first)}'
        .replaceFirst('-', ' às ');
  }

  static String _formatInterval(PlayModuleQueryInterval interval) {
    final end = interval.end;
    final endLabel = (end.hour == 0 && end.minute == 0)
        ? '24:00'
        : _hhmm(end);
    return '${_hhmm(interval.start)}-$endLabel';
  }

  static String _hhmm(DateTime value) {
    final h = value.hour.toString().padLeft(2, '0');
    final m = value.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  /// A read that found nothing is still an answer: a free agenda is good news,
  /// not a technical "no results" notice. When the user spoke in relative terms
  /// ("hoje", "amanhã"), the reply answers in the same terms.
  static String _emptySummary(
    PlayQueryPlannerExecutionResult execution,
    PlayDateResolution? dateResolution,
  ) {
    final when = _emptyWhen(dateResolution);
    final modules = execution.results.keys.toSet();
    final agendaOnly =
        modules.isNotEmpty &&
        modules.every((module) => module == PlayModule.agenda.name);
    if (agendaOnly) return 'Sua agenda está livre$when. 👍';
    return 'Não tenho nada registrado$when.';
  }

  /// " amanhã (24/07/2026)" when the turn used a relative day, " para o dia
  /// 24/07/2026" otherwise, "" when no period was mentioned.
  static String _emptyWhen(PlayDateResolution? resolution) {
    final day = _relativeDay(resolution?.originalPhrase);
    if (day.isEmpty) return _periodPhrase(resolution) ?? '';
    final label = resolution?.label?.trim();
    final single = resolution?.kind == PlayDateResolutionKind.single;
    if (single && label != null && label.isNotEmpty) return ' $day ($label)';
    return ' $day';
  }

  /// Relative day the user actually said, in conversational PT-BR.
  static String _relativeDay(String? originalPhrase) {
    final phrase = originalPhrase?.trim().toLowerCase();
    if (phrase == null || phrase.isEmpty) return '';
    const terms = <String, String>{
      'depois de amanhã': 'depois de amanhã',
      'depois de amanha': 'depois de amanhã',
      'anteontem': 'anteontem',
      'amanhã': 'amanhã',
      'amanha': 'amanhã',
      'hoje': 'hoje',
      'ontem': 'ontem',
    };
    for (final entry in terms.entries) {
      if (phrase.contains(entry.key)) return entry.value;
    }
    return '';
  }

  static String? _periodPhrase(PlayDateResolution? resolution) {    if (resolution == null || !resolution.resolved) return '';
    final label = resolution.label?.trim();
    if (label == null || label.isEmpty) return '';
    return switch (resolution.kind) {
      PlayDateResolutionKind.single => ' para o dia $label',
      PlayDateResolutionKind.window => ' para o período de $label',
      PlayDateResolutionKind.none => '',
    };
  }

  static String _dateSuffix(PlayDateResolution? resolution) {
    final label = resolution?.label?.trim();
    if (label == null || label.isEmpty) return '';
    return switch (resolution?.kind) {
      PlayDateResolutionKind.single => ' para $label',
      PlayDateResolutionKind.window => ' no período de $label',
      PlayDateResolutionKind.none => '',
      null => '',
    };
  }

  static String? _timeOf(String? iso) {
    if (iso == null || iso.trim().isEmpty) return null;
    final trimmed = iso.trim();
    // C2 adapters expose civil days ("yyyy-mm-dd") for some modules; a missing
    // time component must never be rendered as a fake "00h".
    final hasTime = trimmed.contains('T') || trimmed.contains(' ');
    if (!hasTime) return null;
    final parsed = DateTime.tryParse(trimmed);
    if (parsed == null) return null;
    final hour = parsed.hour;
    final minute = parsed.minute;
    if (minute == 0) return '${hour}h';
    return '${hour}h${minute.toString().padLeft(2, '0')}';
  }

  static String? _totalBr(String? cents) {
    if (cents == null) return null;
    final value = int.tryParse(cents);
    if (value == null) return null;
    final negative = value < 0;
    final abs = value.abs();
    final reais = abs ~/ 100;
    final centavos = (abs % 100).toString().padLeft(2, '0');
    final digits = reais.toString();
    final buf = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      final fromEnd = digits.length - i;
      if (i > 0 && fromEnd % 3 == 0) buf.write('.');
      buf.write(digits[i]);
    }
    return '${negative ? '-' : ''}R\$ $buf,$centavos';
  }

  static String? _quoteStatusLabel(String? status) {
    return switch (status) {
      'draft' => 'Rascunho',
      'sent' => 'Enviado',
      'approved' => 'Aprovado',
      'rejected' => 'Recusado',
      'cancelled' => 'Cancelado',
      _ => null,
    };
  }

  static String? _clean(String? value) {
    if (value == null) return null;
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  static String _slug(String value) {
    return value
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
  }

  static const int _maxItemsPerSection = 6;
}
