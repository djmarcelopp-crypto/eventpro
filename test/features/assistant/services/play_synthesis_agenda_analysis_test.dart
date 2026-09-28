import 'package:flutter_test/flutter_test.dart';

import 'package:eventpro/features/assistant/domain/context_memory/context_memory.dart';
import 'package:eventpro/features/assistant/domain/play_date_resolution/play_date_resolution.dart';
import 'package:eventpro/features/assistant/domain/play_module_query/play_module_query.dart';
import 'package:eventpro/features/assistant/domain/play_query_planner/play_query_planner.dart';
import 'package:eventpro/features/assistant/domain/play_synthesis/play_synthesis.dart';
import 'package:eventpro/features/assistant/services/local_play_synthesis_orchestrator.dart';

/// FEATURE-025 — a pergunta de disponibilidade/conflito é respondida pela
/// ANÁLISE da agenda, não pela contagem de registros.
void main() {
  const orchestrator = LocalPlaySynthesisOrchestrator();

  final context = ConversationContext(
    session: SessionContext(
      sessionId: 'test-session',
      updatedAt: DateTime.utc(2026, 9, 26, 15),
    ),
    history: const ContextHistory(),
  );

  final saturday = PlayDateResolution.single(
    DateTime(2026, 9, 27),
    originalPhrase: 'sábado',
  );

  PlayModuleQueryRecord record(String name, DateTime start, DateTime end) =>
      PlayModuleQueryRecord(
        displayName: name,
        attributes: {
          'title': name,
          'startIso': _iso(start),
          'endIso': _iso(end),
        },
      );

  PlayQueryPlannerExecutionResult executionWith(
    PlayModuleQueryResult agendaResult,
  ) {
    const plan = PlayQueryPlan(
      id: 'play-qp-analysis',
      kind: PlayQueryPlannerKind.query,
      intentTypeName: 'checkSchedule',
    );
    return PlayQueryPlannerExecutionResult(
      plan: plan,
      results: {PlayModule.agenda.name: agendaResult},
      executed: true,
      sequence: [PlayModule.agenda.name],
    );
  }

  PlaySynthesisInput build(PlayModuleQueryResult agendaResult) =>
      orchestrator.build(
        execution: executionWith(agendaResult),
        dateResolution: saturday,
        context: context,
        sourceText: 'Estou livre sábado depois das 20h?',
      );

  group('FEATURE-025 síntese de disponibilidade', () {
    test('dia totalmente livre responde que está livre, sem inventar itens', () {
      final input = build(
        PlayModuleQueryResult(
          module: PlayModule.agenda,
          kind: PlayModuleQueryResultKind.found,
          analysis: PlayModuleQueryAnalysis(
            status: 'free',
            freeIntervals: [
              PlayModuleQueryInterval(
                start: DateTime(2026, 9, 27, 20),
                end: DateTime(2026, 9, 28),
              ),
            ],
          ),
        ),
      );

      expect(input.kind, PlaySynthesisKind.answered);
      expect(input.summary, contains('livre'));
      expect(input.summary!.toLowerCase(), isNot(contains('não encontrei')));
    });

    test('período ocupado diz que não há horário livre e mostra os compromissos', () {
      final input = build(
        PlayModuleQueryResult(
          module: PlayModule.agenda,
          kind: PlayModuleQueryResultKind.found,
          records: [
            record(
              'Festa Souza',
              DateTime(2026, 9, 27, 21),
              DateTime(2026, 9, 27, 23),
            ),
          ],
          analysis: const PlayModuleQueryAnalysis(
            status: 'busy',
            occupancyCount: 1,
          ),
        ),
      );

      expect(input.summary, contains('não tem horário livre'));
      expect(input.summary, contains('1 compromisso'));
      expect(input.sections.first.items.first.content, contains('Festa Souza'));
    });

    test('período parcial informa as janelas livres reais', () {
      final input = build(
        PlayModuleQueryResult(
          module: PlayModule.agenda,
          kind: PlayModuleQueryResultKind.found,
          records: [
            record(
              'Festa Souza',
              DateTime(2026, 9, 27, 21),
              DateTime(2026, 9, 27, 23),
            ),
          ],
          analysis: PlayModuleQueryAnalysis(
            status: 'partial',
            occupancyCount: 1,
            freeIntervals: [
              PlayModuleQueryInterval(
                start: DateTime(2026, 9, 27, 20),
                end: DateTime(2026, 9, 27, 21),
              ),
              PlayModuleQueryInterval(
                start: DateTime(2026, 9, 27, 23),
                end: DateTime(2026, 9, 28),
              ),
            ],
          ),
        ),
      );

      expect(input.summary, contains('20:00-21:00'));
      expect(input.summary, contains('23:00-24:00'));
    });

    test('nenhum conflito é uma resposta positiva, não "não encontrei"', () {
      final input = build(
        PlayModuleQueryResult(
          module: PlayModule.agenda,
          kind: PlayModuleQueryResultKind.notFound,
          analysis: const PlayModuleQueryAnalysis(status: 'clear'),
        ),
      );

      expect(input.summary, contains('Não encontrei conflitos'));
      expect(input.kind, PlaySynthesisKind.answered);
    });

    test('conflito real é relatado com os dois eventos', () {
      final input = build(
        PlayModuleQueryResult(
          module: PlayModule.agenda,
          kind: PlayModuleQueryResultKind.found,
          analysis: const PlayModuleQueryAnalysis(
            status: 'conflicts',
            conflictPairs: ['Festa Souza|Show Lima'],
          ),
        ),
      );

      expect(input.summary, contains('1 conflito'));
      expect(input.alerts.single.message, contains('Festa Souza'));
      expect(input.alerts.single.message, contains('Show Lima'));
    });

    test('a análise não substitui listagens comuns (permanece o caminho antigo)', () {
      final input = build(
        PlayModuleQueryResult(
          module: PlayModule.agenda,
          kind: PlayModuleQueryResultKind.found,
          records: [
            record(
              'Casamento Silva',
              DateTime(2026, 9, 27, 14),
              DateTime(2026, 9, 27, 18),
            ),
          ],
        ),
      );

      expect(input.summary, contains('Casamento Silva'));
      expect(input.summary, contains('14h'));
    });
  });
}

String _iso(DateTime value) {
  final y = value.year.toString().padLeft(4, '0');
  final mo = value.month.toString().padLeft(2, '0');
  final d = value.day.toString().padLeft(2, '0');
  final h = value.hour.toString().padLeft(2, '0');
  final mi = value.minute.toString().padLeft(2, '0');
  return '$y-$mo-${d}T$h:$mi:00';
}
