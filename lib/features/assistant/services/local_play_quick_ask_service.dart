import '../../../../core/formatting/brazilian_date_format.dart';
import '../domain/play_agenda_tools/play_agenda_period_parser.dart';
import '../domain/play_agenda_tools/play_agenda_tool_id.dart';
import '../domain/play_date_resolution/play_date_resolution.dart';
import '../domain/play_module_query/play_module_query.dart';
import '../domain/play_query_planner/play_query_planner.dart';
import '../domain/play_quick_ask/play_quick_ask.dart';
import '../models/assistant_parse_issue_type.dart';
import '../utils/assistant_text_normalizer.dart';
import 'assistant_capabilities.dart';
import 'local_play_query_planner_executor.dart';

/// Compact Agenda search behind the small "Pergunte sobre sua agenda..." box.
///
/// Reuses the SAME read path as the full DJ PRO AI screen — the deterministic
/// query planner (C3) over the module query port (C2), which serves the Agenda
/// through the DJ PRO AI tool surface (`AgendaToolsQueryPort`). There is no
/// second pipeline and no second brain: the box only decides between answering
/// inline and handing the turn over to the full screen.
///
/// Read-only by construction, and deliberately NARROW. It answers only what a
/// fast look at the Agenda can answer: ONE day (or the next event) of the same
/// read the full screen performs. Everything else hands the turn over to the
/// full DJ PRO AI screen through
/// [PlayQuickAskOutcome.forwardsToAssistant] — quotes, clients, stock, a write
/// action, a phrase the shared date layer cannot pin to a single day, a
/// multi-day period, a failed read. The box never guesses to look helpful.
class LocalPlayQuickAskService {
  LocalPlayQuickAskService({
    required this._port,
    PlayQueryPlanner? planner,
    AssistantCapabilities? capabilities,
    DateTime Function()? clock,
    DateTime? fallbackDay,
  }) : _planner = planner ?? const PlayQueryPlanner(),
       _capabilities = capabilities ?? AssistantCapabilities.localPlayUi(),
       _clock = clock ?? DateTime.now,
       _fallbackDay = fallbackDay == null
           ? null
           : DateTime(fallbackDay.year, fallbackDay.month, fallbackDay.day);

  final PlayModuleQueryPort _port;
  final PlayQueryPlanner _planner;
  final AssistantCapabilities _capabilities;
  final DateTime Function() _clock;

  /// Dia em foco na Agenda. A caixa vive DENTRO da Agenda, então uma frase sem
  /// data ("tenho evento depois das 20h?") é respondida sobre o dia que está na
  /// tela — nunca sobre um dia inventado. Sem dia em foco, a frase sem data
  /// segue para a tela do DJ PRO AI, que pergunta qual é o dia.
  final DateTime? _fallbackDay;

  /// How many events the compact answer lists before summarizing the rest.
  static const int maxListedEvents = 3;

  Future<PlayQuickAskOutcome> ask(String phrase) async {
    final text = phrase.trim();
    if (text.isEmpty) return const PlayQuickAskOutcome.forwardsToAssistant();

    final resolution = LocalPlayDateResolver(clock: _clock).resolve(text);

    // AJUSTE FINAL DA AGENDA — o que a caixa NÃO responde (encaminha):
    //
    // 1. datas CONFLITANTES: a própria camada de datas do DJ PRO AI encontrou
    //    duas datas diferentes na frase. Escolher uma seria inventar.
    // 2. PERÍODO com mais de um dia (semana, mês, intervalo): o resumo de
    //    vários dias é da tela completa do DJ PRO AI. A caixa responde sobre um
    //    dia — ou sobre o próximo evento —, nunca sobre um intervalo.
    if (resolution.issues.contains(AssistantParseIssueType.conflicting.name)) {
      return const PlayQuickAskOutcome.forwardsToAssistant();
    }
    final from = resolution.dateFrom;
    final to = resolution.dateTo;
    if (resolution.kind == PlayDateResolutionKind.window &&
        from != null &&
        to != null &&
        !_sameDay(from, to)) {
      return const PlayQuickAskOutcome.forwardsToAssistant();
    }

    final fallback = _fallbackDay;
    final dated = resolution.resolved
        ? resolution
        : (fallback == null ? resolution : PlayDateResolution.single(fallback));
    final fields = <String, Object?>{...dated.toFields()};

    // FEATURE-025 — a time-of-day window ("depois das 20h", "das 20h às 23h")
    // is composed with the resolved day, so the tools answer about a real slot
    // instead of the whole day. Same rule the full pipeline applies: only for a
    // single resolved day, otherwise the window would be ambiguous.
    final period = const PlayAgendaPeriodParser().parse(text);
    final anchorFrom = dated.dateFrom;
    final anchorTo = dated.dateTo;
    if (period != null &&
        !period.isFullDay &&
        anchorFrom != null &&
        anchorTo != null &&
        _sameDay(anchorFrom, anchorTo)) {
      final interval = period.onDay(anchorFrom);
      fields['periodFrom'] = interval.start.toIso8601String();
      fields['periodTo'] = interval.end.toIso8601String();
    }

    final PlayQueryPlannerExecutionResult execution;
    try {
      execution = await LocalPlayQueryPlannerExecutor(
        port: _port,
        planner: _planner,
      ).execute(
        input: PlayQueryPlannerInput(
          sourceText: text,
          intentTypeName: _intentTypeName(text),
          fields: fields,
          dateResolution: dated.resolved ? dated : null,
          capabilities: _capabilities,
        ),
        capabilities: _capabilities,
      );
    } catch (_) {
      // A failed read must never become a reassuring "nothing on your agenda".
      return const PlayQuickAskOutcome.forwardsToAssistant();
    }

    final steps = execution.plan.steps;
    if (!execution.executed || steps.isEmpty) {
      return const PlayQuickAskOutcome.forwardsToAssistant();
    }
    // The box answers the AGENDA part of the plan — it lives inside the Agenda
    // and that is its whole purpose. A plan with no Agenda step at all (quotes,
    // clients, stock, a write action or an ambiguous request) is not quick
    // Agenda search: the full DJ PRO AI screen takes over.
    if (!steps.any((step) => step.module == PlayModule.agenda)) {
      return const PlayQuickAskOutcome.forwardsToAssistant();
    }

    final result = execution.results[PlayModule.agenda.name];
    if (result == null ||
        (result.kind != PlayModuleQueryResultKind.found &&
            result.kind != PlayModuleQueryResultKind.notFound)) {
      return const PlayQuickAskOutcome.forwardsToAssistant();
    }

    final agendaStep = steps.firstWhere(
      (step) => step.module == PlayModule.agenda,
    );
    return PlayQuickAskOutcome.answer(
      _composeAnswer(
        result,
        dated,
        conflictQuestion:
            agendaStep.agendaTool == PlayAgendaToolId.checkConflicts,
      ),
    );
  }

  /// Deterministic intent name for the planner. Mirrors the planner's own
  /// precedence (conflicts → availability → keyword-driven listing) instead of
  /// guessing. Deliberately EMPTY when the wording carries no agenda marker: a
  /// default of "checkSchedule" would force an Agenda read for every sentence
  /// and make the box answer a quote question with "nothing on your agenda".
  static String _intentTypeName(String text) {
    final folded = AssistantTextNormalizer.fold(text);
    if (folded.contains('conflito')) return 'checkConflicts';
    const availability = [
      'livre',
      'disponivel',
      'estou ocupado',
      'tenho espaco',
      'tenho horario',
      'depois das',
      'antes das',
    ];
    for (final needle in availability) {
      if (folded.contains(needle)) return 'checkAvailability';
    }
    return '';
  }

  /// Compact PT-BR answer. Short by design: the box is a fast look at the
  /// Agenda, not a conversation.
  String _composeAnswer(
    PlayModuleQueryResult result,
    PlayDateResolution resolution, {
    bool conflictQuestion = false,
  }) {
    final where = _where(resolution);
    final analysis = result.analysis;

    final busyCount = analysis?.occupancyCount ?? result.records.length;

    if (analysis != null) {
      if (analysis.hasConflicts) {
        final pairs = analysis.conflictPairs.take(2).join(' · ');
        return 'Conflito$where: $pairs.';
      }
      if (analysis.status == 'free' || analysis.status == 'clear') {
        if (busyCount == 0) {
          return conflictQuestion
              ? 'Nenhum conflito$where.'
              : 'Nada na agenda$where.';
        }
        return conflictQuestion
            ? 'Nenhum conflito$where.'
            : 'Você está livre$where.';
      }
      final free = _intervalsLabel(analysis.freeIntervals);
      if (analysis.status == 'partial') {
        final plural = busyCount == 1 ? '' : 's';
        return 'Você tem $busyCount compromisso$plural$where'
            '${free == null ? '.' : ', livre das $free.'}';
      }
    }

    if (busyCount == 0) return 'Nada na agenda$where.';

    final lines = _eventLines(result);
    if (lines.isEmpty) return 'Agenda ocupada$where.';
    if (lines.length == 1 && busyCount == 1) return lines.first;

    final hidden = busyCount - lines.length;
    final tail = hidden > 0 ? ' · e mais $hidden' : '';
    return '$busyCount na agenda$where: ${lines.join(' · ')}$tail';
  }

  List<String> _eventLines(PlayModuleQueryResult result) {
    return result.records
        .take(maxListedEvents)
        .map(_eventLine)
        .where((line) => line.isNotEmpty)
        .toList(growable: false);
  }

  static String _eventLine(PlayModuleQueryRecord record) {
    final name = record.displayName.trim();
    final start = _time(record.attributes['startIso']);
    final end = _time(record.attributes['endIso']);
    if (start == null) return name;
    final slot = end == null ? start : '$start às $end';
    return name.isEmpty ? slot : '$name — $slot';
  }

  static String? _intervalsLabel(List<PlayModuleQueryInterval> intervals) {
    if (intervals.isEmpty) return null;
    return intervals.take(2).map((i) => i.label).join(' · ');
  }

  /// "Onde" da resposta, sempre em DATAS CONCRETAS. O rótulo da resolução pode
  /// ser a própria frase do usuário ("próximo evento"), e repetir isso na
  /// resposta não informaria nada.
  static String _where(PlayDateResolution resolution) {
    final from = resolution.dateFrom;
    if (from == null) return '';
    final to = resolution.dateTo;
    if (to == null || _sameDay(from, to)) {
      return ' em ${BrazilianDateFormat.format(from)}';
    }
    return ' de ${BrazilianDateFormat.format(from)} '
        'a ${BrazilianDateFormat.format(to)}';
  }

  static String? _time(Object? isoRaw) {
    final raw = isoRaw?.toString().trim();
    if (raw == null || raw.isEmpty) return null;
    final parsed = DateTime.tryParse(raw);
    if (parsed == null) return null;
    final h = parsed.hour.toString().padLeft(2, '0');
    final m = parsed.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}
