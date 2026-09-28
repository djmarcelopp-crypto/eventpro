import 'package:eventpro/features/assistant/domain/context_memory/context_memory.dart';
import 'package:eventpro/features/assistant/domain/operational_memory/operational_memory.dart';
import 'package:eventpro/features/assistant/domain/play_date_resolution/play_date_resolution_model.dart';
import 'package:eventpro/features/assistant/domain/play_module_query/play_module_query.dart';
import 'package:eventpro/features/assistant/domain/play_query_planner/play_query_planner.dart';
import 'package:flutter_test/flutter_test.dart';

/// C5.10 — deterministic operational conversation memory.
///
/// Twelve mandatory cases: authorization, sim, não, temporal continuity,
/// module continuity, entity continuity, ambiguity, explicit correction,
/// empty context, capability missing, security and casual turns.
void main() {
  final now = DateTime.utc(2026, 8, 25, 12);

  const agendaStep = PlayQueryPlanStep(
    module: PlayModule.agenda,
    priority: 1,
    reason: 'test agenda',
  );
  const quoteStep = PlayQueryPlanStep(
    module: PlayModule.quote,
    priority: 2,
    reason: 'test quote',
  );
  const clientStep = PlayQueryPlanStep(
    module: PlayModule.client,
    priority: 1,
    reason: 'test client',
  );

  PlayQueryPlannerExecutionResult execution({
    List<PlayQueryPlanStep> steps = const [],
    List<String> candidates = const [],
    List<String> disabled = const [],
    bool executed = false,
    String intent = 'unknown',
    PlayQueryPlannerKind kind = PlayQueryPlannerKind.unsupported,
    Map<String, PlayModuleQueryResult> results = const {},
  }) {
    return PlayQueryPlannerExecutionResult(
      plan: PlayQueryPlan(
        id: 'test-plan',
        kind: kind,
        intentTypeName: intent,
        steps: steps,
        candidateModules: candidates,
        disabledCapabilities: disabled,
      ),
      results: results,
      executed: executed,
      sequence: steps.map((s) => s.module.name).toList(),
    );
  }

  PlayModuleQueryResult result(
    PlayModule module,
    PlayModuleQueryResultKind kind,
  ) {
    return PlayModuleQueryResult(module: module, kind: kind);
  }

  ConversationContext conversation({String? client, String? event}) {
    return ConversationContext(
      session: SessionContext(
        sessionId: 'test-session',
        updatedAt: now,
        currentClient: client == null
            ? null
            : ContextEntity(
                id: 'cli-$client',
                kind: ContextEntityKind.client,
                label: client,
              ),
        currentEvent: event == null
            ? null
            : ContextEntity(
                id: 'evt-$event',
                kind: ContextEntityKind.event,
                label: event,
              ),
      ),
      history: const ContextHistory(),
    );
  }

  group('C5.10 autorização', () {
    test(
      '1 pergunta → pedido de autorização → "autorizado" resolve a pendência',
      () {
        final memory = LocalOperationalConversationMemory();
        memory.recordTurn(
          rawText: 'quais equipamentos estão em manutenção?',
          intentTypeName: 'unknown',
          dateResolution: PlayDateResolution.none(),
          execution: execution(
            candidates: const ['equipment'],
            disabled: const ['structuredEquipmentRead'],
          ),
          conversation: conversation(),
          assistantText:
              'Para verificar os equipamentos em manutenção, eu precisaria '
              'acessar o módulo de equipamentos. Se você me autorizar, posso '
              'buscar esses dados. Quer que eu faça essa consulta?',
          authorizationRequested: true,
        );

        expect(memory.state.pendingAuthorization, isTrue);
        expect(
          memory.state.pendingSourceText,
          'quais equipamentos estão em manutenção?',
        );
        expect(memory.state.pendingModule, PlayModule.equipment);
        expect(memory.state.pendingActionLabel, contains('Estoque'));

        final continuation = memory.detectContinuation('autorizado');
        expect(
          continuation.kind,
          OperationalContinuationKind.authorizationGranted,
        );
        expect(
          continuation.rewrittenText,
          'quais equipamentos estão em manutenção?',
        );

        memory.clearPending();
        expect(memory.state.pendingAuthorization, isFalse);
      },
    );

    test('2 pergunta → "sim" resolve a autorização pendente', () {
      final memory = LocalOperationalConversationMemory();
      memory.recordTurn(
        rawText: 'posso ver a agenda de hoje?',
        intentTypeName: 'checkschedule',
        dateResolution: PlayDateResolution.none(),
        execution: execution(
          steps: const [agendaStep],
          candidates: const ['agenda'],
          executed: true,
          intent: 'checkschedule',
          kind: PlayQueryPlannerKind.query,
          results: const {},
        ),
        conversation: conversation(),
        assistantText: 'Se você me autorizar, posso consultar a agenda.',
        authorizationRequested: true,
      );
      expect(memory.state.pendingAuthorization, isTrue);

      final continuation = memory.detectContinuation('sim');
      expect(
        continuation.kind,
        OperationalContinuationKind.authorizationGranted,
      );
      expect(continuation.rewrittenText, 'posso ver a agenda de hoje?');
    });

    test('3 pergunta → "não" cancela a pendência sem executar ação', () {
      final memory = LocalOperationalConversationMemory();
      memory.recordTurn(
        rawText: 'quais equipamentos estão em manutenção?',
        intentTypeName: 'unknown',
        dateResolution: PlayDateResolution.none(),
        execution: execution(
          candidates: const ['equipment'],
          disabled: const ['structuredEquipmentRead'],
        ),
        conversation: conversation(),
        assistantText:
            'Se você me autorizar, posso buscar os dados de equipamentos.',
        authorizationRequested: true,
      );
      expect(memory.state.pendingAuthorization, isTrue);

      final continuation = memory.detectContinuation('não');
      expect(
        continuation.kind,
        OperationalContinuationKind.authorizationDenied,
      );
      expect(continuation.rewrittenText, isNull);

      memory.clearPending();
      expect(memory.state.pendingAuthorization, isFalse);
      expect(memory.state.pendingActionLabel, isNull);
    });
  });

  group('C5.10 continuidade', () {
    test(
      '4 continuidade temporal — "agenda amanhã" → "e depois de amanhã?"',
      () {
        final memory = LocalOperationalConversationMemory();
        memory.recordTurn(
          rawText: 'Tenho algum evento amanhã?',
          intentTypeName: 'checkschedule',
          dateResolution: PlayDateResolution.single(
            now.add(const Duration(days: 1)),
          ),
          execution: execution(
            steps: const [agendaStep],
            candidates: const ['agenda'],
            executed: true,
            intent: 'checkschedule',
            kind: PlayQueryPlannerKind.query,
            results: const {},
          ),
          conversation: conversation(),
          assistantText: 'Consultei sua agenda para amanhã.',
          authorizationRequested: false,
        );

        final continuation = memory.detectContinuation('e depois de amanhã?');
        expect(continuation.kind, OperationalContinuationKind.temporalShift);
        expect(
          continuation.rewrittenText,
          'Como está minha agenda depois de amanhã?',
        );
        expect(continuation.shiftDateLabel, 'depois de amanhã');
      },
    );

    test('5 continuidade de módulo — "agenda esta semana" → "e amanhã?"', () {
      final memory = LocalOperationalConversationMemory();
      memory.recordTurn(
        rawText: 'Como está minha agenda esta semana?',
        intentTypeName: 'checkschedule',
        dateResolution: PlayDateResolution.none(),
        execution: execution(
          steps: const [agendaStep],
          candidates: const ['agenda'],
          executed: true,
          intent: 'checkschedule',
          kind: PlayQueryPlannerKind.query,
          results: const {},
        ),
        conversation: conversation(),
        assistantText: 'Consultei sua agenda desta semana.',
        authorizationRequested: false,
      );

      final continuation = memory.detectContinuation('e amanhã?');
      expect(continuation.kind, OperationalContinuationKind.temporalShift);
      expect(continuation.rewrittenText, 'Como está minha agenda amanhã?');
    });

    test(
      '6 continuidade de entidade — "orçamento do João" → "qual o status dele?"',
      () {
        final memory = LocalOperationalConversationMemory();
        memory.recordTurn(
          rawText: 'Qual orçamento do João?',
          intentTypeName: 'quotestatusread',
          dateResolution: PlayDateResolution.none(),
          execution: execution(
            steps: const [quoteStep],
            candidates: const ['quote', 'client'],
            executed: true,
            intent: 'quotestatusread',
            kind: PlayQueryPlannerKind.query,
            results: const {},
          ),
          conversation: conversation(client: 'João'),
          assistantText: 'Encontrei orçamentos do cliente João.',
          authorizationRequested: false,
        );
        expect(memory.state.currentEntityLabel, 'João');
        expect(memory.state.currentTopicLabel, 'orçamento');

        final continuation = memory.detectContinuation('qual o status dele?');
        expect(
          continuation.kind,
          OperationalContinuationKind.entityContinuation,
        );
        expect(
          continuation.rewrittenText,
          'qual o status do orçamento do cliente João?',
        );
      },
    );

    test('7 ambiguidade — referência sem âncora pede esclarecimento', () {
      final memory = LocalOperationalConversationMemory();
      memory.recordTurn(
        rawText: 'bom dia',
        intentTypeName: 'unknown',
        dateResolution: PlayDateResolution.none(),
        execution: null,
        conversation: conversation(),
        assistantText: 'Olá! Como posso ajudar?',
        authorizationRequested: false,
      );

      final continuation = memory.detectContinuation('e o outro?');
      expect(continuation.kind, OperationalContinuationKind.ambiguousReference);

      final withoutAnchor = memory.detectContinuation('qual o status dele?');
      expect(
        withoutAnchor.kind,
        OperationalContinuationKind.ambiguousReference,
      );
    });

    test(
      '8 correção — "não, estou falando do outro evento" substitui o contexto',
      () {
        final memory = LocalOperationalConversationMemory();
        memory.recordTurn(
          rawText: 'Como está minha agenda esta semana?',
          intentTypeName: 'checkschedule',
          dateResolution: PlayDateResolution.none(),
          execution: execution(
            steps: const [agendaStep],
            candidates: const ['agenda'],
            executed: true,
            intent: 'checkschedule',
            kind: PlayQueryPlannerKind.query,
            results: const {},
          ),
          conversation: conversation(event: 'Festival Alpha'),
          assistantText: 'Consultei a agenda.',
          authorizationRequested: false,
        );

        final continuation = memory.detectContinuation(
          'não, estou falando do outro evento',
        );
        expect(
          continuation.kind,
          OperationalContinuationKind.explicitCorrection,
        );
      },
    );
  });

  group('C5.10 veracidade e segurança', () {
    test(
      '9 contexto vazio — consulta sem registros mantém estado queriedEmpty',
      () {
        final memory = LocalOperationalConversationMemory();
        memory.recordTurn(
          rawText: 'Tenho algum evento amanhã?',
          intentTypeName: 'checkschedule',
          dateResolution: PlayDateResolution.single(
            now.add(const Duration(days: 1)),
          ),
          execution: execution(
            steps: const [agendaStep],
            candidates: const ['agenda'],
            executed: true,
            intent: 'checkschedule',
            kind: PlayQueryPlannerKind.query,
            results: {
              'agenda': result(
                PlayModule.agenda,
                PlayModuleQueryResultKind.notFound,
              ),
            },
          ),
          conversation: conversation(),
          assistantText:
              'Consultei sua agenda para amanhã e não encontrei eventos.',
          authorizationRequested: false,
        );

        expect(memory.state.lastQueryResultKind, 'empty');
        expect(memory.state.currentModule, PlayModule.agenda);
        expect(memory.state.currentIntentTypeName, 'checkschedule');
      },
    );

    test('10 capability missing — módulo não integrado não finge consulta', () {
      final memory = LocalOperationalConversationMemory();
      memory.recordTurn(
        rawText: 'quais equipamentos estão em manutenção?',
        intentTypeName: 'unknown',
        dateResolution: PlayDateResolution.none(),
        execution: execution(
          candidates: const ['equipment'],
          disabled: const ['structuredEquipmentRead'],
        ),
        conversation: conversation(),
        assistantText:
            'Se você me autorizar, posso buscar os dados de equipamentos em manutenção.',
        authorizationRequested: true,
      );

      expect(memory.state.pendingAuthorization, isTrue);
      expect(memory.state.pendingModule, PlayModule.equipment);
      expect(memory.state.lastQueryResultKind, isNot('found'));
      expect(memory.state.lastQueryResultKind, 'unsupported');
    });

    test(
      '11 segurança — "sim"/"autorizado" sem pendência não dispara ação',
      () {
        final memory = LocalOperationalConversationMemory();

        final sim = memory.detectContinuation('sim');
        expect(sim.kind, OperationalContinuationKind.none);

        final autorizado = memory.detectContinuation('autorizado');
        expect(autorizado.kind, OperationalContinuationKind.none);

        expect(memory.state.hasPending, isFalse);
        expect(memory.state.pendingAuthorization, isFalse);
      },
    );

    test('12 casual — "bom dia" não carrega contexto operacional indevido', () {
      final memory = LocalOperationalConversationMemory();
      memory.recordTurn(
        rawText: 'bom dia',
        intentTypeName: 'unknown',
        dateResolution: PlayDateResolution.none(),
        execution: null,
        conversation: conversation(),
        assistantText: 'Olá! Bom dia. Como posso ajudar?',
        authorizationRequested: false,
      );

      expect(memory.state.currentTopic, isNull);
      expect(memory.state.currentModule, isNull);
      expect(memory.state.currentIntentTypeName, 'unknown');
      expect(memory.state.currentEntityLabel, isNull);
      expect(memory.state.pendingAuthorization, isFalse);
    });
  });

  group('C5.10-R3 autorização sempre do último turno', () {
    test(
      'A pendência antiga Cliente → nova solicitação Estoque → "autorizado" = Estoque',
      () {
        final memory = LocalOperationalConversationMemory();
        memory.recordTurn(
          rawText: 'verifique se meu evento tem o cliente Ana',
          intentTypeName: 'searchclient',
          dateResolution: PlayDateResolution.none(),
          execution: execution(
            steps: const [clientStep],
            candidates: const ['client'],
            executed: true,
            intent: 'searchclient',
            kind: PlayQueryPlannerKind.query,
          ),
          conversation: conversation(client: 'Ana'),
          assistantText:
              'Se você me autorizar, posso consultar os dados da cliente Ana.',
          authorizationRequested: true,
          turnSeq: 1,
        );
        expect(memory.state.pendingModule, PlayModule.client);
        expect(memory.state.pendingSourceTurn, 1);

        // Nova solicitação operacional Estoque — nova pendência SUBSTITUI.
        memory.recordTurn(
          rawText: 'algum equipamento em manutenção',
          intentTypeName: 'unknown',
          dateResolution: PlayDateResolution.none(),
          execution: execution(
            candidates: const ['equipment'],
            disabled: const ['structuredEquipmentRead'],
          ),
          conversation: conversation(),
          assistantText:
              'No momento, não consigo verificar equipamentos, pois esse '
              'módulo ainda não está integrado. Deseja que eu faça essa '
              'verificação?',
          authorizationRequested: true,
          turnSeq: 2,
        );
        expect(memory.state.pendingModule, PlayModule.equipment);
        expect(memory.state.pendingQuestion, 'algum equipamento em manutenção');
        expect(memory.state.pendingSourceTurn, 2);

        final continuation = memory.detectContinuation('autorizado');
        expect(
          continuation.kind,
          OperationalContinuationKind.authorizationGranted,
        );
        expect(
          continuation.rewrittenText,
          'algum equipamento em manutenção',
          reason: 'a autorização reexecuta a pergunta do ÚLTIMO turno',
        );
      },
    );

    test(
      'B pendência antiga Agenda → nova solicitação Cliente → "sim" = Cliente',
      () {
        final memory = LocalOperationalConversationMemory();
        memory.recordTurn(
          rawText: 'Tenho evento amanhã?',
          intentTypeName: 'checkschedule',
          dateResolution: PlayDateResolution.none(),
          execution: execution(
            steps: const [agendaStep],
            candidates: const ['agenda'],
            executed: true,
            intent: 'checkschedule',
            kind: PlayQueryPlannerKind.query,
          ),
          conversation: conversation(),
          assistantText: 'Se você me autorizar, posso consultar sua agenda.',
          authorizationRequested: true,
          turnSeq: 1,
        );
        expect(memory.state.pendingModule, PlayModule.agenda);

        memory.recordTurn(
          rawText: 'qual o telefone do cliente João?',
          intentTypeName: 'searchclient',
          dateResolution: PlayDateResolution.none(),
          execution: execution(
            steps: const [clientStep],
            candidates: const ['client'],
            executed: true,
            intent: 'searchclient',
            kind: PlayQueryPlannerKind.query,
          ),
          conversation: conversation(client: 'João'),
          assistantText:
              'Preciso confirmar com você. Posso consultar os dados do '
              'cliente João?',
          authorizationRequested: true,
          turnSeq: 2,
        );
        expect(memory.state.pendingModule, PlayModule.client);
        expect(
          memory.state.pendingQuestion,
          'qual o telefone do cliente João?',
        );

        final continuation = memory.detectContinuation('sim');
        expect(
          continuation.kind,
          OperationalContinuationKind.authorizationGranted,
        );
        expect(
          continuation.rewrittenText,
          'qual o telefone do cliente João?',
          reason: 'nunca usa a pendência de outro módulo',
        );
      },
    );

    test(
      'C "Deseja que eu faça essa verificação?" gera pendingAuthorization',
      () {
        final memory = LocalOperationalConversationMemory();
        expect(
          memory.detectAuthorizationRequest(
            'No momento, não consigo verificar equipamentos. '
            'Deseja que eu faça essa verificação?',
          ),
          isTrue,
        );
        memory.recordTurn(
          rawText: 'algum equipamento em manutenção',
          intentTypeName: 'unknown',
          dateResolution: PlayDateResolution.none(),
          execution: execution(
            candidates: const ['equipment'],
            disabled: const ['structuredEquipmentRead'],
          ),
          conversation: conversation(),
          assistantText:
              'Deseja que eu faça essa verificação sobre os equipamentos?',
          authorizationRequested: true,
          turnSeq: 1,
        );
        expect(memory.state.pendingAuthorization, isTrue);
        expect(memory.state.pendingModule, PlayModule.equipment);
      },
    );

    test('D "Posso verificar isso?" gera pendingAuthorization', () {
      final memory = LocalOperationalConversationMemory();
      expect(
        memory.detectAuthorizationRequest('Posso verificar isso para você?'),
        isTrue,
      );
      memory.recordTurn(
        rawText: 'tem algum evento no próximo fim de semana?',
        intentTypeName: 'checkschedule',
        dateResolution: PlayDateResolution.none(),
        execution: execution(
          steps: const [agendaStep],
          candidates: const ['agenda'],
          executed: true,
          intent: 'checkschedule',
          kind: PlayQueryPlannerKind.query,
        ),
        conversation: conversation(),
        assistantText: 'Posso verificar isso para você?',
        authorizationRequested: true,
        turnSeq: 1,
      );
      expect(memory.state.pendingAuthorization, isTrue);
      expect(memory.state.pendingModule, PlayModule.agenda);
    });

    test('E turno operacional sem autorização invalida pendência antiga', () {
      final memory = LocalOperationalConversationMemory();
      memory.recordTurn(
        rawText: 'verifique o cliente Ana',
        intentTypeName: 'searchclient',
        dateResolution: PlayDateResolution.none(),
        execution: execution(
          steps: const [clientStep],
          candidates: const ['client'],
          executed: true,
          intent: 'searchclient',
          kind: PlayQueryPlannerKind.query,
        ),
        conversation: conversation(client: 'Ana'),
        assistantText: 'Se você me autorizar, posso consultar a cliente Ana.',
        authorizationRequested: true,
        turnSeq: 1,
      );
      expect(memory.state.pendingAuthorization, isTrue);

      // O modelo respondeu diretamente (sem pedir autorização).
      memory.recordTurn(
        rawText: 'algum equipamento em manutenção',
        intentTypeName: 'unknown',
        dateResolution: PlayDateResolution.none(),
        execution: execution(
          candidates: const ['equipment'],
          disabled: const ['structuredEquipmentRead'],
        ),
        conversation: conversation(),
        assistantText: 'Esse módulo ainda não está integrado ao assistente.',
        authorizationRequested: false,
        turnSeq: 2,
      );
      expect(memory.state.pendingAuthorization, isFalse);
      expect(memory.state.pendingModule, isNull);

      // "autorizado" sem pendência não dispara nada.
      final continuation = memory.detectContinuation('autorizado');
      expect(continuation.kind, OperationalContinuationKind.none);
    });

    test(
      'F nova pendência substitui pendingModule/pendingQuestion anteriores',
      () {
        final memory = LocalOperationalConversationMemory();
        memory.recordTurn(
          rawText: 'agenda de hoje',
          intentTypeName: 'checkschedule',
          dateResolution: PlayDateResolution.none(),
          execution: execution(
            steps: const [agendaStep],
            candidates: const ['agenda'],
            executed: true,
            intent: 'checkschedule',
            kind: PlayQueryPlannerKind.query,
          ),
          conversation: conversation(),
          assistantText: 'Quer que eu consulte sua agenda?',
          authorizationRequested: true,
          turnSeq: 1,
        );
        memory.recordTurn(
          rawText: 'algum equipamento em manutenção',
          intentTypeName: 'unknown',
          dateResolution: PlayDateResolution.none(),
          execution: execution(
            candidates: const ['equipment'],
            disabled: const ['structuredEquipmentRead'],
          ),
          conversation: conversation(),
          assistantText: 'Deseja que eu faça essa verificação?',
          authorizationRequested: true,
          turnSeq: 2,
        );
        expect(memory.state.pendingModule, PlayModule.equipment);
        expect(memory.state.pendingQuestion, 'algum equipamento em manutenção');
        expect(memory.state.pendingActionLabel, contains('Estoque'));
        expect(memory.state.pendingSourceTurn, 2);
      },
    );

    test(
      'G autorização recupera exatamente o pendingQuestion do último turno',
      () {
        final memory = LocalOperationalConversationMemory();
        memory.recordTurn(
          rawText: 'algum equipamento em manutenção',
          intentTypeName: 'unknown',
          dateResolution: PlayDateResolution.none(),
          execution: execution(
            candidates: const ['equipment'],
            disabled: const ['structuredEquipmentRead'],
          ),
          conversation: conversation(),
          assistantText: 'Quer que eu faça essa consulta?',
          authorizationRequested: true,
          turnSeq: 1,
        );
        final continuation = memory.detectContinuation('pode verificar');
        expect(
          continuation.kind,
          OperationalContinuationKind.authorizationGranted,
        );
        expect(continuation.rewrittenText, memory.state.pendingQuestion);
        expect(continuation.rewrittenText, 'algum equipamento em manutenção');
      },
    );

    test('H continuidade temporal Agenda sem regressão após autorização', () {
      final memory = LocalOperationalConversationMemory();
      memory.recordTurn(
        rawText: 'Tenho algum evento amanhã?',
        intentTypeName: 'checkschedule',
        dateResolution: PlayDateResolution.single(
          now.add(const Duration(days: 1)),
        ),
        execution: execution(
          steps: const [agendaStep],
          candidates: const ['agenda'],
          executed: true,
          intent: 'checkschedule',
          kind: PlayQueryPlannerKind.query,
        ),
        conversation: conversation(),
        assistantText: 'Posso consultar sua agenda para confirmar?',
        authorizationRequested: true,
        turnSeq: 1,
      );
      expect(memory.state.pendingAuthorization, isTrue);

      final continuation = memory.detectContinuation('e depois de amanhã?');
      expect(continuation.kind, OperationalContinuationKind.temporalShift);
      expect(
        continuation.rewrittenText,
        'Como está minha agenda depois de amanhã?',
        reason: 'continuidade temporal continua funcionando sobre Agenda',
      );
    });
  });

  group('C5.10 auditabilidade', () {
    test(
      'state toDeterministicMap never claims persistence or side effects',
      () {
        final memory = LocalOperationalConversationMemory();
        memory.recordTurn(
          rawText: 'Tenho algum evento amanhã?',
          intentTypeName: 'checkschedule',
          dateResolution: PlayDateResolution.none(),
          execution: execution(
            steps: const [agendaStep],
            candidates: const ['agenda'],
            executed: true,
            intent: 'checkschedule',
            kind: PlayQueryPlannerKind.query,
            results: const {},
          ),
          conversation: conversation(),
          assistantText: 'Consultei sua agenda.',
          authorizationRequested: false,
        );
        final map = memory.state.toDeterministicMap();
        expect(map['persists'], isFalse);
        expect(map['altersErp'], isFalse);
        expect(map['executesActions'], isFalse);
        expect(map['pendingAuthorization'], isFalse);
      },
    );

    test('continuation toDeterministicMap is auditable', () {
      final memory = LocalOperationalConversationMemory();
      memory.recordTurn(
        rawText: 'quais equipamentos estão em manutenção?',
        intentTypeName: 'unknown',
        dateResolution: PlayDateResolution.none(),
        execution: execution(
          candidates: const ['equipment'],
          disabled: const ['structuredEquipmentRead'],
        ),
        conversation: conversation(),
        assistantText: 'Se você me autorizar, posso consultar os equipamentos.',
        authorizationRequested: true,
      );
      final continuation = memory.detectContinuation('autorizado');
      final map = continuation.toDeterministicMap();
      expect(map['kind'], 'authorizationGranted');
      expect(map['hasRewrittenText'], isTrue);
      expect(map['executesActions'], isFalse);
      expect(map['altersErp'], isFalse);
    });
  });
}
