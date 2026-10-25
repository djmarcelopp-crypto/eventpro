import 'package:eventpro/features/agenda/models/agenda_occupancy.dart';
import 'package:eventpro/features/billing/models/invoice_list_summary.dart';
import 'package:eventpro/features/billing/models/invoice_status.dart';
import 'package:eventpro/features/contracts/models/contract_status.dart';
import 'package:eventpro/features/dashboard/utils/dashboard_operations_builder.dart';
import 'package:eventpro/features/equipment/models/equipment_list_summary.dart';
import 'package:eventpro/features/logistics/models/vehicle_list_summary.dart';
import 'package:eventpro/features/quotes/models/quote_status.dart';
import 'package:eventpro/features/team/models/team_list_summary.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../billing/billing_test_helpers.dart' as billing;
import '../../contracts/contracts_test_helpers.dart' as contracts;

void main() {
  group('DashboardOperationsBuilder', () {
    final now = DateTime(2026, 7, 17, 12);

    test('assembles KPIs from existing module data without new totals', () {
      final snapshot = DashboardOperationsBuilder.build(
        clock: () => now,
        occupancy: [
          AgendaOccupancy(
            id: 'q1',
            kind: AgendaOccupancyKind.confirmed,
            title: 'Casamento',
            start: DateTime(2026, 7, 17, 18),
            end: DateTime(2026, 7, 17, 23),
            sourceQuoteId: 'quote-1',
          ),
          AgendaOccupancy(
            id: 'q2',
            kind: AgendaOccupancyKind.proposal,
            title: 'Aniversário',
            start: DateTime(2026, 7, 20, 18),
            end: DateTime(2026, 7, 20, 23),
            sourceQuoteId: 'quote-2',
          ),
        ],
        quotes: [
          contracts
              .buildTestQuote(id: 'quote-1')
              .copyWith(status: QuoteStatus.sent),
          contracts
              .buildTestQuote(id: 'quote-2')
              .copyWith(status: QuoteStatus.approved),
        ],
        contracts: [
          contracts.buildTestContract(
            id: 'c-1',
            status: ContractStatus.sent,
            sentAt: DateTime(2026, 7, 16),
          ),
        ],
        invoices: [
          billing.buildTestInvoice(
            id: 'i-1',
            status: InvoiceStatus.issued,
            totalCents: 5000,
          ),
          billing.buildTestInvoice(
            id: 'i-2',
            invoiceNumber: 'INV-2026-0002',
            status: InvoiceStatus.paid,
            totalCents: 9000,
          ),
        ],
        invoiceSummary: const InvoiceListSummary(
          total: 2,
          draft: 0,
          issued: 1,
          paid: 1,
          cancelled: 0,
          reversed: 0,
          totalBilledCents: 14000,
          totalPaidCents: 9000,
          totalPendingCents: 5000,
        ),
        equipmentSummary: const EquipmentListSummary(
          totalItems: 3,
          totalQuantity: 10,
          availableCount: 1,
          reservedCount: 1,
          maintenanceCount: 1,
          inactiveCount: 0,
        ),
        teamSummary: const TeamListSummary(
          totalMembers: 4,
          activeCount: 2,
          unavailableCount: 1,
          inactiveCount: 1,
          rolesCount: 2,
        ),
        vehicleSummary: const VehicleListSummary(
          total: 3,
          available: 1,
          maintenance: 1,
          unavailable: 1,
          inactive: 0,
          typeCount: 1,
        ),
      );

      expect(snapshot.eventsToday, hasLength(1));
      expect(snapshot.eventsThisWeek, hasLength(2));
      expect(snapshot.pendingQuotes, hasLength(1));
      expect(snapshot.contractsAwaitingSignature, hasLength(1));
      expect(snapshot.issuedInvoices, hasLength(1));
      expect(snapshot.plannedRevenueCents, 5000);
      expect(snapshot.receivedRevenueCents, 9000);
      expect(snapshot.unavailableEquipmentCount, 2);
      expect(snapshot.unavailableTeamCount, 1);
      expect(snapshot.unavailableVehicleCount, 2);
      expect(snapshot.alerts, isNotEmpty);
      expect(snapshot.recentActivities, isNotEmpty);
    });

    test('conta bloqueios manuais, como a Agenda', () {
      // Cenário real observado: o dia tinha 2 compromissos e AMBOS eram
      // bloqueios manuais (nenhum orçamento com evento no dia). O card mostrava
      // 0 enquanto a Agenda mostrava "2 compromisso(s) neste dia".
      final snapshot = DashboardOperationsBuilder.build(
        clock: () => now,
        occupancy: [
          AgendaOccupancy(
            id: 'block-1',
            kind: AgendaOccupancyKind.block,
            title: 'Montagem de som — show',
            start: DateTime(2026, 7, 17, 8),
            end: DateTime(2026, 7, 17, 11),
            sourceBlockId: 'b-1',
          ),
          AgendaOccupancy(
            id: 'block-2',
            kind: AgendaOccupancyKind.block,
            title: 'FESTA DOLLAR',
            start: DateTime(2026, 7, 17, 23),
            end: DateTime(2026, 7, 18, 5),
            sourceBlockId: 'b-2',
          ),
        ],
        quotes: const [],
        contracts: const [],
        invoices: const [],
        invoiceSummary: InvoiceListSummary.empty,
        equipmentSummary: EquipmentListSummary.empty,
        teamSummary: TeamListSummary.empty,
        vehicleSummary: VehicleListSummary.empty,
      );

      expect(snapshot.eventsToday, hasLength(2));
      expect(
        snapshot.eventsToday.map((e) => e.title),
        ['Montagem de som — show', 'FESTA DOLLAR'],
      );
      expect(snapshot.eventsThisWeek, hasLength(2));
    });

    test('evento real independente de orçamento conta como operação', () {
      // Evento real sem proposta/contrato é trabalho a executar: entra na lista
      // de próximos eventos. Um BLOQUEIO de disponibilidade não entra.
      final snapshot = DashboardOperationsBuilder.build(
        clock: () => now,
        occupancy: [
          AgendaOccupancy(
            id: 'block-event',
            kind: AgendaOccupancyKind.event,
            title: 'INAUGURACAO IGREJA MATRIZ',
            start: DateTime(2026, 7, 20, 17),
            end: DateTime(2026, 7, 20, 21),
            sourceBlockId: 'e-1',
          ),
          AgendaOccupancy(
            id: 'block-availability',
            kind: AgendaOccupancyKind.block,
            title: 'Folga',
            start: DateTime(2026, 7, 21, 8),
            end: DateTime(2026, 7, 21, 12),
            sourceBlockId: 'b-1',
          ),
        ],
        quotes: const [],
        contracts: const [],
        invoices: const [],
        invoiceSummary: InvoiceListSummary.empty,
        equipmentSummary: EquipmentListSummary.empty,
        teamSummary: TeamListSummary.empty,
        vehicleSummary: VehicleListSummary.empty,
      );

      expect(
        snapshot.upcomingEvents.map((e) => e.title),
        contains('INAUGURACAO IGREJA MATRIZ'),
      );
      expect(
        snapshot.upcomingEvents.map((e) => e.title),
        isNot(contains('Folga')),
      );
    });

    test('usa sobreposição, não o início dentro do dia', () {
      // O compromisso começou ontem à noite e termina hoje de manhã: a Agenda
      // mostra nos DOIS dias. Antes, o dashboard só o contava no dia do início.
      final snapshot = DashboardOperationsBuilder.build(
        clock: () => now,
        occupancy: [
          AgendaOccupancy(
            id: 'overnight',
            kind: AgendaOccupancyKind.confirmed,
            title: 'Casamento que vira a noite',
            start: DateTime(2026, 7, 16, 22),
            end: DateTime(2026, 7, 17, 3),
            sourceQuoteId: 'q-1',
          ),
        ],
        quotes: const [],
        contracts: const [],
        invoices: const [],
        invoiceSummary: InvoiceListSummary.empty,
        equipmentSummary: EquipmentListSummary.empty,
        teamSummary: TeamListSummary.empty,
        vehicleSummary: VehicleListSummary.empty,
      );

      expect(snapshot.eventsToday, hasLength(1));
      expect(snapshot.eventsToday.single.title, 'Casamento que vira a noite');
    });

    test('o contador do dia coincide com o da Agenda', () {
      // Invariante: para a mesma coleção e o mesmo dia, o KPI do dashboard e a
      // leitura de dia da Agenda têm de dar o MESMO número. É o teste que
      // impede os dois indicadores de divergirem de novo.
      final occupancy = [
        AgendaOccupancy(
          id: 'block-1',
          kind: AgendaOccupancyKind.block,
          title: 'Montagem',
          start: DateTime(2026, 7, 17, 8),
          end: DateTime(2026, 7, 17, 11),
          sourceBlockId: 'b-1',
        ),
        AgendaOccupancy(
          id: 'quote-1',
          kind: AgendaOccupancyKind.confirmed,
          title: 'Casamento',
          start: DateTime(2026, 7, 17, 18),
          end: DateTime(2026, 7, 17, 23),
          sourceQuoteId: 'q-1',
        ),
        AgendaOccupancy(
          id: 'quote-2',
          kind: AgendaOccupancyKind.proposal,
          title: 'Aniversário',
          start: DateTime(2026, 7, 20, 18),
          end: DateTime(2026, 7, 20, 23),
          sourceQuoteId: 'q-2',
        ),
      ];

      final snapshot = DashboardOperationsBuilder.build(
        clock: () => now,
        occupancy: occupancy,
        quotes: const [],
        contracts: const [],
        invoices: const [],
        invoiceSummary: InvoiceListSummary.empty,
        equipmentSummary: EquipmentListSummary.empty,
        teamSummary: TeamListSummary.empty,
        vehicleSummary: VehicleListSummary.empty,
      );

      // Mesma regra da Agenda (`_itemsForDay`): sobreposição com o dia.
      final dayStart = DateTime(2026, 7, 17);
      final dayEnd = dayStart.add(const Duration(days: 1));
      final agendaCount = occupancy
          .where(
            (item) => item.start.isBefore(dayEnd) && item.end.isAfter(dayStart),
          )
          .length;

      expect(snapshot.eventsToday, hasLength(agendaCount));
      expect(snapshot.eventsToday, hasLength(2));
    });
  });
}
