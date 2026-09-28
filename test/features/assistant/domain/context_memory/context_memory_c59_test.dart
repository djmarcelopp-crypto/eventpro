import 'package:flutter_test/flutter_test.dart';

import 'package:eventpro/features/assistant/domain/context_memory/context_memory.dart';
import 'package:eventpro/features/assistant/domain/context_memory/context_entity_kind.dart';
import 'package:eventpro/features/assistant/domain/context_memory/context_memory_resolver.dart';

void main() {
  final now = DateTime.utc(2026, 8, 23, 18);
  DateTime clock() => now;

  LocalContextMemoryFacade facade() => LocalContextMemoryFacade(
    canContextMemory: true,
    clock: clock,
    sessionId: 'c59-session',
  );

  group('C5.9 Context Memory — reescrita não pode corromper a pergunta', () {
    test('1. "próximo evento" não é referência contextual (word boundary)', () {
      const resolver = LocalContextMemoryResolver();
      expect(resolver.detectReference('Qual é meu próximo evento?'), isNull);
      expect(
        resolver.detectReference('Tenho equipamento para o próximo evento?'),
        isNull,
      );
      expect(
        resolver.detectReference('Quem é o cliente do meu próximo evento?'),
        isNull,
      );
    });

    test('2. referências genuínas continuam resolvendo', () {
      const resolver = LocalContextMemoryResolver();
      expect(
        resolver.detectReference('E o evento?')?.expectedKind,
        ContextEntityKind.event,
      );
      expect(
        resolver.detectReference('E o cliente?')?.expectedKind,
        ContextEntityKind.client,
      );
      expect(
        resolver.detectReference('E a equipe?')?.expectedKind,
        ContextEntityKind.team,
      );
    });

    test('3. "evento no dia 12" não captura "no" como entidade', () {
      final f = facade();
      final handoff = f.processTurn(
        sourceText: 'Tenho evento no dia 12?',
        proposedFields: const {},
      );
      expect(handoff, isNotNull);
      expect(handoff!.conversation.session.currentEvent, isNull);
    });

    test('4. "do dia 12 de dezembro" não vira entidade "do"', () {
      final f = facade();
      final handoff = f.processTurn(
        sourceText: 'Me informe a agenda do dia 12 de dezembro',
        proposedFields: const {},
      );
      expect(handoff, isNotNull);
      expect(handoff!.conversation.session.currentEvent, isNull);
    });

    test('5. "cliente Ana Souza" captura o nome, não "do"', () {
      final f = facade();
      final handoff = f.processTurn(
        sourceText: 'Existe algum contrato do cliente Ana Souza em aberto?',
        proposedFields: const {},
      );
      expect(handoff, isNotNull);
      expect(handoff!.conversation.session.currentClient?.label, 'Ana');
    });

    test('6. "cliente do meu próximo evento" não captura "do"', () {
      final f = facade();
      final handoff = f.processTurn(
        sourceText: 'Quem é o cliente do meu próximo evento?',
        proposedFields: const {},
      );
      expect(handoff, isNotNull);
      expect(handoff!.conversation.session.currentClient, isNull);
    });

    test('7. reescrita de referência genuína preserva o enriquecimento', () {
      final f = facade();
      f.processTurn(
        sourceText: 'Evento: Alpha',
        proposedFields: const {'event': 'Alpha'},
      );
      final handoff = f.processTurn(
        sourceText: 'E o evento?',
        proposedFields: const {},
      );
      expect(handoff, isNotNull);
      expect(handoff!.resolution.status, ContextResolutionStatus.resolved);
      expect(handoff.enrichedSourceText, contains('Evento: Alpha'));
    });

    test('8. sem referência, o texto original é preservado', () {
      final f = facade();
      final handoff = f.processTurn(
        sourceText: 'Qual é meu próximo evento?',
        proposedFields: const {},
      );
      expect(handoff, isNotNull);
      expect(handoff!.resolution.status, ContextResolutionStatus.none);
      expect(handoff.enrichedSourceText, 'Qual é meu próximo evento?');
    });
  });
}
