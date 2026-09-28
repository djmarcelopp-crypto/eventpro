import 'package:flutter_test/flutter_test.dart';

import 'package:eventpro/features/assistant/domain/context_memory/context_memory.dart';
import 'package:eventpro/features/assistant/domain/play_date_resolution/play_date_resolution.dart';
import 'package:eventpro/features/assistant/domain/play_module_query/play_module_query.dart';
import 'package:eventpro/features/assistant/domain/play_query_planner/play_query_planner.dart';
import 'package:eventpro/features/assistant/domain/play_synthesis/play_synthesis.dart';
import 'package:eventpro/features/assistant/services/local_play_synthesis_orchestrator.dart';

/// C4 — síntese / resposta natural. Cenários obrigatórios do checkpoint:
/// síntese simples, multi-módulo, longa, sem resultados, conflito,
/// recomendação, esclarecimento, erros, priorização e determinismo.
void main() {
  const orchestrator = LocalPlaySynthesisOrchestrator();
  const engine = LocalPlaySynthesisEngine();
  const renderer = LocalPlaySynthesisTextRenderer();

  final emptyContext = ConversationContext(
    session: SessionContext(
      sessionId: 'test-session',
      updatedAt: DateTime.utc(2026, 7, 23, 20),
    ),
    history: const ContextHistory(),
  );

  final saturday = PlayDateResolution.single(DateTime(2026, 7, 25));

  PlayModuleQueryRecord record(
    String name, {
    Map<String, String> attributes = const {},
  }) => PlayModuleQueryRecord(displayName: name, attributes: attributes);

  PlayModuleQueryResult found(
    PlayModule module,
    List<PlayModuleQueryRecord> records,
  ) => PlayModuleQueryResult(
    module: module,
    kind: PlayModuleQueryResultKind.found,
    records: records,
    totalMatched: records.length,
  );

  PlayModuleQueryResult resultOf(
    PlayModule module,
    PlayModuleQueryResultKind kind,
  ) => PlayModuleQueryResult(module: module, kind: kind);

  PlayQueryPlan plan(
    PlayQueryPlannerKind kind, {
    List<PlayModule> steps = const [],
  }) => PlayQueryPlan(
    id: 'play-qp-test',
    kind: kind,
    intentTypeName: 'checkSchedule',
    steps: [
      for (final m in steps)
        PlayQueryPlanStep(module: m, priority: 1, reason: 'teste'),
    ],
  );

  PlayQueryPlannerExecutionResult execution({
    required PlayQueryPlan plan,
    List<PlayModuleQueryResult> results = const [],
    bool executed = true,
  }) => PlayQueryPlannerExecutionResult(
    plan: plan,
    results: {for (final r in results) r.module.name: r},
    executed: executed,
    sequence: [for (final r in results) r.module.name],
  );

  PlaySynthesisInput buildInput({
    PlayQueryPlannerExecutionResult? execution,
    PlayDateResolution? dateResolution,
    ConversationContext? context,
    String sourceText = 'Quais são meus compromissos de sábado?',
    PlaySynthesisResponse? previousResponse,
  }) => orchestrator.build(
    execution: execution,
    dateResolution: dateResolution,
    context: context ?? emptyContext,
    sourceText: sourceText,
    previousResponse: previousResponse,
  );

  group('C4 — síntese simples', () {
    test('responde à pergunta com parágrafo natural (sem despejo de tool)', () {
      final exec = execution(
        plan: plan(PlayQueryPlannerKind.query, steps: [PlayModule.agenda]),
        results: [
          found(PlayModule.agenda, [
            record(
              'Montagem B1',
              attributes: {'startIso': '2026-07-25T14:00:00'},
            ),
          ]),
        ],
      );
      final input = buildInput(execution: exec, dateResolution: saturday);
      expect(input.kind, PlaySynthesisKind.answered);
      expect(input.sections.single.title, 'Agenda');

      final response = engine.synthesize(input);
      expect(response.kind, PlaySynthesisKind.answered);
      expect(response.summary, contains('Montagem B1'));
      expect(response.summary, contains('às 14h'));
      expect(response.summary, contains('25/07/2026'));

      final text = renderer.render(response);
      expect(text, contains('Montagem B1'));
      expect(text, isNot(contains('Intenção detectada')));
      expect(text, isNot(contains('Query executada')));
    });
  });

  group('C4 — síntese multi-módulo', () {
    test('agenda + orçamento + cliente aparecem organizados por seção', () {
      final exec = execution(
        plan: plan(
          PlayQueryPlannerKind.query,
          steps: [PlayModule.agenda, PlayModule.quote, PlayModule.client],
        ),
        results: [
          found(PlayModule.agenda, [
            record(
              'Casamento Silva',
              attributes: {'startIso': '2026-07-25T19:00:00'},
            ),
          ]),
          found(PlayModule.quote, [
            record(
              'ORC-2026-0001',
              attributes: {
                'status': 'approved',
                'clientDisplayName': 'João Silva',
                'totalCents': '250000',
              },
            ),
          ]),
          found(PlayModule.client, [
            record('João Silva', attributes: {'city': 'Campo Grande'}),
          ]),
        ],
      );
      final input = buildInput(execution: exec);
      final response = engine.synthesize(input);

      expect(response.sections.map((s) => s.title), [
        'Agenda',
        'Orçamentos',
        'Clientes',
      ]);
      expect(response.summary, contains('Casamento Silva'));
      expect(response.summary, contains('orçamento ORC-2026-0001'));
      expect(response.summary, contains('cliente João Silva'));

      final text = renderer.render(response);
      expect(text, contains('Casamento Silva às 19h'));
      expect(text, contains('ORC-2026-0001 · Aprovado'));
      expect(text, contains('João Silva'));
    });
  });

  group('C4 — resposta longa', () {
    test(
      'muitos registros: seções limitadas, resumo direto e texto extenso',
      () {
        final blocks = [
          for (var i = 0; i < 12; i++)
            record(
              'Montagem ${i + 1}',
              attributes: {
                'startIso':
                    '2026-07-25T${(14 + i).toString().padLeft(2, '0')}:00:00',
              },
            ),
        ];
        final exec = execution(
          plan: plan(PlayQueryPlannerKind.query, steps: [PlayModule.agenda]),
          results: [found(PlayModule.agenda, blocks)],
        );
        final input = buildInput(execution: exec, dateResolution: saturday);
        final response = engine.synthesize(input);

        expect(response.kind, PlaySynthesisKind.answered);
        expect(response.summary, contains('12 compromissos'));
        expect(response.summary, contains('25/07/2026'));
        expect(response.sections.single.items.length, 6);

        final text = renderer.render(response);
        expect(text.length, greaterThan(200));
        expect(text, contains('Você tem 12 compromissos'));
      },
    );
  });

  group('C4 — resposta sem resultados', () {
    test('zero registros vira uma resposta natural, sem detalhes internos', () {
      final exec = execution(
        plan: plan(PlayQueryPlannerKind.query, steps: [PlayModule.agenda]),
        results: [
          resultOf(PlayModule.agenda, PlayModuleQueryResultKind.notFound),
        ],
      );
      final input = buildInput(execution: exec, dateResolution: saturday);
      expect(input.kind, PlaySynthesisKind.emptyResults);

      final response = engine.synthesize(input);
      expect(response.kind, PlaySynthesisKind.emptyResults);

      final text = renderer.render(response);
      // FASE CONVERSACIONAL — a free agenda is an answer, not a technical
      // "no results" notice.
      expect(text, contains('agenda está livre'));
      expect(text, isNot(contains('resultKind')));
      expect(text, isNot(contains('notFound')));
    });
  });

  group('C4 — dados conflitantes', () {
    test(
      'horários diferentes para o mesmo evento são sinalizados, não escolhidos',
      () {
        final exec = execution(
          plan: plan(PlayQueryPlannerKind.query, steps: [PlayModule.agenda]),
          results: [
            found(PlayModule.agenda, [
              record(
                'Montagem B1',
                attributes: {'startIso': '2026-07-25T14:00:00'},
              ),
              record(
                'Montagem B1',
                attributes: {'startIso': '2026-07-25T18:00:00'},
              ),
            ]),
          ],
        );
        final input = buildInput(execution: exec, dateResolution: saturday);
        expect(input.kind, PlaySynthesisKind.conflict);
        expect(input.alerts.single.message, contains('horários diferentes'));
        expect(input.alerts.single.message, contains('14h'));
        expect(input.alerts.single.message, contains('18h'));
        expect(input.followUpQuestion, isNotNull);
        expect(input.recommendations.single.action, contains('Confirme'));

        final response = engine.synthesize(input);
        expect(response.kind, PlaySynthesisKind.conflict);

        final text = renderer.render(response);
        expect(text, contains('Encontrei horários diferentes'));
        expect(text, isNot(contains('arbitrariamente')));
      },
    );
  });

  group('C4 — recomendação baseada em evidência', () {
    test('orçamento enviado gera recomendação distinta do fato', () {
      final exec = execution(
        plan: plan(PlayQueryPlannerKind.query, steps: [PlayModule.quote]),
        results: [
          found(PlayModule.quote, [
            record(
              'ORC-2026-0001',
              attributes: {
                'status': 'sent',
                'clientDisplayName': 'Maria Silva',
              },
            ),
          ]),
        ],
      );
      final input = buildInput(execution: exec);
      expect(input.kind, PlaySynthesisKind.answered);
      expect(input.alerts.single.message, contains('está Enviado'));
      expect(input.recommendations.single.action, contains('Entre em contato'));
      expect(input.recommendations.single.basis, isNotNull);

      final text = renderer.render(engine.synthesize(input));
      expect(text, contains('Minha recomendação:'));
      expect(text, contains('Entre em contato com o cliente'));
      expect(
        text.indexOf('Minha recomendação:'),
        greaterThan(text.indexOf('está Enviado')),
      );
    });
  });

  group('C4 — pergunta de esclarecimento', () {
    test(
      'planner needsClarification vira pergunta natural, sem inventar dados',
      () {
        final exec = execution(
          plan: plan(PlayQueryPlannerKind.needsClarification),
          executed: false,
        );
        final input = buildInput(
          execution: exec,
          sourceText: 'Como está meu evento?',
        );
        expect(input.kind, PlaySynthesisKind.clarification);
        expect(input.followUpQuestion, contains('Qual evento'));

        final response = engine.synthesize(input);
        expect(response.kind, PlaySynthesisKind.clarification);

        final text = renderer.render(response);
        expect(text, contains('Qual evento você quer verificar?'));
        expect(text, isNot(contains('needsClarification')));
      },
    );

    test('contexto disponível reduz o esforço: pergunta menciona o evento', () {
      final exec = execution(
        plan: plan(PlayQueryPlannerKind.needsClarification),
        executed: false,
      );
      final context = ConversationContext(
        session: SessionContext(
          sessionId: 'test-session',
          updatedAt: DateTime.utc(2026, 7, 23, 20),
          currentEvent: const ContextEntity(
            id: 'evt-casamento',
            kind: ContextEntityKind.event,
            label: 'Casamento Silva',
          ),
        ),
        history: const ContextHistory(
          recentSubjects: ['Evento Casamento Silva'],
        ),
      );
      final input = buildInput(
        execution: exec,
        context: context,
        sourceText: 'Como está o evento?',
      );
      expect(input.kind, PlaySynthesisKind.clarification);
      expect(input.followUpQuestion, contains('Casamento Silva'));
      expect(input.followUpQuestion, isNot(contains('Qual evento')));
    });
  });

  group('C4 — resultados do planner C3', () {
    test('o input de síntese é derivado dos resultados estruturados do C3', () {
      final exec = execution(
        plan: plan(PlayQueryPlannerKind.query, steps: [PlayModule.agenda]),
        results: [
          found(PlayModule.agenda, [
            record(
              'Montagem B1',
              attributes: {'startIso': '2026-07-25T14:00:00'},
            ),
            record(
              'Montagem B2',
              attributes: {'startIso': '2026-07-25T18:00:00'},
            ),
          ]),
        ],
      );
      final input = buildInput(execution: exec, dateResolution: saturday);
      expect(input.sections.single.items.length, 2);
      expect(
        input.sections.single.items.map((i) => i.content),
        containsAll(['Montagem B1 às 14h', 'Montagem B2 às 18h']),
      );
      expect(input.kind, PlaySynthesisKind.answered);
    });
  });

  group('C4 — erro de consulta', () {
    test('fallback interno vira resposta segura, sem stack trace', () {
      final exec = execution(
        plan: plan(PlayQueryPlannerKind.query, steps: [PlayModule.agenda]),
        results: [
          resultOf(
            PlayModule.agenda,
            PlayModuleQueryResultKind.internalFallback,
          ),
        ],
      );
      final input = buildInput(execution: exec, dateResolution: saturday);
      expect(input.kind, PlaySynthesisKind.error);

      final response = engine.synthesize(input);
      expect(response.kind, PlaySynthesisKind.error);

      final text = renderer.render(response);
      expect(text, contains('Tive um problema ao consultar'));
      expect(text, isNot(contains('internalFallback')));
      expect(text, isNot(contains('StateError')));
      expect(text, isNot(contains('Stack')));
    });
  });

  group('C4 — priorização da informação', () {
    test(
      'resposta direta primeiro, depois seções, alertas e recomendações',
      () {
        final blocks = [
          for (var i = 0; i < 8; i++)
            record(
              'Montagem ${i + 1}',
              attributes: {
                'startIso':
                    '2026-07-25T${(14 + i).toString().padLeft(2, '0')}:00:00',
              },
            ),
        ];
        final exec = execution(
          plan: plan(
            PlayQueryPlannerKind.query,
            steps: [PlayModule.agenda, PlayModule.quote],
          ),
          results: [
            found(PlayModule.agenda, blocks),
            found(PlayModule.quote, [
              record(
                'ORC-2026-0001',
                attributes: {
                  'status': 'sent',
                  'clientDisplayName': 'Maria Silva',
                },
              ),
            ]),
          ],
        );
        final input = buildInput(execution: exec, dateResolution: saturday);
        final response = engine.synthesize(input);
        final text = renderer.render(response);

        final summaryIdx = text.indexOf('Você tem 8 compromissos');
        final sectionIdx = text.indexOf('Agenda');
        final alertIdx = text.indexOf('ainda não tem local confirmado');
        final recIdx = text.indexOf('Minha recomendação:');

        expect(summaryIdx, isNonNegative);
        expect(sectionIdx, greaterThan(summaryIdx));
        expect(alertIdx, greaterThan(sectionIdx));
        expect(recIdx, greaterThan(alertIdx));
        expect(response.sections.first.items.length, 6);
      },
    );
  });

  group('C4 — determinismo da síntese local', () {
    test('mesma entrada produz exatamente a mesma resposta', () {
      final exec = execution(
        plan: plan(PlayQueryPlannerKind.query, steps: [PlayModule.agenda]),
        results: [
          found(PlayModule.agenda, [
            record(
              'Montagem B1',
              attributes: {'startIso': '2026-07-25T14:00:00'},
            ),
            record(
              'Montagem B2',
              attributes: {'startIso': '2026-07-25T18:00:00'},
            ),
          ]),
        ],
      );
      final first = buildInput(execution: exec, dateResolution: saturday);
      final second = buildInput(execution: exec, dateResolution: saturday);

      expect(engine.fingerprint(first), engine.fingerprint(second));

      final textA = renderer.render(engine.synthesize(first));
      final textB = renderer.render(engine.synthesize(second));
      expect(textA, textB);
    });
  });

  group('C4 — capacidade desligada', () {
    test('facade com canPlaySynthesis=false nunca sintetiza', () {
      final facade = LocalPlaySynthesisFacade(canPlaySynthesis: false);
      final handoff = facade.synthesize(
        const PlaySynthesisInput(kind: PlaySynthesisKind.answered),
      );
      expect(handoff.response.kind, PlaySynthesisKind.unsupported);
      expect(facade.synthesisCalls, 1);
      expect(facade.responsesSynthesized, 0);
    });

    test('erro interno do engine vira resposta segura', () {
      PlaySynthesisEngine throwing() => _ThrowingEngine();
      final facade = LocalPlaySynthesisFacade(
        canPlaySynthesis: true,
        engine: throwing(),
      );
      final handoff = facade.synthesize(
        const PlaySynthesisInput(kind: PlaySynthesisKind.answered),
      );
      expect(handoff.response.kind, PlaySynthesisKind.error);
      expect(handoff.replyText, contains('Tive um problema'));
      expect(facade.synthesisFallbacks, 1);
    });
  });
}

class _ThrowingEngine implements PlaySynthesisEngine {
  @override
  PlaySynthesisResponse synthesize(PlaySynthesisInput input) {
    throw StateError('erro interno simulado');
  }
}
