import 'play_agenda_action_request.dart';

/// PLAY Agenda action port — the mutation surface of the DJ PRO AI.
///
/// Split in two on purpose: [prepare] is safe to call at any time (validation +
/// conflict check, no write), while [execute] may only be called with a plan in
/// [PlayAgendaActionState.awaitingConfirmation] — i.e. after the user confirmed.
///
/// There is no production implementation of [execute] yet. Until the write path
/// exists, callers get "not attempted" instead of an invented success.
abstract class PlayAgendaActionPort {
  /// Stages the mutation: validates the intent and checks the agenda for
  /// conflicts. Never writes.
  Future<PlayAgendaActionPlan> prepare({
    required PlayAgendaActionRequest request,
    required bool enabled,
  });

  /// Performs the write after confirmation. Implementations must return
  /// `succeeded: false` unless the ERP really confirmed the operation.
  Future<PlayAgendaActionExecutionResult> execute({
    required PlayAgendaActionPlan plan,
    required bool userConfirmed,
  });
}
