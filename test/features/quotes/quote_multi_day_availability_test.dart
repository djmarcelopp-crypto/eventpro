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
import 'package:eventpro/features/quotes/models/quote.dart';
import 'package:eventpro/features/quotes/models/quote_client_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_client_type.dart';
import 'package:eventpro/features/quotes/models/quote_event_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_status.dart';
import 'package:eventpro/features/quotes/models/quote_status_history_entry.dart';
import 'package:eventpro/features/team/models/quote_team_member.dart';
import 'package:eventpro/features/team/models/team_availability.dart';
import 'package:eventpro/features/team/models/team_member.dart';
import 'package:eventpro/features/team/models/team_member_status.dart';
import 'package:eventpro/features/team/utils/team_availability_calculator.dart';
import 'package:flutter_test/flutter_test.dart';

/// CP-2 — evento multi-dia na DISPONIBILIDADE.
///
/// Estes testes existem para travar a regra de negócio que o CP-2 introduz:
/// **um evento de 07 a 08/11 compromete recursos nos dois dias**, e não apenas
/// no primeiro. Antes do CP-2 os quatro resolvedores liam somente `date`, então
/// um recurso reservado para 07–08/11 aparecia como livre em 08/11 e um segundo
/// orçamento no dia 08 era aceito — double-booking silencioso.
///
/// Cenário adotado em todo o arquivo (deliberadamente SEM virada de meia-noite,
/// para que o dia 08 fique inequivocamente dentro da faixa):
///
/// * evento multi-dia: `07/11 10:00` → `08/11 16:00`
/// * concorrente no dia 08: `08/11 09:00` → `12:00`  → SOBREPÕE (conflito)
/// * concorrente no dia 08 à noite: `08/11 20:00` → `23:00` → não sobrepõe
///
/// A segunda asserção de cada grupo é a regressão que o CP-2 corrige: ela
/// FALHAVA antes, porque o período do evento multi-dia terminava em 07/11.
void main() {
  final now = DateTime(2026, 1, 1);

  Quote quote({
    required String id,
    DateTime? eventDate,
    DateTime? eventEndDate,
    QuoteStatus status = QuoteStatus.approved,
    String? startTime,
    String? endTime,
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
      eventSnapshot: QuoteEventSnapshot(
        name: 'Evento $id',
        date: eventDate,
        endDate: eventEndDate,
        startTime: startTime,
        endTime: endTime,
      ),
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

  /// Evento de dois dias: 07/11 10:00 → 08/11 16:00.
  Quote multiDay({required String id, QuoteStatus status = QuoteStatus.approved}) {
    return quote(
      id: id,
      eventDate: DateTime(2026, 11, 7),
      eventEndDate: DateTime(2026, 11, 8),
      startTime: '10:00',
      endTime: '16:00',
      status: status,
    );
  }

  /// Evento de um dia, somente em 08/11.
  Quote onSecondDay({
    required String id,
    String startTime = '09:00',
    String endTime = '12:00',
    QuoteStatus status = QuoteStatus.approved,
  }) {
    return quote(
      id: id,
      eventDate: DateTime(2026, 11, 8),
      startTime: startTime,
      endTime: endTime,
      status: status,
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

  Equipment equipment() => Equipment(
    id: 'eq-1',
    name: 'Caixa',
    categoryId: 'cat',
    totalQuantity: 10,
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

  group('Equipe — double-booking em qualquer dia da faixa', () {
    test('flags a conflict when another event falls on the SECOND day', () {
      final result = TeamAvailabilityCalculator.calculateForMember(
        member: member(),
        quoteTeamMembers: [
          teamLink(id: 'l1', quoteId: 'q-multi'),
          teamLink(id: 'l2', quoteId: 'q-second'),
        ],
        quotesById: {
          'q-multi': multiDay(id: 'q-multi'),
          'q-second': onSecondDay(id: 'q-second'),
        },
      );

      expect(
        result.conflicts,
        isNotEmpty,
        reason:
            'o evento multi-dia ocupa 08/11 até 16:00 e o segundo evento é '
            '08/11 09:00–12:00: colidem no dia 08',
      );
      expect(
        result.conflicts.map((c) => c.quoteId).toSet(),
        {'q-multi', 'q-second'},
      );
      expect(result.status, TeamAvailabilityStatus.unavailable);
    });

    test('does not flag a conflict after the range actually ends', () {
      final result = TeamAvailabilityCalculator.calculateForMember(
        member: member(),
        quoteTeamMembers: [
          teamLink(id: 'l1', quoteId: 'q-multi'),
          teamLink(id: 'l2', quoteId: 'q-later'),
        ],
        quotesById: {
          'q-multi': multiDay(id: 'q-multi'),
          'q-later': onSecondDay(
            id: 'q-later',
            startTime: '20:00',
            endTime: '23:00',
          ),
        },
      );

      expect(
        result.conflicts,
        isEmpty,
        reason: 'o evento termina às 16:00 do dia 08; 20:00 não colide',
      );
    });

    test('legacy single-day event keeps the previous conflict behavior', () {
      final result = TeamAvailabilityCalculator.calculateForMember(
        member: member(),
        quoteTeamMembers: [
          teamLink(id: 'l1', quoteId: 'q-legacy'),
          teamLink(id: 'l2', quoteId: 'q-second'),
        ],
        quotesById: {
          'q-legacy': quote(
            id: 'q-legacy',
            eventDate: DateTime(2026, 11, 7),
            startTime: '10:00',
            endTime: '16:00',
          ),
          'q-second': onSecondDay(id: 'q-second'),
        },
      );

      expect(
        result.conflicts,
        isEmpty,
        reason:
            'registro anterior à v34 (endDate == null) continua sendo de um dia '
            'e não alcança o dia 08',
      );
    });
  });

  group('Equipamento — estoque retido em qualquer dia da faixa', () {
    test('reserves stock across the range and reports the day-08 conflict', () {
      final result = EquipmentAvailabilityCalculator.calculateForEquipment(
        equipment: equipment(),
        quoteEquipment: [
          equipmentLine(id: 'l1', quoteId: 'q-multi', quantity: 10),
          equipmentLine(id: 'l2', quoteId: 'q-second', quantity: 10),
        ],
        quotesById: {
          'q-multi': multiDay(id: 'q-multi'),
          'q-second': onSecondDay(id: 'q-second'),
        },
      );

      expect(
        result.conflicts,
        isNotEmpty,
        reason:
            'as duas demandas concorrem em 08/11 e o estoque total é 10',
      );
      expect(result.conflicts.map((c) => c.quoteId).toSet(), {
        'q-multi',
        'q-second',
      });
      expect(result.level, EquipmentAvailabilityLevel.unavailable);
    });

    test('counts only the multi-day demand when nothing else overlaps', () {
      final result = EquipmentAvailabilityCalculator.calculateForEquipment(
        equipment: equipment(),
        quoteEquipment: [
          equipmentLine(id: 'l1', quoteId: 'q-multi', quantity: 4),
        ],
        quotesById: {'q-multi': multiDay(id: 'q-multi')},
      );

      expect(result.reservedQuantity, 4);
      expect(result.availableQuantity, 6);
      expect(result.conflicts, isEmpty);
    });

    test('legacy single-day event does not reserve the second day', () {
      final result = EquipmentAvailabilityCalculator.calculateForEquipment(
        equipment: equipment(),
        quoteEquipment: [
          equipmentLine(id: 'l1', quoteId: 'q-legacy', quantity: 10),
          equipmentLine(id: 'l2', quoteId: 'q-second', quantity: 10),
        ],
        quotesById: {
          'q-legacy': quote(
            id: 'q-legacy',
            eventDate: DateTime(2026, 11, 7),
            startTime: '10:00',
            endTime: '16:00',
          ),
          'q-second': onSecondDay(id: 'q-second'),
        },
      );

      expect(
        result.conflicts,
        isEmpty,
        reason: 'endDate == null é evento de um dia: nada reservado em 08/11',
      );
    });
  });

  group('Veículo — double-booking em qualquer dia da faixa', () {
    test('flags a conflict when another event falls on the SECOND day', () {
      final result = VehicleAvailabilityCalculator.calculateForVehicle(
        vehicle: vehicle(),
        quoteVehicles: [
          vehicleLink(id: 'l1', quoteId: 'q-multi'),
          vehicleLink(id: 'l2', quoteId: 'q-second'),
        ],
        quotesById: {
          'q-multi': multiDay(id: 'q-multi'),
          'q-second': onSecondDay(id: 'q-second'),
        },
      );

      expect(result.conflicts, isNotEmpty);
      expect(result.conflicts.map((c) => c.quoteId).toSet(), {
        'q-multi',
        'q-second',
      });
    });

    test('legacy single-day event does not block the second day', () {
      final result = VehicleAvailabilityCalculator.calculateForVehicle(
        vehicle: vehicle(),
        quoteVehicles: [
          vehicleLink(id: 'l1', quoteId: 'q-legacy'),
          vehicleLink(id: 'l2', quoteId: 'q-second'),
        ],
        quotesById: {
          'q-legacy': quote(
            id: 'q-legacy',
            eventDate: DateTime(2026, 11, 7),
            startTime: '10:00',
            endTime: '16:00',
          ),
          'q-second': onSecondDay(id: 'q-second'),
        },
      );

      expect(result.conflicts, isEmpty);
    });
  });

  group('Agenda — todos os dias da faixa ocupados', () {
    test('the event shows up on the second day of the range', () {
      final occupancy = AgendaOccupancy.fromQuote(multiDay(id: 'q-multi'))!;
      final result = AgendaAvailabilityAnalyzer.analyze(
        date: DateTime(2026, 11, 8),
        occupancies: [occupancy],
      );

      expect(
        result.occupancies,
        hasLength(1),
        reason: 'antes do CP-2 a consulta do dia 08/11 devolvia vazio, porque '
            'a ocupação terminava em 07/11',
      );
      expect(result.status, AgendaAvailabilityStatus.partial);
    });

    test('a fully covered intermediate day is reported as busy', () {
      final occupancy = AgendaOccupancy.fromQuote(
        quote(
          id: 'q-festival',
          eventDate: DateTime(2026, 11, 7),
          eventEndDate: DateTime(2026, 11, 9),
        ),
      )!;
      final result = AgendaAvailabilityAnalyzer.analyze(
        date: DateTime(2026, 11, 8),
        occupancies: [occupancy],
      );

      expect(
        result.status,
        AgendaAvailabilityStatus.busy,
        reason: 'o dia 08 está inteiramente contido na faixa 07→09/11',
      );
      expect(result.freeIntervals, isEmpty);
    });

    test('the range ends on the last day and does not leak afterwards', () {
      final occupancy = AgendaOccupancy.fromQuote(
        quote(
          id: 'q-festival',
          eventDate: DateTime(2026, 11, 7),
          eventEndDate: DateTime(2026, 11, 9),
        ),
      )!;
      final result = AgendaAvailabilityAnalyzer.analyze(
        date: DateTime(2026, 11, 10),
        occupancies: [occupancy],
      );

      expect(result.status, AgendaAvailabilityStatus.free);
      expect(result.occupancies, isEmpty);
    });
  });
}
