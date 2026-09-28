import 'package:eventpro/features/assistant/domain/play_agenda_actions/play_agenda_actions.dart';
import 'package:eventpro/features/assistant/presentation/play/play_agenda_action_handler.dart';
import 'package:eventpro/features/assistant/presentation/play/play_local_pipeline.dart';
import 'package:eventpro/features/assistant/presentation/play/play_turn_state.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:flutter_test/flutter_test.dart';

/// CP-P7 — `PlayAgendaActionHandler` é a **movimentação literal** do fluxo
/// CAMADA 2 (INTENT → VALIDATION → CONFLICT → CONFIRMATION → EXECUTE → VERIFY)
/// que vivia embutido em `PlayLocalPipeline`.
///
/// A suíte cobre o contrato que a extração tem de preservar:
///
/// * **o gate** — sem porta, sem capability ou sem mutation não é turno de
///   Agenda, e a leitura segue intocada (retorna `null`, nada é preparado);
/// * **o rascunho** — negação, confirmação, consulta e resposta ilegível mexem
///   no `PlayTurnState` exatamente como antes;
/// * **nada é escrito sem confirmação** — `execute` só é chamado no caminho de
///   afirmação, e só o resultado do ERP pode afirmar sucesso;
/// * **a montagem do resultado fica no pipeline** — o handler devolve só a
///   decisão ([PlayAgendaActionTurnOutcome]) e o pipeline a transforma em
///   `PlayPipelineResult`.
void main() {
  final now = DateTime.utc(2026, 10, 1, 9);

  /// Porta falsa: roteiriza os estados de `prepare` e registra tudo o que foi
  /// pedido ao ERP. É o que permite exercitar cada ramo sem banco.
  ({_FakePort port, PlayAgendaActionHandler handler, PlayTurnState state})
  build() {
    return (
      port: _FakePort(),
      handler: PlayAgendaActionHandler(clock: () => now),
      state: PlayTurnState(),
    );
  }

  PlayAgendaActionTurnInput input({
    required String rawText,
    required PlayTurnState state,
    PlayAgendaActionPort? port,
    bool enabled = true,
    String correlationId = 'play-1-1000',
  }) {
    return PlayAgendaActionTurnInput(
      rawText: rawText,
      correlationId: correlationId,
      port: port,
      enabled: enabled,
      state: state,
    );
  }

  /// Um rascunho completo aguardando confirmação.
  PlayAgendaActionSession awaitingDraft() => const PlayAgendaActionSession(
    title: 'Aniversário',
    startMinutes: 18 * 60,
    endMinutes: 23 * 60,
    awaitingConfirmation: true,
  );

  group('CP-P7 — gate do turno de Agenda', () {
    test('1 sem porta o turno não é de Agenda', () async {
      final built = build();
      final r = await built.handler.handleTurn(
        input(
          rawText:
              'Quero agendar um aniversário para 10/10/2026 das 18h às 23h',
          state: built.state,
          port: null,
        ),
      );
      expect(r, isNull);
    });

    test('2 capability desligada não abre o fluxo', () async {
      final built = build();
      final r = await built.handler.handleTurn(
        input(
          rawText:
              'Quero agendar um aniversário para 10/10/2026 das 18h às 23h',
          state: built.state,
          port: built.port,
          enabled: false,
        ),
      );
      expect(r, isNull);
      expect(built.port.prepares, isEmpty);
    });

    test('3 texto vazio não abre o fluxo', () async {
      final built = build();
      final r = await built.handler.handleTurn(
        input(rawText: '   ', state: built.state, port: built.port),
      );
      expect(r, isNull);
    });

    test('4 pergunta de leitura não é mutation: nada é preparado', () async {
      final built = build();
      final r = await built.handler.handleTurn(
        input(
          rawText: 'como está minha agenda hoje?',
          state: built.state,
          port: built.port,
        ),
      );
      expect(r, isNull);
      expect(built.port.prepares, isEmpty);
      expect(built.state.pendingAgendaAction, isNull);
    });
  });

  group('CP-P7 — rascunho pendente', () {
    test('5 negação limpa o rascunho e responde', () async {
      final built = build();
      built.state.pendingAgendaAction = awaitingDraft();

      final r = await built.handler.handleTurn(
        input(
          rawText: 'não, deixa pra lá',
          state: built.state,
          port: built.port,
        ),
      );

      expect(r, isNotNull);
      expect(r!.replyText, contains('Não vou criar'));
      expect(built.state.pendingAgendaAction, isNull);
      expect(built.port.executes, isEmpty);
    });

    test('6 afirmação de rascunho aguardando confirmação executa', () async {
      final built = build();
      built.state.pendingAgendaAction = awaitingDraft();

      final r = await built.handler.handleTurn(
        input(rawText: 'Sim, pode criar', state: built.state, port: built.port),
      );

      expect(r, isNotNull);
      expect(built.port.executes, hasLength(1));
      // Só o ERP confirma; o handler reporta o que voltou dele.
      expect(r!.altersErp, isTrue);
      expect(r.executes, isTrue);
      expect(r.replyText, contains('Evento criado com sucesso'));
      expect(built.state.pendingAgendaAction, isNull);
    });

    test('7 afirmação sem confirmação pendente não executa', () async {
      final built = build();
      // Rascunho ainda em coleta: o "sim" não pode virar gravação.
      built.state.pendingAgendaAction = const PlayAgendaActionSession(
        awaitingConfirmation: false,
      );

      await built.handler.handleTurn(
        input(rawText: 'sim', state: built.state, port: built.port),
      );

      expect(built.port.executes, isEmpty);
    });

    test('8 consulta no meio do rascunho descarta o rascunho', () async {
      final built = build();
      built.state.pendingAgendaAction = awaitingDraft();

      final r = await built.handler.handleTurn(
        input(
          rawText: 'como está minha agenda hoje?',
          state: built.state,
          port: built.port,
        ),
      );

      // Devolve null para a leitura responder o que foi perguntado.
      expect(r, isNull);
      expect(built.state.pendingAgendaAction, isNull);
    });

    test('9 resposta ilegível mantém o rascunho e pergunta de novo', () async {
      final built = build();
      built.state.pendingAgendaAction = awaitingDraft();

      final r = await built.handler.handleTurn(
        input(
          rawText: 'duas horas depois',
          state: built.state,
          port: built.port,
        ),
      );

      expect(r, isNotNull);
      expect(r!.replyText, contains('não consegui entender'));
      // O rascunho sobrevive: nada é adivinhado e a conversa não recomeça.
      expect(built.state.pendingAgendaAction, isNotNull);
      expect(built.state.pendingAgendaAction!.awaitingConfirmation, isFalse);
      expect(built.port.executes, isEmpty);
    });
  });

  group('CP-P7 — cancelar/alterar fora do escopo', () {
    test('10 cancelar sem rascunho admite o limite e não escreve', () async {
      final built = build();
      final r = await built.handler.handleTurn(
        input(
          rawText: 'cancela o evento de amanhã',
          state: built.state,
          port: built.port,
        ),
      );

      expect(r, isNotNull);
      expect(r!.replyText, contains('Nada foi alterado'));
      expect(built.port.prepares, isEmpty);
      expect(built.port.executes, isEmpty);
      expect(r.altersErp, isFalse);
      expect(r.executes, isFalse);
    });
  });

  group('CP-P7 — estados de prepare', () {
    Future<PlayAgendaActionTurnOutcome?> run(
      _FakePort port,
      PlayTurnState state, {
      String rawText =
          'Quero agendar um aniversário para 10/10/2026 das 18h às 23h',
    }) {
      return PlayAgendaActionHandler(
        clock: () => now,
      ).handleTurn(input(rawText: rawText, state: state, port: port));
    }

    test('11 invalid pergunta de novo e não escreve', () async {
      final port = _FakePort()
        ..state = PlayAgendaActionState.invalid
        ..missingFields = const ['title'];
      final r = await run(port, PlayTurnState());

      expect(r, isNotNull);
      expect(port.prepares, hasLength(1));
      expect(port.executes, isEmpty);
    });

    test('12 conflict informa os títulos reais e não escreve', () async {
      final port = _FakePort()
        ..state = PlayAgendaActionState.conflict
        ..conflictTitles = const ['Casamento Silva'];
      final r = await run(port, PlayTurnState());

      expect(r!.replyText, contains('Casamento Silva'));
      expect(r.altersErp, isFalse);
      expect(port.executes, isEmpty);
    });

    test(
      '13 awaitingConfirmation apresenta o preview e trava no estado',
      () async {
        final port = _FakePort()
          ..state = PlayAgendaActionState.awaitingConfirmation
          ..summary = 'Posso criar "Aniversário".';
        final state = PlayTurnState();
        final r = await run(port, state);

        // O preview é o próprio payload, e nada foi gravado.
        expect(r!.replyText, 'Posso criar "Aniversário".');
        expect(r.altersErp, isFalse);
        expect(r.executes, isFalse);
        expect(port.executes, isEmpty);
        expect(state.pendingAgendaAction, isNotNull);
        expect(state.pendingAgendaAction!.awaitingConfirmation, isTrue);
      },
    );

    test('14 executing/executed vindos do prepare não viram sucesso', () async {
      for (final s in const [
        PlayAgendaActionState.executing,
        PlayAgendaActionState.executed,
        PlayAgendaActionState.failed,
      ]) {
        final port = _FakePort()..state = s;
        final r = await run(port, PlayTurnState());

        expect(r!.replyText, contains('Não consegui preparar'));
        expect(r.altersErp, isFalse);
        expect(r.executes, isFalse);
        expect(port.executes, isEmpty, reason: 'prepare=$s não pode escrever');
      }
    });
  });

  group('CP-P7 — execução confirmada', () {
    test('15 sucesso é descrito pelo registro lido de volta do ERP', () async {
      final port = _FakePort()
        ..state = PlayAgendaActionState.awaitingConfirmation
        ..verified = PlayAgendaEventSnapshot(
          title: 'Aniversário do João',
          start: DateTime(2026, 10, 10, 18),
          end: DateTime(2026, 10, 10, 23),
        );
      final state = PlayTurnState()..pendingAgendaAction = awaitingDraft();

      final r = await PlayAgendaActionHandler(
        clock: () => now,
      ).handleTurn(input(rawText: 'confirmo', state: state, port: port));

      expect(r!.replyText, contains('Aniversário do João'));
      expect(r.replyText, contains('18:00'));
      expect(r.replyText, contains('23:00'));
      expect(r.altersErp, isTrue);
      expect(r.executes, isTrue);
    });

    test('16 falha do ERP não afirma sucesso nem altera o ERP', () async {
      final port = _FakePort()
        ..state = PlayAgendaActionState.awaitingConfirmation
        ..succeed = false
        ..failureReason = 'agenda indisponível';
      final state = PlayTurnState()..pendingAgendaAction = awaitingDraft();

      final r = await PlayAgendaActionHandler(
        clock: () => now,
      ).handleTurn(input(rawText: 'confirmo', state: state, port: port));

      expect(r!.replyText, contains('agenda indisponível'));
      expect(r.replyText, contains('Nada foi alterado'));
      expect(r.altersErp, isFalse);
      expect(r.executes, isFalse);
      expect(state.pendingAgendaAction, isNull);
    });

    test('17 conflito surgido após o preview bloqueia a escrita', () async {
      final port = _FakePort()
        ..state = PlayAgendaActionState.conflict
        ..conflictTitles = const ['Outro evento'];
      final state = PlayTurnState()..pendingAgendaAction = awaitingDraft();

      final r = await PlayAgendaActionHandler(
        clock: () => now,
      ).handleTurn(input(rawText: 'confirmo', state: state, port: port));

      expect(r!.replyText, contains('passou a colidir'));
      expect(r.replyText, contains('Outro evento'));
      // Re-checou antes de escrever e parou.
      expect(port.executes, isEmpty);
      expect(state.pendingAgendaAction, isNotNull);
    });
  });

  group('CP-P7 — estado compartilhado por referência', () {
    test('18 o rascunho sobrevive entre turnos do mesmo estado', () async {
      final built = build();
      final handler = PlayAgendaActionHandler(clock: () => now);
      final port = _FakePort()
        ..state = PlayAgendaActionState.awaitingConfirmation
        ..summary = 'Posso criar "Aniversário".';

      final preview = await handler.handleTurn(
        input(
          rawText:
              'Quero agendar um aniversário para 10/10/2026 das 18h às 23h',
          state: built.state,
          port: port,
        ),
      );
      expect(preview!.altersErp, isFalse);
      expect(built.state.pendingAgendaAction!.awaitingConfirmation, isTrue);

      // O turno seguinte vê o mesmo objeto de estado, então "confirmo" executa.
      final executed = await handler.handleTurn(
        input(rawText: 'confirmo', state: built.state, port: port),
      );

      expect(executed!.executes, isTrue);
      expect(port.executes, hasLength(1));
    });
  });

  group('CP-P7 — o pipeline transforma a decisão em resultado', () {
    PlayLocalPipeline pipeline(_FakePort port) => PlayLocalPipeline(
      capabilities: const AssistantCapabilities(canExecuteCreateEvent: true),
      agendaActions: port,
      clock: () => now,
    );

    test('19 preview e confirmação atravessam o pipeline', () async {
      final port = _FakePort()
        ..state = PlayAgendaActionState.awaitingConfirmation
        ..summary = 'Posso criar "Aniversário".';
      final p = pipeline(port);

      final preview = await p.process(
        'Quero agendar um aniversário para 10/10/2026 das 18h às 23h',
      );

      expect(preview.replyText, 'Posso criar "Aniversário".');
      expect(preview.altersErp, isFalse);
      expect(preview.executes, isFalse);
      expect(preview.toolId, PlayAgendaActionId.createEvent.wireName);
      expect(port.executes, isEmpty);

      final executed = await p.process('Sim, pode criar');

      expect(executed.replyText, contains('Evento criado com sucesso'));
      expect(executed.altersErp, isTrue);
      expect(executed.executes, isTrue);
      expect(port.executes, hasLength(1));
    });

    test('20 turno não-Agenda não é interceptado pelo handler', () async {
      final port = _FakePort();
      final p = pipeline(port);

      final r = await p.process('como está minha agenda hoje?');

      // A leitura responde normalmente e a mutation nunca é acionada.
      expect(r.replyText, isNotEmpty);
      expect(port.prepares, isEmpty);
      expect(port.executes, isEmpty);
    });
  });
}

/// Porta de Agenda roteirizada: devolve o estado que o teste pedir e registra
/// tudo o que foi solicitado ao ERP.
class _FakePort implements PlayAgendaActionPort {
  final List<PlayAgendaActionRequest> prepares = [];
  final List<PlayAgendaActionPlan> executes = [];

  PlayAgendaActionState state = PlayAgendaActionState.awaitingConfirmation;
  List<String> missingFields = const [];
  List<String> conflictTitles = const [];
  String summary = 'Posso criar o evento.';
  bool succeed = true;
  String? failureReason;
  PlayAgendaEventSnapshot? verified;

  @override
  Future<PlayAgendaActionPlan> prepare({
    required PlayAgendaActionRequest request,
    required bool enabled,
  }) async {
    prepares.add(request);
    return PlayAgendaActionPlan(
      actionId: PlayAgendaActionId.createEvent,
      state: state,
      request: request,
      summary: summary,
      missingFields: missingFields,
      conflictTitles: conflictTitles,
    );
  }

  @override
  Future<PlayAgendaActionExecutionResult> execute({
    required PlayAgendaActionPlan plan,
    required bool userConfirmed,
  }) async {
    executes.add(plan);
    return PlayAgendaActionExecutionResult(
      actionId: PlayAgendaActionId.createEvent,
      succeeded: succeed,
      failureReason: failureReason,
      verified: verified,
    );
  }
}
