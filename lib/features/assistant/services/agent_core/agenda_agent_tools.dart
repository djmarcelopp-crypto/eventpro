import '../../domain/agent_core/agent_core.dart';
import '../../domain/play_agenda_actions/play_agenda_actions.dart';
import '../../domain/play_agenda_tools/play_agenda_tools.dart';

/// FASE 1 — real Agenda tools for the Agent Core.
///
/// Every handler delegates to a **real** service: reads go through
/// [PlayAgendaToolPort] (`LocalAgendaTools`, the same service the Agenda UI
/// uses) and the write goes through [PlayAgendaActionPort]
/// (`LocalAgendaActionPlanner` + `LocalAgendaEventWriter`), which already
/// performs EXECUTE → READ-BACK → VALIDATE. No second persistence path exists.
class QueryAgendaAgentTool implements AgentToolHandler {
  QueryAgendaAgentTool(this._tools, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final PlayAgendaToolPort _tools;
  final DateTime Function() _clock;

  @override
  String get name => 'query_agenda';

  @override
  AgentToolKind get kind => AgentToolKind.read;

  @override
  Future<AgentToolResult> handle(
    AgentToolCall call,
    AgentToolContext context,
  ) async {
    final from = _parseDate(call.stringArg('dateFrom')) ?? _today();
    final to = _parseDate(call.stringArg('dateTo')) ?? from;
    final titleContains = call.stringArg('titleContains');

    final result = await _tools.execute(
      request: PlayAgendaToolRequest(
        toolId: titleContains == null
            ? PlayAgendaToolId.getEventsByDateRange
            : PlayAgendaToolId.findEvent,
        date: from,
        windowFrom: from,
        windowTo: to,
        term: titleContains,
        now: _clock(),
      ),
      enabled: true,
    );

    if (result.isFailure) {
      return AgentToolResult.failure(
        callId: call.id,
        name: name,
        error: result.failureMessage ?? 'agenda_unavailable',
      );
    }
    return AgentToolResult(
      callId: call.id,
      name: name,
      ok: true,
      data: {
        'status': result.status.name,
        'totalMatched': result.totalMatched,
        'records': [
          for (final record in result.records)
            {
              'title': record.displayName,
              if (record.startIso != null) 'startIso': record.startIso,
              if (record.endIso != null) 'endIso': record.endIso,
              if (record.venue != null) 'venue': record.venue,
            },
        ],
        if (result.warnings.isNotEmpty) 'warnings': result.warnings,
      },
    );
  }

  DateTime _today() {
    final now = _clock();
    return DateTime(now.year, now.month, now.day);
  }

  static DateTime? _parseDate(String? raw) {
    if (raw == null) return null;
    final parsed = DateTime.tryParse(raw);
    if (parsed == null) return null;
    return DateTime(parsed.year, parsed.month, parsed.day);
  }
}

/// FASE 1 — availability (`free`/`busy`/`partial`) for a day or an explicit
/// window, backed by the real agenda analyzer.
class CheckAvailabilityAgentTool implements AgentToolHandler {
  CheckAvailabilityAgentTool(this._tools, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final PlayAgendaToolPort _tools;
  final DateTime Function() _clock;

  @override
  String get name => 'check_availability';

  @override
  AgentToolKind get kind => AgentToolKind.read;

  @override
  Future<AgentToolResult> handle(
    AgentToolCall call,
    AgentToolContext context,
  ) async {
    final date =
        _parseDateTime(call.stringArg('date')) ??
        _parseDateTime(call.stringArg('periodStart')) ??
        _clock();
    final periodStart = _parseDateTime(call.stringArg('periodStart'));
    final periodEnd = _parseDateTime(call.stringArg('periodEnd'));

    final result = await _tools.execute(
      request: PlayAgendaToolRequest(
        toolId: PlayAgendaToolId.checkAvailability,
        date: DateTime(date.year, date.month, date.day),
        periodStart: periodStart,
        periodEnd: periodEnd,
      ),
      enabled: true,
    );

    if (result.isFailure) {
      return AgentToolResult.failure(
        callId: call.id,
        name: name,
        error: result.failureMessage ?? 'agenda_unavailable',
      );
    }
    final availability = result.availability;
    return AgentToolResult(
      callId: call.id,
      name: name,
      ok: true,
      data: {
        'status': availability?.status ?? 'unknown',
        'occupancyCount': availability?.occupancyCount ?? 0,
        'freeIntervals': [
          for (final free in availability?.freeIntervals ?? const [])
            {
              'startMinutes': free.start.hour * 60 + free.start.minute,
              'endMinutes': free.end.hour * 60 + free.end.minute,
            },
        ],
        'records': [
          for (final record in result.records)
            {
              'title': record.displayName,
              if (record.startIso != null) 'startIso': record.startIso,
              if (record.endIso != null) 'endIso': record.endIso,
            },
        ],
      },
    );
  }

  static DateTime? _parseDateTime(String? raw) {
    if (raw == null) return null;
    return DateTime.tryParse(raw);
  }
}

/// FASE 1 — `create_event`, a **write** tool.
///
/// [prepare] is the safe stage the Write Guard runs before asking for
/// confirmation (validation + real conflict check). [handle] only runs after
/// the user confirmed and reuses the production write port, which reads the
/// record back before reporting success.
class CreateEventAgentTool extends AgentWriteToolHandler {
  CreateEventAgentTool(this._port);

  final PlayAgendaActionPort _port;

  static const int defaultDurationMinutes = 60;

  @override
  String get name => 'create_event';

  @override
  Future<AgentWritePreparation> prepare(
    AgentToolCall call,
    AgentToolContext context,
  ) async {
    final title = call.stringArg('title');
    if (title == null) {
      return AgentWritePreparation.blocked(
        question: 'Qual será o nome do compromisso?',
        missingSlots: const ['title'],
      );
    }
    final start = _parseDateTime(call.stringArg('start'));
    if (start == null) {
      final day = call.stringArg('date');
      return AgentWritePreparation.blocked(
        question: day == null
            ? 'Para qual dia devo criar esse compromisso?'
            : 'Qual o horário de início?',
        missingSlots: day == null ? const ['date'] : const ['start'],
      );
    }

    final request = _buildRequest(call, title, start);
    final plan = await _port.prepare(request: request, enabled: true);
    switch (plan.state) {
      case PlayAgendaActionState.invalid:
        return AgentWritePreparation.blocked(
          question: _questionFor(plan.missingFields),
          missingSlots: plan.missingFields,
        );
      case PlayAgendaActionState.conflict:
        return AgentWritePreparation.blocked(
          question:
              'Esse horário colide com ${plan.conflictTitles.join(', ')}. '
              'Quer que eu ajuste o horário antes de seguir?',
          conflicts: plan.conflictTitles,
        );
      case PlayAgendaActionState.awaitingConfirmation:
        return AgentWritePreparation(
          canProceed: true,
          summary: plan.summary,
        );
      case PlayAgendaActionState.executing:
      case PlayAgendaActionState.executed:
      case PlayAgendaActionState.failed:
        return AgentWritePreparation.blocked(
          question: 'Não consegui preparar essa criação na agenda.',
        );
    }
  }

  @override
  Future<AgentToolResult> handle(
    AgentToolCall call,
    AgentToolContext context,
  ) async {
    final title = call.stringArg('title');
    final start = _parseDateTime(call.stringArg('start'));
    if (title == null || start == null) {
      return AgentToolResult.failure(
        callId: call.id,
        name: name,
        error: 'invalid_create_event_payload',
      );
    }

    // Re-checks conflicts: the agenda may have changed since the preview.
    final request = _buildRequest(call, title, start);
    final plan = await _port.prepare(request: request, enabled: true);
    if (plan.isBlocked) {
      return AgentToolResult.failure(
        callId: call.id,
        name: name,
        error: plan.summary,
        data: {'state': plan.state.name},
      );
    }

    final execution = await _port.execute(plan: plan, userConfirmed: true);
    if (!execution.succeeded) {
      return AgentToolResult.failure(
        callId: call.id,
        name: name,
        error: execution.failureReason ?? 'a agenda não confirmou a gravação',
      );
    }

    final verified = execution.verified;
    final data = <String, Object?>{};
    if (verified != null) {
      data['verified'] = {
        'title': verified.title,
        'startIso': verified.start.toIso8601String(),
        'endIso': verified.end.toIso8601String(),
        if (verified.notes != null) 'notes': verified.notes,
      };
      data['summary'] = PlayAgendaEventSummary.description(
        title: verified.title,
        start: verified.start,
        end: verified.end,
        venue: request.venue,
      );
    }
    return AgentToolResult(
      callId: call.id,
      name: name,
      ok: true,
      verified: true,
      mutatesErp: true,
      data: data,
    );
  }

  PlayAgendaActionRequest _buildRequest(
    AgentToolCall call,
    String title,
    DateTime start,
  ) {
    final end =
        _parseDateTime(call.stringArg('end')) ??
        start.add(const Duration(minutes: defaultDurationMinutes));
    final session = PlayAgendaActionSession(
      title: title,
      day: DateTime(start.year, start.month, start.day),
      startMinutes: start.hour * 60 + start.minute,
      endMinutes: end.hour * 60 + end.minute,
      venue: call.stringArg('location'),
      notes: call.stringArg('notes'),
    );
    return session.toRequest();
  }

  static String _questionFor(List<String> missing) {
    if (missing.contains('title')) return 'Qual será o nome do compromisso?';
    if (missing.contains('start') || missing.contains('end')) {
      return 'Qual o horário de início e término?';
    }
    return 'Preciso de mais uma informação para seguir.';
  }

  static DateTime? _parseDateTime(String? raw) {
    if (raw == null) return null;
    return DateTime.tryParse(raw);
  }
}
