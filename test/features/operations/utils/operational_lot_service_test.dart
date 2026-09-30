import 'package:eventpro/features/equipment/models/equipment.dart';
import 'package:eventpro/features/equipment/models/equipment_status.dart';
import 'package:eventpro/features/equipment/models/quote_equipment.dart';
import 'package:eventpro/features/logistics/models/quote_vehicle.dart';
import 'package:eventpro/features/logistics/models/vehicle.dart';
import 'package:eventpro/features/logistics/models/vehicle_status.dart';
import 'package:eventpro/features/operations/models/lot_checklist_category.dart';
import 'package:eventpro/features/operations/models/operational_lot_creation_result.dart';
import 'package:eventpro/features/operations/models/operational_lot_status.dart';
import 'package:eventpro/features/operations/models/operational_lot_transition_result.dart';
import 'package:eventpro/features/operations/utils/operational_lot_service.dart';
import 'package:eventpro/features/operations/utils/operational_lot_validator.dart';
import 'package:eventpro/features/quotes/models/quote.dart';
import 'package:eventpro/features/quotes/models/quote_client_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_client_type.dart';
import 'package:eventpro/features/quotes/models/quote_event_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_status.dart';
import 'package:eventpro/features/team/models/quote_team_member.dart';
import 'package:eventpro/features/team/models/team_member.dart';
import 'package:eventpro/features/team/models/team_member_status.dart';
import 'package:eventpro/features/team/models/team_role.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../equipment/fakes/fake_equipment_repository.dart';
import '../../equipment/fakes/fake_quote_equipment_repository.dart';
import '../../logistics/fakes/fake_quote_vehicle_repository.dart';
import '../../logistics/fakes/fake_vehicle_repository.dart';
import '../../quotes/fakes/fake_quote_repository.dart';
import '../../team/fakes/fake_quote_team_repository.dart';
import '../../team/fakes/fake_team_member_repository.dart';
import '../../team/fakes/fake_team_role_repository.dart';
import '../fakes/fake_operational_lot_repository.dart';

void main() {
  final fixedNow = DateTime(2026, 8, 1, 12);
  final earlier = DateTime(2024, 1, 1);

  late FakeOperationalLotRepository lotRepository;
  late FakeQuoteRepository quoteRepository;
  late FakeQuoteEquipmentRepository quoteEquipmentRepository;
  late FakeEquipmentRepository equipmentRepository;
  late FakeQuoteTeamRepository quoteTeamRepository;
  late FakeTeamMemberRepository teamMemberRepository;
  late FakeTeamRoleRepository teamRoleRepository;
  late FakeQuoteVehicleRepository quoteVehicleRepository;
  late FakeVehicleRepository vehicleRepository;

  OperationalLotService buildService({DateTime? now}) {
    return OperationalLotService(
      lotRepository: lotRepository,
      quoteRepository: quoteRepository,
      quoteEquipmentRepository: quoteEquipmentRepository,
      equipmentRepository: equipmentRepository,
      quoteTeamRepository: quoteTeamRepository,
      teamMemberRepository: teamMemberRepository,
      teamRoleRepository: teamRoleRepository,
      quoteVehicleRepository: quoteVehicleRepository,
      vehicleRepository: vehicleRepository,
      clock: () => now ?? fixedNow,
    );
  }

  Quote buildQuote({
    String id = 'quote-1',
    QuoteStatus status = QuoteStatus.approved,
    String eventName = 'Casamento Ana & João',
    DateTime? eventDate,
    DateTime? eventEndDate,
    String venueName = 'Espaço Villa',
    String clientName = 'Maria Silva',
  }) {
    return Quote(
      id: id,
      number: 'ORC-2026-0001',
      status: status,
      clientSnapshot: QuoteClientSnapshot(
        type: QuoteClientType.individual,
        displayName: clientName,
      ),
      eventSnapshot: QuoteEventSnapshot(
        name: eventName,
        date: eventDate ?? DateTime(2026, 3, 14),
        endDate: eventEndDate,
        venueName: venueName,
      ),
      items: const [],
      subtotalCents: 100_000,
      discountCents: 0,
      freightCents: 0,
      totalCents: 100_000,
      statusHistory: const [],
      createdAt: earlier,
      updatedAt: earlier,
    );
  }

  setUp(() {
    lotRepository = FakeOperationalLotRepository();
    quoteRepository = FakeQuoteRepository();
    quoteEquipmentRepository = FakeQuoteEquipmentRepository();
    equipmentRepository = FakeEquipmentRepository();
    quoteTeamRepository = FakeQuoteTeamRepository();
    teamMemberRepository = FakeTeamMemberRepository();
    teamRoleRepository = FakeTeamRoleRepository();
    quoteVehicleRepository = FakeQuoteVehicleRepository();
    vehicleRepository = FakeVehicleRepository();
  });

  Future<void> seedFullQuote({
    String? quoteId,
    Quote? quote,
    bool withEquipment = true,
    bool withTeam = true,
    bool withVehicles = true,
  }) async {
    final resolved = quote ?? buildQuote(id: quoteId ?? 'quote-1');
    final resolvedQuoteId = resolved.id;
    final existingQuotes = await quoteRepository.listAll();
    if (!existingQuotes.any((current) => current.id == resolvedQuoteId)) {
      quoteRepository = FakeQuoteRepository(
        initialQuotes: [...existingQuotes, resolved],
      );
    }
    if (withEquipment) {
      await equipmentRepository.insert(
        Equipment(
          id: 'eq-1',
          name: 'Caixa de Som',
          categoryId: 'cat-1',
          totalQuantity: 10,
          status: EquipmentStatus.available,
          createdAt: earlier,
          updatedAt: earlier,
        ),
      );
      await quoteEquipmentRepository.insert(
        QuoteEquipment(
          id: 'qe-1',
          quoteId: resolvedQuoteId,
          equipmentId: 'eq-1',
          quantity: 4,
          createdAt: earlier,
          updatedAt: earlier,
        ),
      );
    }
    if (withTeam) {
      await teamRoleRepository.insert(
        TeamRole(
          id: 'role-1',
          name: 'Técnico de Áudio',
          createdAt: earlier,
          updatedAt: earlier,
        ),
      );
      await teamMemberRepository.insert(
        TeamMember(
          id: 'member-1',
          name: 'João Souza',
          phone: '67999990000',
          roleId: 'role-1',
          dailyRate: 45_000,
          status: TeamMemberStatus.active,
          professionalRating: 5,
          createdAt: earlier,
          updatedAt: earlier,
        ),
      );
      await quoteTeamRepository.insert(
        QuoteTeamMember(
          id: 'qt-1',
          quoteId: resolvedQuoteId,
          teamMemberId: 'member-1',
          roleId: 'role-1',
          dailyRate: 40_000,
          createdAt: earlier,
          updatedAt: earlier,
        ),
      );
    }
    if (withVehicles) {
      await vehicleRepository.insert(
        Vehicle(
          id: 'veh-1',
          plate: 'ABC1D23',
          vehicleTypeId: 'vt-1',
          payloadCapacityKg: 900,
          volumeCapacityM3: 4,
          status: VehicleStatus.available,
          createdAt: earlier,
          updatedAt: earlier,
        ),
      );
      await quoteVehicleRepository.insert(
        QuoteVehicle(
          id: 'qv-1',
          quoteId: resolvedQuoteId,
          vehicleId: 'veh-1',
          freightCostCents: 50_000,
          driverTeamMemberId: 'member-1',
          plannedDepartureAt: DateTime(2026, 3, 14, 8),
          plannedReturnAt: DateTime(2026, 3, 14, 23),
          createdAt: earlier,
          updatedAt: earlier,
        ),
      );
    }
  }

  group('createFromQuote', () {
    test('cria lote a partir de orçamento aprovado', () async {
      await seedFullQuote();
      final service = buildService();

      final result = await service.createFromQuote(quoteId: 'quote-1');

      expect(result.isSuccess, isTrue);
      final lot = result.lot!;
      expect(lot.quoteId, 'quote-1');
      expect(lot.eventName, 'Casamento Ana & João');
      expect(lot.clientName, 'Maria Silva');
      expect(lot.eventDate, DateTime(2026, 3, 14));
      expect(lot.venueName, 'Espaço Villa');
      expect(lot.status, OperationalLotStatus.planned);
      expect(lot.createdAt, fixedNow);
      expect(lot.updatedAt, fixedNow);
    });

    test('rejeita orçamento não aprovado', () async {
      for (final status in [
        QuoteStatus.draft,
        QuoteStatus.sent,
        QuoteStatus.rejected,
        QuoteStatus.cancelled,
      ]) {
        quoteRepository = FakeQuoteRepository(
          initialQuotes: [buildQuote(status: status)],
        );
        final result = await buildService().createFromQuote(quoteId: 'quote-1');

        expect(result.status, OperationalLotCreationStatus.validationFailed);
        expect(
          result.errors,
          contains(OperationalLotService.quoteNotApprovedError),
        );
        expect(await lotRepository.listAll(), isEmpty);
      }
    });

    test('gera número LOT-YYYY-NNNN sequencial e sem duplicação', () async {
      await seedFullQuote(
        quoteId: 'quote-1',
        withTeam: false,
        withVehicles: false,
      );
      await seedFullQuote(
        quoteId: 'quote-2',
        withTeam: false,
        withVehicles: false,
      );
      final service = buildService();

      final first = await service.createFromQuote(quoteId: 'quote-1');
      final second = await service.createFromQuote(quoteId: 'quote-2');

      expect(first.isSuccess, isTrue);
      expect(second.isSuccess, isTrue);
      expect(first.lot!.number, 'LOT-2026-0001');
      expect(second.lot!.number, 'LOT-2026-0002');
      expect(first.lot!.number, isNot(second.lot!.number));
    });

    test('lote começa em PLANNED', () async {
      await seedFullQuote();
      final result = await buildService().createFromQuote(quoteId: 'quote-1');

      expect(result.isSuccess, isTrue);
      expect(result.lot!.status, OperationalLotStatus.planned);
    });

    test('preserva snapshot de equipamentos', () async {
      await seedFullQuote();
      final result = await buildService().createFromQuote(quoteId: 'quote-1');

      final items = lotRepository.equipmentItemsOf(result.lot!.id);
      expect(items, hasLength(1));
      expect(items.single.equipmentId, 'eq-1');
      expect(items.single.equipmentName, 'Caixa de Som');
      expect(items.single.plannedQuantity, 4);
    });

    test('preserva snapshot de equipe (nome, função, diária)', () async {
      await seedFullQuote();
      final result = await buildService().createFromQuote(quoteId: 'quote-1');

      final members = lotRepository.teamMembersOf(result.lot!.id);
      expect(members, hasLength(1));
      expect(members.single.teamMemberId, 'member-1');
      expect(members.single.roleId, 'role-1');
      expect(members.single.name, 'João Souza');
      expect(members.single.roleName, 'Técnico de Áudio');
      expect(members.single.dailyRate, 40_000);
    });

    test('preserva avaliação profissional do colaborador', () async {
      await seedFullQuote();
      final result = await buildService().createFromQuote(quoteId: 'quote-1');

      final members = lotRepository.teamMembersOf(result.lot!.id);
      expect(members.single.professionalRating, 5);
    });

    test('vincula veículos corretamente com snapshots', () async {
      await seedFullQuote();
      final result = await buildService().createFromQuote(quoteId: 'quote-1');

      final vehicles = lotRepository.vehiclesOf(result.lot!.id);
      expect(vehicles, hasLength(1));
      expect(vehicles.single.vehicleId, 'veh-1');
      expect(vehicles.single.plate, 'ABC1D23');
      expect(vehicles.single.driverTeamMemberId, 'member-1');
      expect(vehicles.single.plannedDepartureAt, DateTime(2026, 3, 14, 8));
      expect(vehicles.single.plannedReturnAt, DateTime(2026, 3, 14, 23));
    });

    test('gera checklist híbrido a partir do perfil do orçamento', () async {
      await seedFullQuote();
      final result = await buildService().createFromQuote(quoteId: 'quote-1');

      final items = lotRepository.checklistItemsOf(result.lot!.id);
      final titles = items.map((item) => item.title).toList();
      expect(
        titles,
        containsAll([
          'Equipamentos separados e conferidos',
          'Equipe confirmada',
          'Veículo conferido para transporte',
          'Documentação do evento conferida',
          'Conferência final antes da saída',
        ]),
      );
      expect(
        items.map((item) => item.category).toSet(),
        contains(LotChecklistCategory.equipment),
      );
      expect(items.every((item) => item.id != 'generated-1'), isTrue);
    });

    test(
      'falha durante a criação provoca rollback (nenhum dado parcial)',
      () async {
        await seedFullQuote();
        final service = buildService();
        lotRepository.shouldFailOnNextOperation = true;

        final result = await service.createFromQuote(quoteId: 'quote-1');

        expect(result.status, OperationalLotCreationStatus.failure);
        expect(await lotRepository.listAll(), isEmpty);
        expect(await lotRepository.listByQuoteId('quote-1'), isEmpty);

        // A sequência não avança com a falha: o próximo lote recebe o 0001.
        final retry = await service.createFromQuote(quoteId: 'quote-1');
        expect(retry.isSuccess, isTrue);
        expect(retry.lot!.number, 'LOT-2026-0001');
      },
    );

    test('permite criar lote com data de evento no passado', () async {
      quoteRepository = FakeQuoteRepository(
        initialQuotes: [buildQuote(eventDate: DateTime(2020, 5, 1))],
      );
      await seedFullQuote(quoteId: 'quote-1');

      final result = await buildService().createFromQuote(quoteId: 'quote-1');

      expect(result.isSuccess, isTrue);
      expect(result.lot!.eventDate, DateTime(2020, 5, 1));
    });

    test('orçamento inexistente retorna quoteNotFound', () async {
      final result = await buildService().createFromQuote(quoteId: 'missing');

      expect(result.status, OperationalLotCreationStatus.quoteNotFound);
    });

    test(
      'orçamento com lote ativo existente retorna duplicateActiveLot',
      () async {
        await seedFullQuote();
        await buildService().createFromQuote(quoteId: 'quote-1');

        final result = await buildService().createFromQuote(quoteId: 'quote-1');

        expect(result.status, OperationalLotCreationStatus.duplicateActiveLot);
      },
    );

    test('orçamento com lote cancelado permite nova criação', () async {
      await seedFullQuote();
      final service = buildService();
      final first = await service.createFromQuote(quoteId: 'quote-1');
      await service.cancel(first.lot!.id);

      final result = await service.createFromQuote(quoteId: 'quote-1');

      expect(result.isSuccess, isTrue);
      expect(result.lot!.id, isNot(first.lot!.id));
    });

    test('responsável inexistente rejeita a criação', () async {
      await seedFullQuote();
      final result = await buildService().createFromQuote(
        quoteId: 'quote-1',
        responsibleTeamMemberId: 'missing-member',
      );

      expect(result.status, OperationalLotCreationStatus.validationFailed);
      expect(
        result.errors,
        contains(OperationalLotService.responsibleNotFoundError),
      );
    });

    test('responsável inativo rejeita a criação', () async {
      await seedFullQuote();
      await teamMemberRepository.update(
        (await teamMemberRepository.findById(
          'member-1',
        ))!.copyWith(status: TeamMemberStatus.inactive),
      );

      final result = await buildService().createFromQuote(
        quoteId: 'quote-1',
        responsibleTeamMemberId: 'member-1',
      );

      expect(result.status, OperationalLotCreationStatus.validationFailed);
      expect(
        result.errors,
        contains(OperationalLotValidator.responsibleNotActiveError),
      );
    });

    test('equipamento do orçamento sem cadastro rejeita a criação', () async {
      await seedFullQuote(withTeam: false, withVehicles: false);
      await quoteEquipmentRepository.insert(
        QuoteEquipment(
          id: 'qe-missing',
          quoteId: 'quote-1',
          equipmentId: 'eq-missing',
          quantity: 2,
          createdAt: earlier,
          updatedAt: earlier,
        ),
      );

      final result = await buildService().createFromQuote(quoteId: 'quote-1');

      expect(result.status, OperationalLotCreationStatus.validationFailed);
      expect(
        result.errors.join('\n'),
        contains(OperationalLotService.quoteEquipmentMissingError),
      );
      expect(await lotRepository.listAll(), isEmpty);
    });

    test('colaborador do orçamento sem cadastro rejeita a criação', () async {
      await seedFullQuote(withEquipment: false, withVehicles: false);
      await quoteTeamRepository.insert(
        QuoteTeamMember(
          id: 'qt-missing',
          quoteId: 'quote-1',
          teamMemberId: 'member-missing',
          roleId: 'role-1',
          dailyRate: 30_000,
          createdAt: earlier,
          updatedAt: earlier,
        ),
      );

      final result = await buildService().createFromQuote(quoteId: 'quote-1');

      expect(result.status, OperationalLotCreationStatus.validationFailed);
      expect(
        result.errors.join('\n'),
        contains(OperationalLotService.quoteTeamMemberMissingError),
      );
    });

    test('função do orçamento sem cadastro rejeita a criação', () async {
      await seedFullQuote(withEquipment: false, withVehicles: false);
      await teamMemberRepository.insert(
        TeamMember(
          id: 'member-2',
          name: 'Ana Lima',
          phone: '67999990001',
          roleId: 'role-missing',
          dailyRate: 30_000,
          status: TeamMemberStatus.active,
          createdAt: earlier,
          updatedAt: earlier,
        ),
      );
      await quoteTeamRepository.insert(
        QuoteTeamMember(
          id: 'qt-2',
          quoteId: 'quote-1',
          teamMemberId: 'member-2',
          roleId: 'role-missing',
          dailyRate: 30_000,
          createdAt: earlier,
          updatedAt: earlier,
        ),
      );

      final result = await buildService().createFromQuote(quoteId: 'quote-1');

      expect(result.status, OperationalLotCreationStatus.validationFailed);
      expect(
        result.errors.join('\n'),
        contains(OperationalLotService.quoteTeamRoleMissingError),
      );
    });

    test('veículo do orçamento sem cadastro rejeita a criação', () async {
      await seedFullQuote(withEquipment: false, withTeam: false);
      await quoteVehicleRepository.insert(
        QuoteVehicle(
          id: 'qv-missing',
          quoteId: 'quote-1',
          vehicleId: 'veh-missing',
          freightCostCents: 0,
          createdAt: earlier,
          updatedAt: earlier,
        ),
      );

      final result = await buildService().createFromQuote(quoteId: 'quote-1');

      expect(result.status, OperationalLotCreationStatus.validationFailed);
      expect(
        result.errors.join('\n'),
        contains(OperationalLotService.quoteVehicleMissingError),
      );
    });

    test(
      'orçamento sem equipamentos/equipe/veículos cria lote com checklist básico',
      () async {
        await seedFullQuote(
          withEquipment: false,
          withTeam: false,
          withVehicles: false,
        );
        final result = await buildService().createFromQuote(quoteId: 'quote-1');

        expect(result.isSuccess, isTrue);
        final items = lotRepository.checklistItemsOf(result.lot!.id);
        expect(
          items.map((item) => item.title).toList(),
          containsAll([
            'Documentação do evento conferida',
            'Conferência final antes da saída',
          ]),
        );
        expect(
          items.map((item) => item.title).toList(),
          isNot(contains('Equipamentos separados e conferidos')),
        );
      },
    );

    test('número usa o ano do evento; sem data usa o ano do relógio', () async {
      await seedFullQuote(
        quoteId: 'quote-1',
        withTeam: false,
        withVehicles: false,
      );
      final firstService = buildService();

      final withEventDate = await firstService.createFromQuote(
        quoteId: 'quote-1',
      );
      expect(withEventDate.lot!.number, 'LOT-2026-0001');

      quoteRepository = FakeQuoteRepository(
        initialQuotes: [buildQuote(id: 'quote-2', eventDate: null)],
      );
      await seedFullQuote(
        quoteId: 'quote-2',
        withTeam: false,
        withVehicles: false,
      );
      final secondService = buildService();
      final withoutDate = await secondService.createFromQuote(
        quoteId: 'quote-2',
      );
      expect(withoutDate.lot!.number, 'LOT-2026-0002');
    });

    test(
      'lote sem veículos permite responsável informado e é criado',
      () async {
        await seedFullQuote(withVehicles: false);
        final result = await buildService().createFromQuote(
          quoteId: 'quote-1',
          responsibleTeamMemberId: 'member-1',
        );

        expect(result.isSuccess, isTrue);
        expect(result.lot!.responsibleTeamMemberId, 'member-1');
      },
    );
  });

  group('transition', () {
    Future<String> seedLot({
      OperationalLotStatus status = OperationalLotStatus.planned,
      String quoteId = 'quote-1',
    }) async {
      await seedFullQuote(quoteId: quoteId);
      final created = await buildService().createFromQuote(quoteId: quoteId);
      var lot = created.lot!;
      if (status != OperationalLotStatus.planned) {
        final flow = OperationalLotStatus.values
            .where((value) => value != OperationalLotStatus.cancelled)
            .toList();
        final startIndex = flow.indexOf(OperationalLotStatus.planned);
        final targetIndex = flow.indexOf(status);
        for (var i = startIndex + 1; i <= targetIndex; i++) {
          final result = await buildService().transition(
            id: lot.id,
            to: flow[i],
          );
          expect(
            result.isSuccess,
            isTrue,
            reason: 'falha ao chegar em $status',
          );
          lot = result.lot!;
        }
      }
      return lot.id;
    }

    test('transição válida percorre o fluxo completo', () async {
      final id = await seedLot();

      final steps = [
        OperationalLotStatus.preparing,
        OperationalLotStatus.ready,
        OperationalLotStatus.inOperation,
        OperationalLotStatus.returning,
        OperationalLotStatus.review,
        OperationalLotStatus.finalized,
      ];

      var current = id;
      for (final step in steps) {
        final result = await buildService().transition(id: current, to: step);
        expect(
          result.isSuccess,
          isTrue,
          reason: 'transição para ${step.name} falhou',
        );
        expect(result.from, isNotNull);
        expect(result.to, step);
        current = result.lot!.id;
      }
    });

    test('transição inválida é rejeitada', () async {
      final id = await seedLot();

      final result = await buildService().transition(
        id: id,
        to: OperationalLotStatus.ready,
      );

      expect(result.status, OperationalLotTransitionStatus.invalidTransition);
      final persisted = await lotRepository.findById(id);
      expect(persisted!.status, OperationalLotStatus.planned);
    });

    test('planned → cancelled funciona', () async {
      final id = await seedLot();

      final result = await buildService().cancel(id);

      expect(result.isSuccess, isTrue);
      expect(result.to, OperationalLotStatus.cancelled);
      expect(result.lot!.cancelledAt, fixedNow);
      expect(result.lot!.status, OperationalLotStatus.cancelled);
    });

    test('preparing → cancelled funciona', () async {
      final id = await seedLot(status: OperationalLotStatus.preparing);

      final result = await buildService().cancel(id);

      expect(result.isSuccess, isTrue);
      expect(result.lot!.status, OperationalLotStatus.cancelled);
    });

    test('estados posteriores não podem ser cancelados', () async {
      const scenarios = {
        OperationalLotStatus.ready: 'quote-1',
        OperationalLotStatus.inOperation: 'quote-2',
        OperationalLotStatus.returning: 'quote-3',
        OperationalLotStatus.review: 'quote-4',
        OperationalLotStatus.finalized: 'quote-5',
      };
      for (final entry in scenarios.entries) {
        final id = await seedLot(status: entry.key, quoteId: entry.value);
        final result = await buildService().cancel(id);
        expect(
          result.status,
          OperationalLotTransitionStatus.invalidTransition,
          reason: 'cancelamento deveria falhar a partir de ${entry.key.name}',
        );
      }
    });

    test('lote inexistente retorna notFound', () async {
      final result = await buildService().transition(
        id: 'missing',
        to: OperationalLotStatus.preparing,
      );

      expect(result.status, OperationalLotTransitionStatus.notFound);
    });

    test('transição para o mesmo estado é rejeitada', () async {
      final id = await seedLot();

      final result = await buildService().transition(
        id: id,
        to: OperationalLotStatus.planned,
      );

      expect(result.status, OperationalLotTransitionStatus.invalidTransition);
    });

    test('lote finalizado rejeita qualquer transição', () async {
      final id = await seedLot(status: OperationalLotStatus.finalized);

      final result = await buildService().transition(
        id: id,
        to: OperationalLotStatus.planned,
      );

      expect(result.status, OperationalLotTransitionStatus.invalidTransition);
    });

    test('falha ao persistir a transição retorna failure', () async {
      final id = await seedLot();
      lotRepository.shouldFailOnNextOperation = true;

      final result = await buildService().transition(
        id: id,
        to: OperationalLotStatus.preparing,
      );

      expect(result.status, OperationalLotTransitionStatus.failure);
    });

    test('finalização marca finalizedAt', () async {
      final id = await seedLot(status: OperationalLotStatus.review);

      final result = await buildService().transition(
        id: id,
        to: OperationalLotStatus.finalized,
      );

      expect(result.isSuccess, isTrue);
      expect(result.lot!.finalizedAt, fixedNow);
    });
  });

  // CP-2/v35 — o lote congela a faixa do evento multi-dia na criação. Sem
  // isso a equipe de operação sairia para a rua com a duração errada.
  group('criação a partir de orçamento multi-dia', () {
    test('congela a data final quando o evento termina em outro dia', () async {
      await seedFullQuote(
        quote: buildQuote(
          eventDate: DateTime(2026, 11, 7),
          eventEndDate: DateTime(2026, 11, 8),
        ),
      );

      final result = await buildService().createFromQuote(
        quoteId: 'quote-1',
      );

      expect(result.isSuccess, isTrue);
      expect(result.lot!.eventDate, DateTime(2026, 11, 7));
      expect(result.lot!.eventEndDate, DateTime(2026, 11, 8));
    });

    test('mantém a data final nula em evento de um dia', () async {
      await seedFullQuote(
        quote: buildQuote(eventDate: DateTime(2026, 11, 7)),
      );

      final result = await buildService().createFromQuote(
        quoteId: 'quote-1',
      );

      expect(result.isSuccess, isTrue);
      expect(
        result.lot!.eventEndDate,
        isNull,
        reason:
            'sem endDate não gravamos nada: a coluna fica nula e o lote '
            'continua exibindo uma única data',
      );
    });

    test('persiste a faixa (round-trip pelo repositório)', () async {
      await seedFullQuote(
        quote: buildQuote(
          eventDate: DateTime(2026, 11, 7),
          eventEndDate: DateTime(2026, 11, 9),
        ),
      );

      final created = await buildService().createFromQuote(
        quoteId: 'quote-1',
      );
      final reloaded = await lotRepository.findById(created.lot!.id);

      expect(reloaded!.eventEndDate, DateTime(2026, 11, 9));
      expect(reloaded.eventDate, DateTime(2026, 11, 7));
    });
  });
}
