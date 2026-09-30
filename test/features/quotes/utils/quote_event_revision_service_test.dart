import 'package:flutter_test/flutter_test.dart';

import 'package:eventpro/features/quotes/models/event_day_times_mode.dart';
import 'package:eventpro/features/quotes/models/quote.dart';
import 'package:eventpro/features/quotes/models/quote_event_day_time.dart';
import 'package:eventpro/features/quotes/models/quote_event_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_revision_change.dart';
import 'package:eventpro/features/quotes/models/quote_status.dart';
import 'package:eventpro/features/quotes/utils/quote_event_revision_policy.dart';
import 'package:eventpro/features/quotes/utils/quote_event_revision_service.dart';

import '../quotes_test_helpers.dart';
import 'quote_event_revision_fixtures.dart';

/// CP-D1 — revisão pós-aprovação dos DADOS DO EVENTO.
///
/// O serviço é puro (não persiste), então todos os testes aqui operam sobre
/// orçamentos em memória. Nenhum teste abre banco.
void main() {
  final service = QuoteEventRevisionService(
    clock: () => DateTime(2026, 9, 22, 23, 0),
    idGenerator: sequentialRevisionIds(),
  );

  group('campos cadastrais do evento podem ser corrigidos', () {
    test('honoreeName é registrado com kind, fieldName, before e after', () {
      final current = approvedQuote(
        event: const QuoteEventSnapshot(
          name: 'Festa de 15 anos',
          honoreeName: 'Ana',
        ),
      );

      final result = service.revise(
        current: current,
        proposed: current.copyWith(
          eventSnapshot: current.eventSnapshot.copyWith(
            honoreeName: 'Ana Beatriz',
          ),
        ),
      );

      expect(result.status, QuoteEventRevisionStatus.success);
      expect(result.changes, hasLength(1));

      final change = result.changes.single;
      expect(change.kind, QuoteRevisionChangeKind.eventDataChanged);
      expect(change.kind.storageName, 'event_data_changed');
      expect(change.fieldName, 'honoreeName');
      expect(change.beforeValue, 'Ana');
      expect(change.afterValue, 'Ana Beatriz');
      expect(change.changedAt, DateTime(2026, 9, 22, 23, 0));
      expect(change.reviewed, isFalse);
    });

    test('todos os campos da allowlist são revisáveis', () {
      final current = approvedQuote(
        event: const QuoteEventSnapshot(
          name: 'Evento antigo',
          type: 'Social',
          venueName: 'Salão A',
          addressSummary: 'Rua A, 1',
          guestCount: 100,
          honoreeName: 'Ana',
        ),
      );

      final result = service.revise(
        current: current,
        proposed: current.copyWith(
          eventSnapshot: const QuoteEventSnapshot(
            name: 'Evento novo',
            type: 'Corporativo',
            venueName: 'Salão B',
            addressSummary: 'Rua B, 2',
            guestCount: 250,
            honoreeName: 'Beatriz',
          ),
        ),
      );

      expect(result.status, QuoteEventRevisionStatus.success);
      expect(
        result.changes.map((change) => change.fieldName),
        [
          'name',
          'type',
          'venueName',
          'addressSummary',
          'guestCount',
          'honoreeName',
        ],
      );
      expect(
        result.quote!.eventSnapshot,
        const QuoteEventSnapshot(
          name: 'Evento novo',
          type: 'Corporativo',
          venueName: 'Salão B',
          addressSummary: 'Rua B, 2',
          guestCount: 250,
          honoreeName: 'Beatriz',
        ),
      );
    });

    test('apagar o homenageado também é uma correção registrada', () {
      final current = approvedQuote(
        event: const QuoteEventSnapshot(honoreeName: 'Ana'),
      );

      final result = service.revise(
        current: current,
        proposed: current.copyWith(
          eventSnapshot: current.eventSnapshot.copyWith(clearHonoreeName: true),
        ),
      );

      expect(result.status, QuoteEventRevisionStatus.success);
      expect(result.changes.single.fieldName, 'honoreeName');
      expect(result.changes.single.beforeValue, 'Ana');
      expect(result.changes.single.afterValue, isNull);
      expect(result.quote!.eventSnapshot.honoreeName, isNull);
    });

    test('espaços em branco não geram alteração espúria', () {
      final current = approvedQuote(
        event: const QuoteEventSnapshot(honoreeName: 'Ana'),
      );

      final result = service.revise(
        current: current,
        proposed: current.copyWith(
          eventSnapshot: current.eventSnapshot.copyWith(
            honoreeName: '  Ana  ',
          ),
        ),
      );

      expect(result.status, QuoteEventRevisionStatus.noChanges);
      expect(result.changes, isEmpty);
    });
  });

  group('revision NÃO incrementa e aprovação é preservada', () {
    test('revision permanece e status segue approved', () {
      final current = approvedQuote(
        revision: 1,
        event: const QuoteEventSnapshot(honoreeName: 'Ana'),
      );

      final result = service.revise(
        current: current,
        proposed: current.copyWith(
          eventSnapshot: current.eventSnapshot.copyWith(honoreeName: 'Beatriz'),
        ),
      );

      final revised = result.quote!;
      expect(revised.revision, 1);
      expect(revised.status, QuoteStatus.approved);
      expect(revised.approvedAt, current.approvedAt);
      expect(revised.isApprovedForContract, isTrue);
    });

    test('revision maior que 1 também não é incrementado', () {
      final current = approvedQuote(
        revision: 3,
        event: const QuoteEventSnapshot(honoreeName: 'Ana'),
      );

      final result = service.revise(
        current: current,
        proposed: current.copyWith(
          eventSnapshot: current.eventSnapshot.copyWith(honoreeName: 'Beatriz'),
        ),
      );

      expect(result.quote!.revision, 3);
    });

    test('campos comerciais e histórico permanecem idênticos', () {
      final current = approvedQuote(
        event: const QuoteEventSnapshot(honoreeName: 'Ana'),
      );

      final result = service.revise(
        current: current,
        proposed: current.copyWith(
          eventSnapshot: current.eventSnapshot.copyWith(honoreeName: 'Beatriz'),
        ),
      );

      final revised = result.quote!;
      expect(revised.subtotalCents, current.subtotalCents);
      expect(revised.discountCents, current.discountCents);
      expect(revised.freightCents, current.freightCents);
      expect(revised.totalCents, current.totalCents);
      expect(revised.paymentTerms, current.paymentTerms);
      expect(revised.items, current.items);
      expect(revised.statusHistory, current.statusHistory);
      expect(revised.clientSnapshot, current.clientSnapshot);
      expect(revised.companySnapshot, current.companySnapshot);
      expect(revised.updatedAt, DateTime(2026, 9, 22, 23, 0));
    });
  });

  group('data e horário permanecem bloqueados', () {
    test('alterar a data do evento é recusado', () {
      final current = approvedQuote(
        event: QuoteEventSnapshot(date: DateTime(2026, 9, 15)),
      );

      final result = service.revise(
        current: current,
        proposed: current.copyWith(
          eventSnapshot: current.eventSnapshot.copyWith(date: DateTime(2026, 9, 16)),
        ),
      );

      expect(result.status, QuoteEventRevisionStatus.blocked);
      expect(result.quote, isNull);
      expect(result.changes, isEmpty);
      expect(result.blockers, hasLength(1));
      expect(result.blockers.single.fieldName, 'date');
      expect(
        result.blockers.single.reason,
        QuoteEventRevisionBlockerReason.temporal,
      );
    });

    test('alterar a data final do evento é recusado', () {
      final current = approvedQuote(
        event: QuoteEventSnapshot(
          date: DateTime(2026, 11, 7),
          endDate: DateTime(2026, 11, 8),
        ),
      );

      final result = service.revise(
        current: current,
        proposed: current.copyWith(
          eventSnapshot: current.eventSnapshot.copyWith(
            endDate: DateTime(2026, 11, 9),
          ),
        ),
      );

      expect(result.status, QuoteEventRevisionStatus.blocked);
      expect(result.quote, isNull);
      expect(result.changes, isEmpty);
      expect(result.blockers, hasLength(1));
      expect(result.blockers.single.fieldName, 'endDate');
      expect(
        result.blockers.single.reason,
        QuoteEventRevisionBlockerReason.temporal,
        reason: 'a faixa do evento é dado temporal: não se revisa',
      );
    });

    test('remover a data final também é recusado', () {
      final current = approvedQuote(
        event: QuoteEventSnapshot(
          date: DateTime(2026, 11, 7),
          endDate: DateTime(2026, 11, 8),
        ),
      );

      final result = service.revise(
        current: current,
        proposed: current.copyWith(
          eventSnapshot: current.eventSnapshot.copyWith(clearEndDate: true),
        ),
      );

      expect(result.status, QuoteEventRevisionStatus.blocked);
      expect(result.blockers.single.fieldName, 'endDate');
      expect(result.blockers.single.reason, QuoteEventRevisionBlockerReason.temporal);
    });

    test('adicionar horário próprio a um dia é recusado como TEMPORAL', () {
      // CP-3.3: um dia com horário próprio muda a agenda tanto quanto mudar o
      // horário global. O que este teste protege é o MOTIVO: sem classificar o
      // campo, a rede de segurança o recusaria como comercial e a tela diria
      // "dados comerciais bloqueados" — mensagem errada para dado de agenda.
      final current = approvedQuote(
        event: QuoteEventSnapshot(
          date: DateTime(2026, 11, 7),
          endDate: DateTime(2026, 11, 8),
        ),
      );

      final result = service.revise(
        current: current,
        proposed: current.copyWith(
          eventSnapshot: current.eventSnapshot.copyWith(
            dayTimesMode: EventDayTimesMode.perDay,
            dayTimes: [
              QuoteEventDayTime(
                date: DateTime(2026, 11, 8),
                startTime: '10:00',
                endTime: '16:00',
              ),
            ],
          ),
        ),
      );

      expect(result.status, QuoteEventRevisionStatus.blocked);
      expect(result.quote, isNull);
      expect(result.changes, isEmpty);
      expect(result.blockers.single.fieldName, 'dayTimes');
      expect(
        result.blockers.single.reason,
        QuoteEventRevisionBlockerReason.temporal,
      );
    });

    test('alterar horário de início e término é recusado', () {
      final current = approvedQuote(
        event: const QuoteEventSnapshot(startTime: '18:00', endTime: '23:00'),
      );

      final result = service.revise(
        current: current,
        proposed: current.copyWith(
          eventSnapshot: current.eventSnapshot.copyWith(
            startTime: '19:00',
            endTime: '02:00',
          ),
        ),
      );

      expect(result.status, QuoteEventRevisionStatus.blocked);
      expect(
        result.blockers.map((blocker) => blocker.fieldName),
        ['startTime', 'endTime'],
      );
      expect(
        result.blockers.every(
          (blocker) =>
              blocker.reason == QuoteEventRevisionBlockerReason.temporal,
        ),
        isTrue,
      );
    });

    test('data bloqueada junto com campo válido bloqueia tudo (nada parcial)',
        () {
      final current = approvedQuote(
        event: QuoteEventSnapshot(
          date: DateTime(2026, 9, 15),
          honoreeName: 'Ana',
        ),
      );

      final result = service.revise(
        current: current,
        proposed: current.copyWith(
          eventSnapshot: current.eventSnapshot.copyWith(
            date: DateTime(2026, 9, 16),
            honoreeName: 'Beatriz',
          ),
        ),
      );

      expect(result.status, QuoteEventRevisionStatus.blocked);
      expect(result.quote, isNull);
      expect(result.blockers.single.fieldName, 'date');
    });
  });

  group('campos comerciais continuam bloqueados', () {
    test('alterar desconto é recusado', () {
      final current = approvedQuote(
        event: const QuoteEventSnapshot(honoreeName: 'Ana'),
      );

      final result = service.revise(
        current: current,
        proposed: current.copyWith(discountCents: 99_999),
      );

      expect(result.status, QuoteEventRevisionStatus.blocked);
      expect(result.blockers.single.fieldName, 'discountCents');
      expect(
        result.blockers.single.reason,
        QuoteEventRevisionBlockerReason.commercial,
      );
    });

    test('alterar as garantias do orçamento é recusado', () {
      final current = approvedQuote(guarantees: 'Equipe técnica dedicada.');

      final result = service.revise(
        current: current,
        proposed: current.copyWith(guarantees: 'Outra garantia qualquer.'),
      );

      expect(result.status, QuoteEventRevisionStatus.blocked);
      expect(result.quote, isNull);
      expect(
        result.blockers.single.fieldName,
        'guarantees',
        reason:
            'garantias são conteúdo comercial do PDF — mesma postura de notes '
            'e internalNotes',
      );
      expect(
        result.blockers.single.reason,
        QuoteEventRevisionBlockerReason.commercial,
      );
    });

    test('alterar itens é recusado', () {
      final current = approvedQuote();

      final result = service.revise(
        current: current,
        proposed: current.copyWith(
          items: [
            sampleLineItem(name: 'Caixa de som', quantity: 5),
          ],
        ),
      );

      expect(result.status, QuoteEventRevisionStatus.blocked);
      expect(result.blockers.single.fieldName, 'items');
    });

    test('alterar condições de pagamento é recusado', () {
      final current = approvedQuote(
        event: const QuoteEventSnapshot(honoreeName: 'Ana'),
      );

      final result = service.revise(
        current: current,
        proposed: current.copyWith(
          paymentTerms: '50% na assinatura',
          eventSnapshot: current.eventSnapshot.copyWith(honoreeName: 'Beatriz'),
        ),
      );

      expect(result.status, QuoteEventRevisionStatus.blocked);
      expect(result.blockers.single.fieldName, 'paymentTerms');
    });

    test('alterar o contador revision é recusado', () {
      final current = approvedQuote(
        event: const QuoteEventSnapshot(honoreeName: 'Ana'),
      );

      final result = service.revise(
        current: current,
        proposed: current.copyWith(revision: 2),
      );

      expect(result.status, QuoteEventRevisionStatus.blocked);
      expect(result.blockers.single.fieldName, 'revision');
    });

    test('reconstruir o companySnapshot é recusado como alteração comercial',
        () {
      final current = approvedQuote(
        event: const QuoteEventSnapshot(honoreeName: 'Ana'),
      );

      final result = service.revise(
        current: current,
        proposed: Quote(
          id: current.id,
          number: current.number,
          status: current.status,
          clientSnapshot: current.clientSnapshot,
          eventSnapshot: current.eventSnapshot.copyWith(honoreeName: 'Beatriz'),
          items: current.items,
          subtotalCents: current.subtotalCents,
          discountCents: current.discountCents,
          freightCents: current.freightCents,
          totalCents: current.totalCents,
          statusHistory: current.statusHistory,
          companySnapshot: sampleCompanySnapshot(),
          revision: current.revision,
          paymentTerms: current.paymentTerms,
          revisionChanges: current.revisionChanges,
          createdAt: current.createdAt,
          updatedAt: current.updatedAt,
          approvedAt: current.approvedAt,
        ),
      );

      expect(result.status, QuoteEventRevisionStatus.blocked);
      expect(result.blockers.single.fieldName, 'companySnapshot');
    });

    test('alterar status é recusado como estrutural', () {
      final current = approvedQuote(
        event: const QuoteEventSnapshot(honoreeName: 'Ana'),
      );

      final result = service.revise(
        current: current,
        proposed: current.copyWith(status: QuoteStatus.sent),
      );

      expect(result.status, QuoteEventRevisionStatus.blocked);
      expect(result.blockers.single.fieldName, 'status');
      expect(
        result.blockers.single.reason,
        QuoteEventRevisionBlockerReason.structural,
      );
    });
  });

  group('pré-condições e ausência de mudanças', () {
    test('orçamento não aprovado não entra no fluxo de revisão', () {
      for (final status in [
        QuoteStatus.draft,
        QuoteStatus.sent,
        QuoteStatus.rejected,
        QuoteStatus.cancelled,
      ]) {
        final current = approvedQuote(
          status: status,
          event: const QuoteEventSnapshot(honoreeName: 'Ana'),
        );

        final result = service.revise(
          current: current,
          proposed: current.copyWith(
            eventSnapshot: current.eventSnapshot.copyWith(
              honoreeName: 'Beatriz',
            ),
          ),
        );

        expect(result.status, QuoteEventRevisionStatus.notApproved);
        expect(result.quote, isNull);
        expect(result.changes, isEmpty);
      }
    });

    test('sem alterações não gera registro', () {
      final current = approvedQuote(
        event: const QuoteEventSnapshot(honoreeName: 'Ana', guestCount: 100),
      );

      final result = service.revise(current: current, proposed: current);

      expect(result.status, QuoteEventRevisionStatus.noChanges);
      expect(result.changes, isEmpty);
      expect(result.quote!.revisionChanges, isEmpty);
    });
  });

  group('histórico de alterações', () {
    test('registros anteriores são preservados e os novos entram no fim', () {
      final previous = QuoteRevisionChange(
        id: 'rev-old',
        kind: QuoteRevisionChangeKind.discountChanged,
        description: 'Desconto alterado',
        changedAt: DateTime(2026, 8, 1),
      );
      final current = approvedQuote(
        event: const QuoteEventSnapshot(honoreeName: 'Ana'),
        revisionChanges: [previous],
      );

      final result = service.revise(
        current: current,
        proposed: current.copyWith(
          eventSnapshot: current.eventSnapshot.copyWith(honoreeName: 'Beatriz'),
        ),
      );

      expect(result.quote!.revisionChanges, hasLength(2));
      expect(result.quote!.revisionChanges.first, same(previous));
      expect(
        result.quote!.revisionChanges.last.kind,
        QuoteRevisionChangeKind.eventDataChanged,
      );
    });

    test('campos alterados geram um registro cada, com descrição legível', () {
      final current = approvedQuote(
        event: const QuoteEventSnapshot(honoreeName: 'Ana', guestCount: 100),
      );

      final result = service.revise(
        current: current,
        proposed: current.copyWith(
          eventSnapshot: current.eventSnapshot.copyWith(
            honoreeName: 'Beatriz',
            guestCount: 200,
          ),
        ),
      );

      expect(result.changes, hasLength(2));
      expect(
        result.changes.map((change) => change.id).toSet(),
        hasLength(2),
        reason: 'cada registro precisa de id próprio',
      );
      // A ordem é canônica (a mesma de `QuoteEventFieldNames`), não a ordem de
      // edição — é o que torna a sequência de registros determinística.
      expect(
        result.changes.map((change) => change.fieldName),
        ['guestCount', 'honoreeName'],
      );
      expect(
        result.changes.first.description,
        'Número de convidados alterado de "100" para "200"',
      );
      expect(
        result.changes.last.description,
        'Nome do homenageado alterado de "Ana" para "Beatriz"',
      );
    });
  });

  group('política de revisão', () {
    test('allowlist e bloqueio temporal são explícitos e disjuntos', () {
      expect(
        QuoteEventRevisionPolicy.revisableFields.intersection(
          QuoteEventRevisionPolicy.blockedTemporalFields,
        ),
        isEmpty,
      );
        expect(QuoteEventRevisionPolicy.canRevise('honoreeName'), isTrue);
        expect(QuoteEventRevisionPolicy.canRevise('date'), isFalse);
        expect(
          QuoteEventRevisionPolicy.canRevise('endDate'),
          isFalse,
          reason: 'a data final (v34) é temporal, como a data inicial',
        );
        expect(
          QuoteEventRevisionPolicy.isBlockedTemporal('endDate'),
          isTrue,
        );
        expect(
          QuoteEventRevisionPolicy.labelFor('endDate'),
          'Data final do evento',
        );
        expect(QuoteEventRevisionPolicy.isBlockedTemporal('startTime'), isTrue);
      expect(QuoteEventRevisionPolicy.isBlockedTemporal('endTime'), isTrue);
      expect(QuoteEventRevisionPolicy.isBlockedTemporal('guestCount'), isFalse);
    });

    test('horários por dia são TEMPORAIS, não comerciais', () {
      // Um dia com horário próprio muda a agenda tanto quanto mudar o horário
      // global. Classificá-lo como comercial (que é o que a rede de segurança
      // faria com um campo não classificado) mostraria a mensagem errada.
      expect(QuoteEventRevisionPolicy.canRevise('dayTimes'), isFalse);
      expect(QuoteEventRevisionPolicy.isBlockedTemporal('dayTimes'), isTrue);
      expect(
        QuoteEventRevisionPolicy.labelFor('dayTimes'),
        'Horários por dia',
      );
    });
  });
}
