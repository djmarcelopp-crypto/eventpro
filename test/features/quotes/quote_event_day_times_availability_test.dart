// CP-3 (v36) — evento com HORÁRIOS POR DIA na DISPONIBILIDADE.
//
// O CP-2 provou que um evento multi-dia compromete recursos em TODOS os dias da
// faixa, tratando `date + startTime` → `endCivilDate + endTime` como um bloco
// contínuo. Isso está correto para um casamento que atravessa a noite, mas é
// grosseiro para um congresso: o bloco contínuo bloqueia também as madrugadas e
// os intervalos entre um dia e outro, que na vida real estão livres.
//
// O CP-3 mantém o bloco contínuo como PADRÃO (nada muda para o que já existe) e
// permite horários independentes por dia. É isso que estes testes travam:
//
// * modo por dia: o recurso volta a ficar livre ENTRE as janelas dos dias;
// * o valor não é contado em dobro quando as janelas do mesmo orçamento se
//   sobrepõem (virada de noite invadindo o dia seguinte);
// * a Agenda passa a ter uma ocupação por dia, com id único;
// * evento de um dia e evento contínuo seguem EXATAMENTE como antes.
import 'package:eventpro/features/agenda/models/agenda_availability_result.dart';
import 'package:eventpro/features/agenda/models/agenda_occupancy.dart';
import 'package:eventpro/features/agenda/utils/agenda_availability_analyzer.dart';
import 'package:eventpro/features/equipment/models/equipment.dart';
import 'package:eventpro/features/equipment/models/equipment_availability.dart';
import 'package:eventpro/features/equipment/models/equipment_status.dart';
import 'package:eventpro/features/equipment/models/quote_equipment.dart';
import 'package:eventpro/features/equipment/utils/equipment_availability_calculator.dart';
import 'package:eventpro/features/logistics/models/quote_vehicle.dart';
import 'package:eventpro/features/logistics/models/vehicle.dart';
import 'package:eventpro/features/logistics/models/vehicle_status.dart';
import 'package:eventpro/features/logistics/utils/vehicle_availability_calculator.dart';
import 'package:eventpro/features/quotes/models/event_day_times_mode.dart';
import 'package:eventpro/features/quotes/models/quote.dart';
import 'package:eventpro/features/quotes/models/quote_client_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_client_type.dart';
import 'package:eventpro/features/quotes/models/quote_event_day_time.dart';
import 'package:eventpro/features/quotes/models/quote_event_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_status.dart';
import 'package:eventpro/features/quotes/models/quote_status_history_entry.dart';
import 'package:eventpro/features/team/models/quote_team_member.dart';
import 'package:eventpro/features/team/models/team_member.dart';
import 'package:eventpro/features/team/models/team_member_status.dart';
import 'package:eventpro/features/team/utils/team_availability_calculator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 1, 1);

  Quote quote({
    required String id,
    QuoteEventSnapshot? event,
    QuoteStatus status = QuoteStatus.approved,
  }) {
    return Quote(
      id: id,
      number: 'ORC-$id',
      status: status,
      clientSnapshot: const QuoteClientSnapshot(
        sourceClientId: 'c1',
        type: QuoteClientType.individual,
        displayName: 'Cliente',
        phone: '67999990000',
      ),
      eventSnapshot: event ?? QuoteEventSnapshot.empty,
      items: const [],
      subtotalCents: 0,
      discountCents: 0,
      freightCents: 0,
      totalCents: 0,
      statusHistory: [
        QuoteStatusHistoryEntry(
          previousStatus: null,
          newStatus: status,
          changedAt: now,
        ),
      ],
      createdAt: now,
      updatedAt: now,
    );
  }

  /// Congresso de dois dias por dia: 07/11 10:00–16:00 e 08/11 09:00–12:00.
  ///
  /// Repare no VAZIO entre as janelas: 07/11 das 16:00 até o fim do dia, e a
  /// madrugada de 08/11 até 09:00. É esse intervalo que o bloco contínuo do
  /// CP-2 bloqueava e que o modo por dia devolve à operação.
  QuoteEventSnapshot congressEvent() {
    return QuoteEventSnapshot(
      name: 'Congresso',
      date: DateTime(2026, 11, 7),
      endDate: DateTime(2026, 11, 8),
      dayTimesMode: EventDayTimesMode.perDay,
      dayTimes: [
        QuoteEventDayTime(
          date: DateTime(2026, 11, 7),
          startTime: '10:00',
          endTime: '16:00',
        ),
        QuoteEventDayTime(
          date: DateTime(2026, 11, 8),
          startTime: '09:00',
          endTime: '12:00',
        ),
      ],
    );
  }

  /// O MESMO compromisso em bloco contínuo — o comportamento do CP-2, que
  /// continua sendo o padrão para todo registro que não opta por dia.
  QuoteEventSnapshot continuousEquivalent() {
    return QuoteEventSnapshot(
      name: 'Congresso',
      date: DateTime(2026, 11, 7),
      endDate: DateTime(2026, 11, 8),
      startTime: '10:00',
      endTime: '12:00',
    );
  }

  Quote onDay({
    required String id,
    required int day,
    String startTime = '09:00',
    String endTime = '12:00',
  }) {
    return quote(
      id: id,
      event: QuoteEventSnapshot(
        name: 'Evento $id',
        date: DateTime(2026, 11, day),
        startTime: startTime,
        endTime: endTime,
      ),
    );
  }

  TeamMember member() => TeamMember(
    id: 'member-1',
    name: 'Ana',
    phone: '11999999999',
    roleId: 'role-1',
    dailyRate: 25_000,
    status: TeamMemberStatus.active,
    createdAt: now,
    updatedAt: now,
  );

  QuoteTeamMember teamLink({required String id, required String quoteId}) =>
      QuoteTeamMember(
        id: id,
        quoteId: quoteId,
        teamMemberId: 'member-1',
        roleId: 'role-1',
        dailyRate: 25_000,
        createdAt: now,
        updatedAt: now,
      );

  Equipment equipment({int totalQuantity = 10}) => Equipment(
    id: 'eq-1',
    name: 'Caixa',
    categoryId: 'cat',
    totalQuantity: totalQuantity,
    status: EquipmentStatus.available,
    createdAt: now,
    updatedAt: now,
  );

  QuoteEquipment equipmentLine({
    required String id,
    required String quoteId,
    required int quantity,
  }) => QuoteEquipment(
    id: id,
    quoteId: quoteId,
    equipmentId: 'eq-1',
    quantity: quantity,
    createdAt: now,
    updatedAt: now,
  );

  Vehicle vehicle() => Vehicle(
    id: 'vehicle-1',
    plate: 'ABC1D23',
    vehicleTypeId: 'type-1',
    payloadCapacityKg: 800,
    volumeCapacityM3: 8,
    status: VehicleStatus.available,
    createdAt: now,
    updatedAt: now,
  );

  QuoteVehicle vehicleLink({required String id, required String quoteId}) =>
      QuoteVehicle(
        id: id,
        quoteId: quoteId,
        vehicleId: 'vehicle-1',
        freightCostCents: 0,
        createdAt: now,
        updatedAt: now,
      );

  group('Equipe — o intervalo ENTRE os dias volta a aceitar escala', () {
    test('não conflita no vácuo entre as janelas dos dois dias', () {
      final result = TeamAvailabilityCalculator.calculateForMember(
        member: member(),
        quoteTeamMembers: [
          teamLink(id: 'l1', quoteId: 'q-congress'),
          teamLink(id: 'l2', quoteId: 'q-evening'),
        ],
        quotesById: {
          'q-congress': quote(id: 'q-congress', event: congressEvent()),
          // 07/11 18:00–20:00: depois do fim do dia 07 (16:00) e antes do
          // começo do dia 08 (09:00).
          'q-evening': onDay(
            id: 'q-evening',
            day: 7,
            startTime: '18:00',
            endTime: '20:00',
          ),
        },
      );

      expect(
        result.conflicts,
        isEmpty,
        reason:
            'no modo por dia a equipe está livre após as 16:00 do dia 07; é '
            'exatamente esse ganho que o CP-3 entrega',
      );
    });

    test('o MESMO compromisso em bloco contínuo conflita nesse intervalo', () {
      final result = TeamAvailabilityCalculator.calculateForMember(
        member: member(),
        quoteTeamMembers: [
          teamLink(id: 'l1', quoteId: 'q-continuous'),
          teamLink(id: 'l2', quoteId: 'q-evening'),
        ],
        quotesById: {
          'q-continuous': quote(
            id: 'q-continuous',
            event: continuousEquivalent(),
          ),
          'q-evening': onDay(
            id: 'q-evening',
            day: 7,
            startTime: '18:00',
            endTime: '20:00',
          ),
        },
      );

      expect(
        result.conflicts,
        isNotEmpty,
        reason:
            'o bloco contínuo vai de 07/11 10:00 a 08/11 12:00 e engole as '
            '18:00 do dia 07 — é o comportamento preservado do CP-2',
      );
    });

    test('ainda conflita DENTRO de uma das janelas dos dias', () {
      final result = TeamAvailabilityCalculator.calculateForMember(
        member: member(),
        quoteTeamMembers: [
          teamLink(id: 'l1', quoteId: 'q-congress'),
          teamLink(id: 'l2', quoteId: 'q-clash'),
        ],
        quotesById: {
          'q-congress': quote(id: 'q-congress', event: congressEvent()),
          'q-clash': onDay(id: 'q-clash', day: 8, startTime: '10:00'),
        },
      );

      expect(result.conflicts, isNotEmpty);
      expect(result.conflicts.map((c) => c.quoteId).toSet(), {
        'q-congress',
        'q-clash',
      });
    });

    test('uma entrada de consumo por dia no modo por dia', () {
      final result = TeamAvailabilityCalculator.calculateForMember(
        member: member(),
        quoteTeamMembers: [teamLink(id: 'l1', quoteId: 'q-congress')],
        quotesById: {
          'q-congress': quote(id: 'q-congress', event: congressEvent()),
        },
      );

      expect(result.consumingQuotes, hasLength(2));
      expect(result.consumingQuotes[0].eventPeriod.start, DateTime(2026, 11, 7, 10));
      expect(result.consumingQuotes[1].eventPeriod.end, DateTime(2026, 11, 8, 12));
    });

    test('o conflito reportado aponta a JANELA que colide, não a primeira', () {
      final result = TeamAvailabilityCalculator.calculateForMember(
        member: member(),
        quoteTeamMembers: [
          teamLink(id: 'l1', quoteId: 'q-congress'),
          teamLink(id: 'l2', quoteId: 'q-clash'),
        ],
        quotesById: {
          'q-congress': quote(id: 'q-congress', event: congressEvent()),
          'q-clash': onDay(id: 'q-clash', day: 8, startTime: '10:00'),
        },
      );

      final congressConflict = result.conflicts.firstWhere(
        (c) => c.quoteId == 'q-congress',
      );

      expect(
        congressConflict.eventPeriod.start,
        DateTime(2026, 11, 8, 9),
        reason: 'a colisão é no dia 08; apontar o dia 07 seria enganoso',
      );
    });

    test('evento de um dia em modo por dia não muda nada', () {
      final result = TeamAvailabilityCalculator.calculateForMember(
        member: member(),
        quoteTeamMembers: [
          teamLink(id: 'l1', quoteId: 'q-single'),
          teamLink(id: 'l2', quoteId: 'q-clash'),
        ],
        quotesById: {
          'q-single': quote(
            id: 'q-single',
            event: QuoteEventSnapshot(
              name: 'Festa',
              date: DateTime(2026, 11, 7),
              startTime: '10:00',
              endTime: '16:00',
              dayTimesMode: EventDayTimesMode.perDay,
            ),
          ),
          'q-clash': onDay(
            id: 'q-clash',
            day: 7,
            startTime: '15:00',
            endTime: '17:00',
          ),
        },
      );

      expect(result.conflicts, isNotEmpty);
      expect(result.consumingQuotes, hasLength(2));
    });
  });

  group('Equipamento — estoque por janela, sem contagem em dobro', () {
    test('reserva cada dia e libera o intervalo entre eles', () {
      final result = EquipmentAvailabilityCalculator.calculateForEquipment(
        equipment: equipment(),
        quoteEquipment: [equipmentLine(id: 'l1', quoteId: 'q-congress', quantity: 4)],
        quotesById: {
          'q-congress': quote(id: 'q-congress', event: congressEvent()),
        },
      );

      expect(
        result.reservedQuantity,
        4,
        reason:
            'as janelas não se sobrepõem, então o pico é a quantidade de uma '
            'delas — o recurso é reutilizado no dia seguinte',
      );
      expect(result.consumingQuotes, hasLength(2));
      expect(result.conflicts, isEmpty);
    });

    test('conflita com um concorrente que cai na janela do segundo dia', () {
      final result = EquipmentAvailabilityCalculator.calculateForEquipment(
        equipment: equipment(),
        quoteEquipment: [
          equipmentLine(id: 'l1', quoteId: 'q-congress', quantity: 10),
          equipmentLine(id: 'l2', quoteId: 'q-clash', quantity: 10),
        ],
        quotesById: {
          'q-congress': quote(id: 'q-congress', event: congressEvent()),
          'q-clash': onDay(id: 'q-clash', day: 8, startTime: '10:00'),
        },
      );

      expect(result.conflicts, isNotEmpty);
      expect(result.level, EquipmentAvailabilityLevel.unavailable);
    });

    test('NÃO conta em dobro quando as janelas do MESMO orçamento se sobrepõem', () {
      // Dia 07 vira a noite até 02:00 do dia 08; o dia 08 começa 01:00. As duas
      // janelas se sobrepõem entre 01:00 e 02:00 do dia 08.
      final overlapping = QuoteEventSnapshot(
        name: 'Festival',
        date: DateTime(2026, 11, 7),
        endDate: DateTime(2026, 11, 8),
        dayTimesMode: EventDayTimesMode.perDay,
        dayTimes: [
          QuoteEventDayTime(
            date: DateTime(2026, 11, 7),
            startTime: '20:00',
            endTime: '02:00',
          ),
          QuoteEventDayTime(
            date: DateTime(2026, 11, 8),
            startTime: '01:00',
            endTime: '06:00',
          ),
        ],
      );

      final result = EquipmentAvailabilityCalculator.calculateForEquipment(
        equipment: equipment(),
        quoteEquipment: [
          equipmentLine(id: 'l1', quoteId: 'q-festival', quantity: 10),
        ],
        quotesById: {'q-festival': quote(id: 'q-festival', event: overlapping)},
      );

      expect(
        result.reservedQuantity,
        10,
        reason:
            'é o MESMO equipamento em uso contínuo: somar as duas janelas '
            'daria 20 e inventaria um estoque que não existe',
      );
      expect(
        result.conflicts,
        isEmpty,
        reason: 'sem fundir as janelas, o orçamento conflitaria consigo mesmo',
      );
      expect(
        result.consumingQuotes,
        hasLength(1),
        reason: 'as janelas sobrepostas viram uma única janela fundida',
      );
    });

    test('estoque apertado com janelas disjuntas não é tratado como pico', () {
      final result = EquipmentAvailabilityCalculator.calculateForEquipment(
        equipment: equipment(totalQuantity: 4),
        quoteEquipment: [
          equipmentLine(id: 'l1', quoteId: 'q-congress', quantity: 4),
        ],
        quotesById: {
          'q-congress': quote(id: 'q-congress', event: congressEvent()),
        },
      );

      expect(
        result.reservedQuantity,
        4,
        reason: 'as 4 unidades voltam ao estoque entre os dias',
      );
      expect(result.availableQuantity, 0);
      expect(result.conflicts, isEmpty);
    });
  });

  group('Veículo — mesma regra por dia', () {
    test('libera o intervalo entre as janelas dos dias', () {
      final result = VehicleAvailabilityCalculator.calculateForVehicle(
        vehicle: vehicle(),
        quoteVehicles: [
          vehicleLink(id: 'l1', quoteId: 'q-congress'),
          vehicleLink(id: 'l2', quoteId: 'q-evening'),
        ],
        quotesById: {
          'q-congress': quote(id: 'q-congress', event: congressEvent()),
          'q-evening': onDay(
            id: 'q-evening',
            day: 7,
            startTime: '18:00',
            endTime: '20:00',
          ),
        },
      );

      expect(result.conflicts, isEmpty);
    });

    test('conflita dentro de uma janela', () {
      final result = VehicleAvailabilityCalculator.calculateForVehicle(
        vehicle: vehicle(),
        quoteVehicles: [
          vehicleLink(id: 'l1', quoteId: 'q-congress'),
          vehicleLink(id: 'l2', quoteId: 'q-clash'),
        ],
        quotesById: {
          'q-congress': quote(id: 'q-congress', event: congressEvent()),
          'q-clash': onDay(id: 'q-clash', day: 8, startTime: '10:00'),
        },
      );

      expect(result.conflicts, isNotEmpty);
    });
  });

  group('Agenda — uma ocupação por dia', () {
    test('modo por dia gera uma ocupação por dia, com ids únicos', () {
      final occupancies = AgendaOccupancy.fromQuoteAll(
        quote(id: 'q-congress', event: congressEvent()),
      );

      expect(occupancies, hasLength(2));
      expect(
        occupancies.map((o) => o.id).toSet(),
        hasLength(2),
        reason:
            'repetir `quote-<id>` faria a lista tratar dias distintos como a '
            'mesma entrada',
      );
      expect(occupancies[0].start, DateTime(2026, 11, 7, 10));
      expect(occupancies[0].end, DateTime(2026, 11, 7, 16));
      expect(occupancies[1].start, DateTime(2026, 11, 8, 9));
      expect(occupancies[1].end, DateTime(2026, 11, 8, 12));
    });

    test('o dia 07 fica LIVRE depois das 16:00 no modo por dia', () {
      final occupancies = AgendaOccupancy.fromQuoteAll(
        quote(id: 'q-congress', event: congressEvent()),
      );

      final result = AgendaAvailabilityAnalyzer.analyze(
        date: DateTime(2026, 11, 7),
        occupancies: occupancies,
      );

      expect(
        result.status,
        AgendaAvailabilityStatus.partial,
        reason: 'o dia tem janela ocupada e janela livre',
      );
      expect(result.occupancies, hasLength(1));
      expect(
        result.freeIntervals,
        isNotEmpty,
        reason:
            'o bloco contínuo do CP-2 marcava o dia inteiro como ocupado; o '
            'modo por dia devolve a noite',
      );
    });

    test('continua havendo ocupação nos DOIS dias', () {
      final occupancies = AgendaOccupancy.fromQuoteAll(
        quote(id: 'q-congress', event: congressEvent()),
      );

      for (final day in [7, 8]) {
        final result = AgendaAvailabilityAnalyzer.analyze(
          date: DateTime(2026, 11, day),
          occupancies: occupancies,
        );

        expect(
          result.occupancies,
          hasLength(1),
          reason: 'o dia $day faz parte do evento',
        );
      }
    });

    test('evento contínuo continua sendo UMA ocupação, com o id de sempre', () {
      final occupancies = AgendaOccupancy.fromQuoteAll(
        quote(id: 'q-continuous', event: continuousEquivalent()),
      );

      expect(occupancies, hasLength(1));
      expect(
        occupancies.single.id,
        'quote-q-continuous',
        reason: 'o id não pode ganhar sufixo quando só há uma ocupação',
      );
      expect(occupancies.single.start, DateTime(2026, 11, 7, 10));
      expect(occupancies.single.end, DateTime(2026, 11, 8, 12));
    });

    test('status rejeitado não gera ocupação', () {
      final occupancies = AgendaOccupancy.fromQuoteAll(
        quote(
          id: 'q-rejected',
          event: congressEvent(),
          status: QuoteStatus.rejected,
        ),
      );

      expect(occupancies, isEmpty);
    });

    test('evento sem data não gera ocupação', () {
      expect(
        AgendaOccupancy.fromQuoteAll(
          quote(
            id: 'q-nodate',
            event: const QuoteEventSnapshot(
              name: 'Sem data',
              dayTimesMode: EventDayTimesMode.perDay,
            ),
          ),
        ),
        isEmpty,
      );
    });
  });
}
