import 'package:eventpro/features/assistant/domain/context_memory/context_memory.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('FEATURE-011 Context Memory Layer', () {
    final now = DateTime.utc(2026, 7, 23, 18);
    DateTime clock() => now;

    LocalContextMemoryFacade facade({bool enabled = true}) =>
        LocalContextMemoryFacade(
          canContextMemory: enabled,
          clock: clock,
          sessionId: 'test-session',
        );

    test('1 capability default false', () {
      expect(const AssistantCapabilities().canContextMemory, isFalse);
      expect(const AssistantCapabilities().canContextMemoryDebug, isFalse);
    });

    test('2 localPlayUi enables context memory', () {
      final caps = AssistantCapabilities.localPlayUi();
      expect(caps.canContextMemory, isTrue);
      expect(caps.canContextMemoryDebug, isFalse);
      expect(
        AssistantCapabilities.localPlayUi(
          demoFriendly: true,
        ).canContextMemoryDebug,
        isTrue,
      );
    });

    test('3 localContextMemory factory keeps caps off', () {
      expect(
        AssistantCapabilities.localContextMemory().canContextMemory,
        isFalse,
      );
    });

    test('4 disabled facade returns null', () {
      final f = facade(enabled: false);
      expect(
        f.processTurn(
          sourceText: 'Evento: Alpha',
          proposedFields: const {'event': 'Alpha'},
        ),
        isNull,
      );
    });

    test('5 creates session context', () {
      final f = facade();
      final h = f.processTurn(
        sourceText: 'Evento: Alpha; Cliente: Beta; Equipe: Montagem Norte',
        proposedFields: const {
          'event': 'Alpha',
          'client': 'Beta',
          'team': 'Montagem Norte',
        },
        intentTypeName: 'unknown',
      );
      expect(h, isNotNull);
      expect(h!.contextCreated, isTrue);
      expect(h.conversation.session.currentEvent?.label, 'Alpha');
      expect(h.conversation.session.currentClient?.label, 'Beta');
      expect(h.conversation.session.currentTeam?.label, 'Montagem Norte');
      expect(f.contextCreated, 1);
    });

    test('6 resolves equipe from session context', () {
      final f = facade();
      f.processTurn(
        sourceText: 'Evento: Alpha; Equipe: Montagem Norte',
        proposedFields: const {'event': 'Alpha', 'team': 'Montagem Norte'},
      );
      final h = f.processTurn(
        sourceText: 'E a equipe?',
        proposedFields: const {},
      );
      expect(h!.contextResolved, isTrue);
      expect(h.resolution.status, ContextResolutionStatus.resolved);
      expect(h.enrichedSourceText, contains('Equipe do Evento Alpha'));
      expect(h.enrichedSourceText, contains('Montagem Norte'));
      expect(h.enrichedFields['team'], 'Montagem Norte');
      expect(f.contextResolved, 1);
    });

    test('7 never invents team when missing', () {
      final f = facade();
      f.processTurn(
        sourceText: 'Evento: Alpha',
        proposedFields: const {'event': 'Alpha'},
      );
      final h = f.processTurn(
        sourceText: 'E a equipe?',
        proposedFields: const {},
      );
      expect(h!.contextResolved, isFalse);
      expect(h.resolution.status, ContextResolutionStatus.insufficient);
      expect(h.enrichedSourceText, 'E a equipe?');
    });

    test('8 ambiguous short reference', () {
      final f = facade();
      f.processTurn(
        sourceText: 'Evento: Alpha',
        proposedFields: const {'event': 'Alpha'},
      );
      final h = f.processTurn(sourceText: 'E agora?', proposedFields: const {});
      expect(h!.resolution.status, ContextResolutionStatus.ambiguous);
    });

    test('9 subject change expires context', () {
      final f = facade();
      f.processTurn(
        sourceText: 'Evento: Alpha; Equipe: Norte',
        proposedFields: const {'event': 'Alpha', 'team': 'Norte'},
      );
      final h = f.processTurn(
        sourceText: 'Mudando de assunto. Evento: Beta',
        proposedFields: const {'event': 'Beta'},
      );
      expect(h!.contextExpired, isTrue);
      expect(f.contextExpired, 1);
      expect(h.conversation.session.currentEvent?.label, 'Beta');
    });

    test('10 manual clear increments cleared', () {
      final f = facade();
      f.processTurn(
        sourceText: 'Evento: Alpha',
        proposedFields: const {'event': 'Alpha'},
      );
      final obs = f.clearSession();
      expect(obs.contextCleared, 1);
      expect(f.contextCleared, 1);
      expect(f.conversation.session.active, isFalse);
    });

    test('11 history tracks intents', () {
      final f = facade();
      f.processTurn(
        sourceText: 'Evento: Alpha',
        proposedFields: const {'event': 'Alpha'},
        intentTypeName: 'check_schedule',
      );
      expect(f.history.recentIntents, contains('check_schedule'));
    });

    test('12 record modules without inventing', () {
      final f = facade();
      f.processTurn(
        sourceText: 'Evento: Alpha',
        proposedFields: const {'event': 'Alpha'},
      );
      f.recordModules(const ['lifecycle', 'daily']);
      expect(f.history.recentModules, ['lifecycle', 'daily']);
    });

    test('13 safety flags on handoff', () {
      final f = facade();
      final h = f.processTurn(
        sourceText: 'Evento: Alpha',
        proposedFields: const {'event': 'Alpha'},
      )!;
      final map = h.toDeterministicMap();
      expect(map['persists'], isFalse);
      expect(map['altersErp'], isFalse);
      expect(map['executesActions'], isFalse);
    });

    test('14 resolve client reference', () {
      final f = facade();
      f.processTurn(
        sourceText: 'Cliente: Gamma',
        proposedFields: const {'client': 'Gamma'},
      );
      final h = f.processTurn(
        sourceText: 'E o cliente?',
        proposedFields: const {},
      );
      expect(h!.resolution.status, ContextResolutionStatus.resolved);
      expect(h.enrichedSourceText, contains('Cliente: Gamma'));
    });

    test('15 observation counters accumulate', () {
      final observer = CollectingContextMemoryObserver();
      final f = LocalContextMemoryFacade(
        canContextMemory: true,
        clock: clock,
        observer: observer,
      );
      f.processTurn(
        sourceText: 'Evento: Alpha; Equipe: Norte',
        proposedFields: const {'event': 'Alpha', 'team': 'Norte'},
      );
      f.processTurn(sourceText: 'E a equipe?', proposedFields: const {});
      expect(observer.records.length, greaterThanOrEqualTo(2));
      expect(observer.records.last.contextResolved, 1);
    });
  });
}
