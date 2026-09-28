import '../../assistant/domain/play_agenda_actions/play_agenda_actions.dart';
import '../../assistant/domain/play_agenda_tools/play_agenda_tools.dart';

/// Stages agenda mutations: real validation and a real conflict check over the
/// existing agenda tools, then performs the real write after confirmation.
///
/// [execute] only writes when a [PlayAgendaEventWritePort] was injected. Without
/// one it keeps the safe behavior of refusing to pretend: the DJ cannot
/// announce a change that did not happen.
class LocalAgendaActionPlanner implements PlayAgendaActionPort {
  LocalAgendaActionPlanner(this._agendaTools, {this._writer});

  final PlayAgendaToolPort _agendaTools;

  /// Real write surface. Null means "read-only build": nothing is written and
  /// no success is ever reported.
  final PlayAgendaEventWritePort? _writer;

  @override
  Future<PlayAgendaActionPlan> prepare({
    required PlayAgendaActionRequest request,
    required bool enabled,
  }) async {
    if (!enabled) {
      return PlayAgendaActionPlan(
        actionId: request.actionId,
        state: PlayAgendaActionState.invalid,
        request: request,
        summary: 'Não posso alterar a agenda nesta configuração.',
      );
    }

    final missing = PlayAgendaActionValidator.validate(request);
    if (missing.isNotEmpty) {
      return PlayAgendaActionPlan(
        actionId: request.actionId,
        state: PlayAgendaActionState.invalid,
        request: request,
        summary: 'Para seguir eu preciso de: ${missing.join(', ')}.',
        missingFields: missing,
      );
    }

    // Cancelling frees a slot; it can never collide with anything.
    if (request.actionId != PlayAgendaActionId.cancelEvent) {
      final conflicts = await _conflictsFor(request, enabled: enabled);
      if (conflicts.isNotEmpty) {
        return PlayAgendaActionPlan(
          actionId: request.actionId,
          state: PlayAgendaActionState.conflict,
          request: request,
          summary:
              'Esse horário colide com ${conflicts.join(', ')}. '
              'Quer que eu ajuste o horário antes de seguir?',
          conflictTitles: conflicts,
        );
      }
    }

    return PlayAgendaActionPlan(
      actionId: request.actionId,
      state: PlayAgendaActionState.awaitingConfirmation,
      request: request,
      summary: _pendingSummary(request),
    );
  }

  /// Performs the real write after confirmation.
  ///
  /// Success is only reported when the injected writer confirms the record was
  /// really persisted; without a writer (read-only build) nothing is attempted.
  @override
  Future<PlayAgendaActionExecutionResult> execute({
    required PlayAgendaActionPlan plan,
    required bool userConfirmed,
  }) async {
    if (!userConfirmed) {
      return PlayAgendaActionExecutionResult.notAttempted(
        plan.actionId,
        reason: 'O usuário ainda não confirmou a alteração.',
      );
    }
    if (!plan.canExecute) {
      return PlayAgendaActionExecutionResult.notAttempted(
        plan.actionId,
        reason: 'O plano não está pronto para execução.',
      );
    }
    final writer = _writer;
    if (writer == null) {
      return PlayAgendaActionExecutionResult.notAttempted(
        plan.actionId,
        reason:
            'A gravação na agenda ainda não está habilitada. Nada foi alterado.',
      );
    }
    if (plan.actionId != PlayAgendaActionId.createEvent) {
      return PlayAgendaActionExecutionResult.notAttempted(
        plan.actionId,
        reason: 'Ainda não consigo alterar ou cancelar eventos na agenda.',
      );
    }

    final request = plan.request;
    final title = request.title?.trim() ?? '';
    final start = request.start;
    final end = request.end;
    if (title.isEmpty || start == null || end == null) {
      return PlayAgendaActionExecutionResult.notAttempted(
        plan.actionId,
        reason: 'O plano não está pronto para execução.',
      );
    }

    try {
      final write = await writer.createEvent(
        title: title,
        start: start,
        end: end,
        notes: request.notes,
      );
      if (!write.succeeded) {
        return PlayAgendaActionExecutionResult(
          actionId: plan.actionId,
          succeeded: false,
          failureReason:
              write.failureReason ?? 'não foi possível gravar na agenda',
        );
      }
      return PlayAgendaActionExecutionResult(
        actionId: plan.actionId,
        succeeded: true,
        message: 'Evento "$title" criado na agenda.',
        verified: write.verified,
      );
    } catch (_) {
      return PlayAgendaActionExecutionResult(
        actionId: plan.actionId,
        succeeded: false,
        failureReason: 'houve um erro inesperado ao gravar na agenda',
      );
    }
  }

  /// Collisions between the *proposed* window and what already exists.
  ///
  /// Uses `checkAvailability` (which occupations overlap this exact slot) rather
  /// than `checkConflicts` (which reports overlaps between two existing
  /// entries) — a new event cannot conflict with itself.
  Future<List<String>> _conflictsFor(
    PlayAgendaActionRequest request, {
    required bool enabled,
  }) async {
    final start = request.start;
    final end = request.end;
    if (start == null || end == null) return const [];
    final result = await _agendaTools.execute(
      request: PlayAgendaToolRequest(
        toolId: PlayAgendaToolId.checkAvailability,
        date: start,
        periodStart: start,
        periodEnd: end,
      ),
      enabled: enabled,
    );
    if (result.isFailure) {
      // An unknown agenda is not a free agenda: block instead of proceeding.
      return const ['uma verificação indisponível no momento'];
    }
    if (result.availability?.isFree ?? false) return const [];
    return [
      for (final record in result.records) record.displayName,
    ];
  }

  /// The sentence the user reads before confirming. For a creation it comes
  /// from the same renderer used after the write, fed with the exact payload
  /// that will be executed — the summary can never describe something else.
  static String _pendingSummary(PlayAgendaActionRequest request) {
    if (request.actionId == PlayAgendaActionId.createEvent) {
      return PlayAgendaEventSummary.confirmation(
        title: request.title,
        start: request.start,
        end: request.end,
        venue: request.venue,
      );
    }
    final title = request.title?.trim();
    final action = switch (request.actionId) {
      PlayAgendaActionId.createEvent => 'criar',
      PlayAgendaActionId.editEvent => 'alterar',
      PlayAgendaActionId.cancelEvent => 'cancelar',
    };
    final buffer = StringBuffer('Posso $action ');
    if (title != null && title.isNotEmpty) {
      buffer.write('"$title"');
    } else {
      buffer.write('${request.eventReference?.trim()}');
    }
    if (request.hasWindow) {
      buffer.write(' de ${_hhmm(request.start!)} às ${_hhmm(request.end!)}');
    }
    final venue = request.venue?.trim();
    if (venue != null && venue.isNotEmpty) buffer.write(' em $venue');
    buffer.write('. Confirma?');
    return buffer.toString();
  }

  static String _hhmm(DateTime value) {
    final h = value.hour.toString().padLeft(2, '0');
    final m = value.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }
}
