import 'package:eventpro/features/assistant/domain/play_agenda_tools/play_agenda_tools.dart';
import 'package:eventpro/features/assistant/domain/play_date_resolution/play_date_resolution.dart';
import 'package:eventpro/features/assistant/domain/play_module_query/play_module_query.dart';
import 'package:eventpro/features/assistant/domain/play_query_planner/play_query_planner.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:flutter_test/flutter_test.dart';

PlayQueryPlannerInput input({
  required String text,
  String intent = 'unknown',
  Map<String, Object?> fields = const {},
  PlayDateResolution? dateResolution,
}) {
  return PlayQueryPlannerInput(
    sourceText: text,
    intentTypeName: intent,
    fields: fields,
    dateResolution: dateResolution,
    capabilities: AssistantCapabilities.localPlayUi(),
  );
}

PlayDateResolution day(DateTime date, String phrase) =>
    PlayDateResolution.single(date, originalPhrase: phrase);

PlayQueryPlanStep agendaStep(PlayQueryPlan plan) =>
    plan.steps.firstWhere((s) => s.module == PlayModule.agenda);

void main() {
  const planner = PlayQueryPlanner();

  group('FEATURE-025 roteamento das perguntas reais para as tools', () {
    test('"Tenho alguma coisa amanhã?" consulta a agenda do dia', () {
      final plan = planner.plan(
        input(
          text: 'Tenho alguma coisa amanhã?',
          dateResolution: day(DateTime(2026, 9, 27), 'amanhã'),
        ),
      );

      expect(plan.kind, PlayQueryPlannerKind.query);
      expect(plan.steps.single.module, PlayModule.agenda);
      expect(plan.steps.single.windowFrom, DateTime(2026, 9, 27));
      // Sem tool explícita: é uma listagem simples do dia.
      expect(
        plan.steps.single.agendaTool,
        isNull,
        reason: 'listagem simples não precisa de tool derivada',
      );
    });

    test('"O que tenho hoje?" também cai na agenda', () {
      final plan = planner.plan(
        input(
          text: 'O que tenho hoje?',
          dateResolution: day(DateTime(2026, 9, 26), 'hoje'),
        ),
      );

      expect(plan.steps.single.module, PlayModule.agenda);
    });

    test('"O que tenho dia 27?" usa a data explícita', () {
      final plan = planner.plan(
        input(
          text: 'O que tenho dia 27?',
          dateResolution: day(DateTime(2026, 9, 27), '27/09/2026'),
        ),
      );

      expect(plan.steps.single.module, PlayModule.agenda);
      expect(plan.steps.single.windowFrom, DateTime(2026, 9, 27));
    });

    test('"Estou livre sábado?" vira checkAvailability', () {
      final plan = planner.plan(
        input(
          text: 'Estou livre sábado?',
          intent: 'checkSchedule',
          dateResolution: day(DateTime(2026, 9, 26), 'sábado'),
        ),
      );

      expect(plan.steps.single.module, PlayModule.agenda);
      expect(
        plan.steps.single.agendaTool,
        PlayAgendaToolId.checkAvailability,
      );
    });

    test('"Estou livre dia 27 depois das 20h?" carrega a janela de horário', () {
      final plan = planner.plan(
        input(
          text: 'Estou livre dia 27 depois das 20h?',
          intent: 'checkSchedule',
          dateResolution: day(DateTime(2026, 9, 27), '27/09/2026'),
          fields: const {
            'periodFrom': '2026-09-27T20:00:00.000',
            'periodTo': '2026-09-28T00:00:00.000',
          },
        ),
      );

      final step = plan.steps.single;
      expect(step.agendaTool, PlayAgendaToolId.checkAvailability);
      expect(step.periodStart, DateTime(2026, 9, 27, 20));
      expect(step.periodEnd, DateTime(2026, 9, 28, 0));
    });

    test('"Qual é meu próximo evento?" vira findEvent sem termo', () {
      final plan = planner.plan(
        input(
          text: 'Qual é meu próximo evento?',
          intent: 'checkSchedule',
          dateResolution: PlayDateResolution.openWindow(
            DateTime(2026, 9, 26),
            label: 'próximo evento',
            originalPhrase: 'próximo evento',
          ),
        ),
      );

      expect(agendaStep(plan).agendaTool, PlayAgendaToolId.findEvent);
    });

    test('"Tenho conflito no sábado?" vira checkConflicts', () {
      final plan = planner.plan(
        input(
          text: 'Tenho conflito no sábado?',
          dateResolution: day(DateTime(2026, 9, 26), 'sábado'),
        ),
      );

      expect(plan.steps.single.agendaTool, PlayAgendaToolId.checkConflicts);
    });

    test('"Que horas começa o evento de amanhã?" lista o dia (com horário)', () {
      final plan = planner.plan(
        input(
          text: 'Que horas começa o evento de amanhã?',
          intent: 'checkSchedule',
          dateResolution: day(DateTime(2026, 9, 27), 'amanhã'),
        ),
      );

      expect(agendaStep(plan).windowFrom, DateTime(2026, 9, 27));
      // A listagem do dia já carrega startIso/endIso com horário real.
      expect(agendaStep(plan).agendaTool, isNull);
    });

    test('equipamentos continuam donos de "disponível"', () {
      final plan = planner.plan(
        input(
          text: 'Tenho equipamento disponível sábado?',
          intent: 'equipmentRead',
          dateResolution: day(DateTime(2026, 9, 26), 'sábado'),
        ),
      );

      expect(
        plan.steps.any((s) => s.module == PlayModule.equipment),
        isTrue,
        reason: 'a agenda não deve capturar consultas de estoque',
      );
    });

    test('o motivo do passo declara a tool usada', () {
      final plan = planner.plan(
        input(
          text: 'Tenho conflito no sábado?',
          dateResolution: day(DateTime(2026, 9, 26), 'sábado'),
        ),
      );

      expect(plan.steps.single.reason, contains('checkConflicts'));
      expect(
        plan.steps.single.toDeterministicMap()['agendaTool'],
        'checkConflicts',
      );
    });
  });
}
