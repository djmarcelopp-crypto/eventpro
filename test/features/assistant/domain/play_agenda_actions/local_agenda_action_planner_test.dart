import 'package:eventpro/features/agenda/assistant/local_agenda_action_planner.dart';
import 'package:eventpro/features/agenda/assistant/local_agenda_tools.dart';
import 'package:eventpro/features/agenda/models/agenda_block.dart';
import 'package:eventpro/features/agenda/utils/agenda_query_service.dart';
import 'package:eventpro/features/assistant/domain/play_agenda_actions/play_agenda_actions.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../agenda/fakes/fake_agenda_block_repository.dart';
import '../../../quotes/fakes/fake_quote_repository.dart';

AgendaBlock block(String id, String title, DateTime start, DateTime end) {
  return AgendaBlock(
    id: id,
    title: title,
    start: start,
    end: end,
    createdAt: start,
    updatedAt: start,
  );
}

void main() {
  group('FEATURE-025 LocalAgendaActionPlanner', () {
    late FakeAgendaBlockRepository blocks;
    late LocalAgendaActionPlanner planner;

    setUp(() {
      blocks = FakeAgendaBlockRepository(
        initialBlocks: [
          block(
            'b',
            'Festa Souza',
            DateTime(2026, 9, 27, 21),
            DateTime(2026, 9, 27, 23),
          ),
        ],
      );
      planner = LocalAgendaActionPlanner(
        LocalAgendaTools(
          AgendaQueryService(blocks, FakeQuoteRepository()),
        ),
      );
    });

    test('criar sem dados obrigatórios pede exatamente o que falta', () async {
      final plan = await planner.prepare(
        request: const PlayAgendaActionRequest(
          actionId: PlayAgendaActionId.createEvent,
        ),
        enabled: true,
      );

      expect(plan.state, PlayAgendaActionState.invalid);
      expect(plan.missingFields, containsAll(['title', 'start', 'end']));
      expect(plan.canExecute, isFalse);
      expect(plan.summary, isNot(contains('feito')));
    });

    test('janela invertida é inválida', () async {
      final plan = await planner.prepare(
        request: PlayAgendaActionRequest(
          actionId: PlayAgendaActionId.createEvent,
          title: 'Evento',
          start: DateTime(2026, 9, 27, 22),
          end: DateTime(2026, 9, 27, 21),
        ),
        enabled: true,
      );

      expect(plan.state, PlayAgendaActionState.invalid);
      expect(plan.missingFields, contains('end'));
    });

    test('criar em horário livre fica aguardando confirmação', () async {
      final plan = await planner.prepare(
        request: PlayAgendaActionRequest(
          actionId: PlayAgendaActionId.createEvent,
          title: 'Casamento Ana',
          start: DateTime(2026, 9, 27, 14),
          end: DateTime(2026, 9, 27, 18),
          venue: 'Espaço Aurora',
        ),
        enabled: true,
      );

      expect(plan.state, PlayAgendaActionState.awaitingConfirmation);
      expect(plan.requiresConfirmation, isTrue);
      expect(plan.canExecute, isTrue);
      expect(plan.summary, contains("'Casamento Ana'"));
      expect(plan.summary, contains('14:00'));
      expect(plan.summary, contains('18:00'));
      expect(plan.summary, contains('Espaço Aurora'));
      // A frase condicional deriva do payload real, nunca afirma que aconteceu.
      expect(plan.summary, contains('Posso gravar?'));
      expect(plan.summary, isNot(contains('feito')));
      expect(plan.summary, isNot(contains('criado')));
    });

    test('criar sobre um compromisso existente detecta o conflito real', () async {
      final plan = await planner.prepare(
        request: PlayAgendaActionRequest(
          actionId: PlayAgendaActionId.createEvent,
          title: 'Show Lima',
          start: DateTime(2026, 9, 27, 21, 30),
          end: DateTime(2026, 9, 27, 22, 30),
        ),
        enabled: true,
      );

      expect(plan.state, PlayAgendaActionState.conflict);
      expect(plan.conflictTitles.single, contains('Festa Souza'));
      expect(plan.canExecute, isFalse);
    });

    test('cancelar não passa por verificação de conflito', () async {
      final plan = await planner.prepare(
        request: const PlayAgendaActionRequest(
          actionId: PlayAgendaActionId.cancelEvent,
          eventReference: 'Festa Souza',
        ),
        enabled: true,
      );

      expect(plan.state, PlayAgendaActionState.awaitingConfirmation);
      expect(plan.conflictTitles, isEmpty);
    });

    test('cancelar sem identificar o evento é inválido', () async {
      final plan = await planner.prepare(
        request: const PlayAgendaActionRequest(
          actionId: PlayAgendaActionId.cancelEvent,
        ),
        enabled: true,
      );

      expect(plan.state, PlayAgendaActionState.invalid);
      expect(plan.missingFields, ['eventReference']);
    });

    test('execução sem confirmação do usuário não altera nada', () async {
      final plan = await planner.prepare(
        request: PlayAgendaActionRequest(
          actionId: PlayAgendaActionId.createEvent,
          title: 'Casamento Ana',
          start: DateTime(2026, 9, 27, 14),
          end: DateTime(2026, 9, 27, 18),
        ),
        enabled: true,
      );

      final result = await planner.execute(plan: plan, userConfirmed: false);

      expect(result.succeeded, isFalse);
      expect(result.message, isEmpty);
      expect(result.failureReason, isNotNull);
    });

    test('NUNCA afirma sucesso sem execução real (sem write path)', () async {
      final plan = await planner.prepare(
        request: PlayAgendaActionRequest(
          actionId: PlayAgendaActionId.createEvent,
          title: 'Casamento Ana',
          start: DateTime(2026, 9, 27, 14),
          end: DateTime(2026, 9, 27, 18),
        ),
        enabled: true,
      );

      final result = await planner.execute(plan: plan, userConfirmed: true);

      expect(result.succeeded, isFalse);
      expect(result.message, isEmpty);
      expect(result.toDeterministicMap()['succeeded'], isFalse);
      // E nada foi realmente gravado.
      expect((await blocks.listAll()).length, 1);
    });

    test('plano bloqueado não pode ser executado', () async {
      final plan = await planner.prepare(
        request: PlayAgendaActionRequest(
          actionId: PlayAgendaActionId.createEvent,
          title: 'Show Lima',
          start: DateTime(2026, 9, 27, 21, 30),
          end: DateTime(2026, 9, 27, 22, 30),
        ),
        enabled: true,
      );

      final result = await planner.execute(plan: plan, userConfirmed: true);

      expect(plan.canExecute, isFalse);
      expect(result.succeeded, isFalse);
    });

    test('capability desabilitada impede qualquer alteração', () async {
      final plan = await planner.prepare(
        request: PlayAgendaActionRequest(
          actionId: PlayAgendaActionId.createEvent,
          title: 'Casamento Ana',
          start: DateTime(2026, 9, 27, 14),
          end: DateTime(2026, 9, 27, 18),
        ),
        enabled: false,
      );

      expect(plan.isBlocked, isTrue);
      expect(plan.canExecute, isFalse);
    });

    test('o resumo da confirmação é gerado do próprio payload a executar',
        () async {
      final request = PlayAgendaActionRequest(
        actionId: PlayAgendaActionId.createEvent,
        title: 'Reunião com Daniella — aniversário de 1 ano',
        start: DateTime(2026, 9, 28, 8),
        end: DateTime(2026, 9, 28, 9, 30),
        venue: 'Escritório',
      );

      final plan = await planner.prepare(request: request, enabled: true);

      expect(plan.state, PlayAgendaActionState.awaitingConfirmation);
      expect(
        plan.summary,
        PlayAgendaEventSummary.confirmation(
          title: request.title,
          start: request.start,
          end: request.end,
          venue: request.venue,
        ),
      );
      expect(
        plan.summary,
        "Posso criar 'Reunião com Daniella — aniversário de 1 ano' "
        'em 28/09/2026, das 08:00 às 09:30, no Escritório. Posso gravar?',
      );
    });
  });
}
