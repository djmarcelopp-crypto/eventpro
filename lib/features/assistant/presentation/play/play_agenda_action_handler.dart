import '../../domain/play_agenda_actions/play_agenda_actions.dart';
import '../../utils/assistant_text_normalizer.dart';
import 'play_turn_state.dart';

/// CP-P7 — the CAMADA 2 Agenda mutation flow, moved verbatim out of
/// `PlayLocalPipeline`.
///
/// INTENT → VALIDATION → CONFLICT → CONFIRMATION → EXECUTE → VERIFY. Returns
/// `null` when the turn is not an Agenda mutation, so the read pipeline and the
/// conversational path keep their exact previous behavior.
///
/// The handler decides **what the turn says** and whether it wrote; it never
/// shapes the presentation result. `PlayPipelineResult` stays in the pipeline
/// and is assembled there from [PlayAgendaActionTurnOutcome], because it is
/// declared next to the pipeline and moving it here would create an import
/// cycle — the same reason the turn's memory bookkeeping stays out too.
///
/// What it mutates is the pipeline's own [PlayTurnState], passed by reference,
/// so the draft/confirmation lifecycle is exactly what it was when the code
/// lived inline.
class PlayAgendaActionHandler {
  PlayAgendaActionHandler({DateTime Function()? clock})
    : _fields = PlayAgendaActionFieldExtractor(clock: clock ?? DateTime.now);

  /// Deterministic Agenda mutation grammar. Pure and injectable;
  /// never uses the model to decide that something must be written.
  static const PlayAgendaActionIntentResolver _intent =
      PlayAgendaActionIntentResolver();

  final PlayAgendaActionFieldExtractor _fields;

  Future<PlayAgendaActionTurnOutcome?> handleTurn(
    PlayAgendaActionTurnInput input,
  ) async {
    final port = input.port;
    if (port == null || !input.enabled) return null;

    final folded = AssistantTextNormalizer.fold(input.rawText).trim();
    if (folded.isEmpty) return null;

    final pending = input.state.pendingAgendaAction;
    if (pending != null) {
      if (PlayAgendaActionSession.isDenial(folded)) {
        input.state.pendingAgendaAction = null;
        return _outcome(
          replyText: 'Entendido. Não vou criar esse evento na agenda.',
        );
      }
      if (PlayAgendaActionSession.isAffirmation(folded) &&
          pending.awaitingConfirmation) {
        return _execute(
          pending: pending,
          port: port,
          state: input.state,
          correlationId: input.correlationId,
          userText: input.rawText,
        );
      }
    }

    final intent = _intent.resolve(input.rawText);
    if (pending == null && !intent.isMutation) return null;

    if (pending == null && intent.kind != PlayAgendaActionKind.createEvent) {
      // EDIT/CANCEL are the next checkpoint. Nothing is written and the DJ says
      // so instead of pretending (or falling back to a generic questionnaire).
      return _outcome(
        replyText: intent.kind == PlayAgendaActionKind.cancelEvent
            ? 'Ainda não consigo cancelar eventos pela agenda nesta versão. '
                  'Nada foi alterado.'
            : 'Ainda não consigo alterar eventos pela agenda nesta versão. '
                  'Nada foi alterado.',
      );
    }

    // The slot the DJ has just asked for decides how a bare value in this turn
    // is read: an answer to "E o horário de término?" is the end, and can never
    // overwrite the start the user already informed.
    final fields = _fields.extract(
      input.rawText,
      answering: pending?.pendingSlot,
    );

    if (pending != null && !intent.isMutation) {
      // A new consultation ("como está minha agenda?", "e a equipe?") ends the
      // draft: the partial event is dropped so the DJ answers what was asked.
      if (_intent.looksLikeConsultation(input.rawText)) {
        input.state.pendingAgendaAction = null;
        return null;
      }
      if (fields.isEmpty) {
        // The user did try to answer, but with something the extractor cannot
        // read ("duas horas depois"). Nothing is guessed and the partial event
        // is kept — the DJ asks again instead of restarting the conversation.
        input.state.pendingAgendaAction = pending.withAwaitingConfirmation(
          false,
        );
        return _outcome(
          replyText:
              'Desculpe, não consegui entender. '
              '${pending.nextQuestion ?? 'Pode repetir essa informação?'}',
        );
      }
    }

    final session = (pending ?? const PlayAgendaActionSession()).merge(fields);
    return _advance(
      session: session,
      port: port,
      state: input.state,
      correlationId: input.correlationId,
      userText: input.rawText,
    );
  }

  /// Asks exactly what is missing, reports a real conflict, or presents what
  /// would be created and waits for confirmation. Never writes.
  Future<PlayAgendaActionTurnOutcome> _advance({
    required PlayAgendaActionSession session,
    required PlayAgendaActionPort port,
    required PlayTurnState state,
    required String correlationId,
    required String userText,
  }) async {
    final question = session.nextQuestion;
    if (question != null) {
      state.pendingAgendaAction = session.withAwaitingConfirmation(false);
      return _outcome(replyText: question);
    }

    final plan = await port.prepare(
      request: session.toRequest(),
      enabled: true,
    );

    switch (plan.state) {
      case PlayAgendaActionState.invalid:
        // An inverted window is asked again instead of being written.
        final cleaned = plan.missingFields.contains('end')
            ? session.withoutEnd()
            : session;
        state.pendingAgendaAction = cleaned.withAwaitingConfirmation(false);
        return _outcome(
          replyText:
              cleaned.nextQuestion ??
              'Preciso de mais uma informação para seguir.',
        );
      case PlayAgendaActionState.conflict:
        state.pendingAgendaAction = session.withAwaitingConfirmation(false);
        return _outcome(
          replyText:
              'Esse horário colide com ${plan.conflictTitles.join(', ')}. '
              'Quer que eu ajuste o horário antes de criar?',
        );
      case PlayAgendaActionState.awaitingConfirmation:
        state.pendingAgendaAction = session.withAwaitingConfirmation(true);
        // The preview is the payload itself: the same renderer and the same
        // request that would be executed.
        return _outcome(replyText: plan.summary);
      case PlayAgendaActionState.executing:
      case PlayAgendaActionState.executed:
      case PlayAgendaActionState.failed:
        state.pendingAgendaAction = null;
        return _outcome(
          replyText:
              'Não consegui preparar essa criação na agenda. Nada foi alterado.',
        );
    }
  }

  /// Executes a confirmed creation. Re-checks conflicts first (the agenda may
  /// have changed since the preview) and only reports success when the write
  /// port really confirmed the record.
  Future<PlayAgendaActionTurnOutcome> _execute({
    required PlayAgendaActionSession pending,
    required PlayAgendaActionPort port,
    required PlayTurnState state,
    required String correlationId,
    required String userText,
  }) async {
    final plan = await port.prepare(
      request: pending.toRequest(),
      enabled: true,
    );

    if (plan.isBlocked) {
      final cleared = plan.state == PlayAgendaActionState.invalid
          ? pending.withoutEnd()
          : pending;
      final waiting = cleared.withAwaitingConfirmation(false);
      state.pendingAgendaAction = waiting;
      return _outcome(
        replyText: plan.state == PlayAgendaActionState.conflict
            ? 'Antes de criar, esse horário passou a colidir com '
                  '${plan.conflictTitles.join(', ')}. Quer ajustar o horário?'
            : (waiting.nextQuestion ??
                  'Preciso de mais uma informação para seguir.'),
      );
    }

    final result = await port.execute(plan: plan, userConfirmed: true);
    state.pendingAgendaAction = null;

    if (result.succeeded) {
      // Success is reported from the record the write port read back from the
      // Agenda — never from the intent that was prepared.
      final verified = result.verified;
      final summary = verified == null
          ? pending.describe()
          : PlayAgendaEventSummary.description(
              title: verified.title,
              start: verified.start,
              end: verified.end,
              venue: pending.venue,
            );
      return _outcome(
        replyText: 'Evento criado com sucesso: $summary.',
        altersErp: true,
        executes: true,
      );
    }

    return _outcome(
      replyText:
          'Não consegui criar o evento porque '
          '${result.failureReason ?? 'a agenda não confirmou a gravação'}. '
          'Nada foi alterado.',
    );
  }

  /// Deterministic outcome for an answered Agenda action turn. Never asserts
  /// success unless the caller really verified it ([altersErp]/[executes] are
  /// only true after a confirmed write).
  PlayAgendaActionTurnOutcome _outcome({
    required String replyText,
    bool altersErp = false,
    bool executes = false,
  }) {
    return PlayAgendaActionTurnOutcome(
      replyText: replyText,
      altersErp: altersErp,
      executes: executes,
    );
  }
}

/// Everything the Agenda mutation flow needs from the turn.
class PlayAgendaActionTurnInput {
  const PlayAgendaActionTurnInput({
    required this.rawText,
    required this.correlationId,
    required this.port,
    required this.enabled,
    required this.state,
  });

  final String rawText;
  final String correlationId;

  /// The Agenda **mutation** surface. Null (or a disabled capability) means the
  /// turn is not an Agenda action and the read pipeline answers it.
  final PlayAgendaActionPort? port;
  final bool enabled;

  /// The pipeline's turn state, shared by reference.
  final PlayTurnState state;
}

/// What an answered Agenda action turn decided. The pipeline turns it into the
/// reply payload; the flags are only true after a confirmed write.
class PlayAgendaActionTurnOutcome {
  const PlayAgendaActionTurnOutcome({
    required this.replyText,
    this.altersErp = false,
    this.executes = false,
  });

  final String replyText;
  final bool altersErp;
  final bool executes;
}
