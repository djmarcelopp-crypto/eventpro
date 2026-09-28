import 'dart:io';

import 'package:eventpro/features/contracts/pdf/theme/contract_pdf_font_loader.dart';
import 'package:eventpro/features/contracts/pdf/theme/contract_pdf_fonts.dart';
import 'package:eventpro/features/operations/models/lot_checklist_category.dart';
import 'package:eventpro/features/operations/models/lot_checklist_item.dart';
import 'package:eventpro/features/operations/models/lot_equipment_item.dart';
import 'package:eventpro/features/operations/models/lot_movement.dart';
import 'package:eventpro/features/operations/models/lot_movement_kind.dart';
import 'package:eventpro/features/operations/models/lot_team_member.dart';
import 'package:eventpro/features/operations/models/lot_vehicle.dart';
import 'package:eventpro/features/operations/models/operational_lot.dart';
import 'package:eventpro/features/operations/models/operational_lot_status.dart';
import 'package:eventpro/features/operations/pdf/services/operational_checklist_pdf_generator_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fakes/fake_lot_checklist_item_repository.dart';
import '../fakes/fake_lot_equipment_item_repository.dart';
import '../fakes/fake_lot_movement_repository.dart';
import '../fakes/fake_lot_team_member_repository.dart';
import '../fakes/fake_lot_vehicle_repository.dart';
import '../fakes/fake_operational_lot_repository.dart';

/// Gera PDFs REAIS de evidência em `.tmp_ref/` para validação visual no Mac.
///
/// Não faz parte da suíte funcional: gera os mesmos documentos que o app
/// produziria, com fontes e logo reais, para inspeção do PO.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final now = DateTime(2026, 8, 20, 12);
  final outDir = Directory('.tmp_ref');

  setUp(() async {
    if (!await outDir.exists()) {
      await outDir.create(recursive: true);
    }
  });

  Future<ContractPdfFonts> loadFonts() {
    return ContractPdfFontLoader.loadFromProjectFiles(
      serifPath: 'assets/fonts/PlayfairDisplay.ttf',
      regularPath: 'assets/fonts/Inter-Regular.ttf',
      semiBoldPath: 'assets/fonts/Inter-SemiBold.ttf',
    );
  }

  OperationalChecklistPdfGeneratorService buildService({
    required FakeOperationalLotRepository lotRepository,
    required FakeLotEquipmentItemRepository equipmentRepository,
    required FakeLotChecklistItemRepository checklistRepository,
    required FakeLotTeamMemberRepository teamRepository,
    required FakeLotVehicleRepository vehicleRepository,
    required FakeLotMovementRepository movementRepository,
  }) {
    return OperationalChecklistPdfGeneratorService(
      lotRepository: lotRepository,
      equipmentItemRepository: equipmentRepository,
      checklistItemRepository: checklistRepository,
      teamMemberRepository: teamRepository,
      vehicleRepository: vehicleRepository,
      movementRepository: movementRepository,
      fontLoader: loadFonts,
      logoLoader: () async => null,
    );
  }

  test('gera PDF completo (real) de evidência', () async {
    final lot = OperationalLot(
      id: 'lot-1',
      quoteId: 'quote-1',
      number: 'LOT-2026-0001',
      status: OperationalLotStatus.preparing,
      eventName: 'Festa Corporativa Anual — Edição 2026',
      clientName: 'Marcelo PP Produções & Cia. Ltda',
      eventDate: DateTime(2026, 9, 20),
      venueName: 'Espaço Garden — Salão Principal',
      responsibleTeamMemberId: 'team-1',
      notes: 'Montagem a partir das 08:00. Som e iluminação no salão.',
      createdAt: now,
      updatedAt: now,
    );

    final service = buildService(
      lotRepository: FakeOperationalLotRepository(initialLots: [lot]),
      equipmentRepository: FakeLotEquipmentItemRepository(
        initialItems: [
          LotEquipmentItem(
            id: 'eq-1',
            lotId: 'lot-1',
            equipmentId: 'e-1',
            equipmentName: 'Midas M32',
            plannedQuantity: 2,
            separatedQuantity: 2,
            checkedQuantity: 1,
            departureQuantity: 1,
            returnQuantity: 0,
            createdAt: now,
            updatedAt: now,
          ),
          LotEquipmentItem(
            id: 'eq-2',
            lotId: 'lot-1',
            equipmentId: 'e-2',
            equipmentName: 'Caixa de som L-Acoustics K2',
            plannedQuantity: 6,
            separatedQuantity: 4,
            checkedQuantity: 2,
            departureQuantity: 0,
            returnQuantity: 0,
            createdAt: now,
            updatedAt: now,
          ),
          LotEquipmentItem(
            id: 'eq-3',
            lotId: 'lot-1',
            equipmentId: 'e-3',
            equipmentName: 'Microfone sem fio Shure ULXD',
            plannedQuantity: 8,
            separatedQuantity: 8,
            checkedQuantity: 8,
            departureQuantity: 4,
            returnQuantity: 0,
            createdAt: now,
            updatedAt: now,
          ),
        ],
      ),
      checklistRepository: FakeLotChecklistItemRepository(
        initialItems: [
          LotChecklistItem(
            id: 'cl-1',
            lotId: 'lot-1',
            title: 'Conferir cabos de energia elétrica',
            category: LotChecklistCategory.cables,
            sortOrder: 1,
            isDone: true,
            completedAt: now,
            createdAt: now,
          ),
          LotChecklistItem(
            id: 'cl-2',
            lotId: 'lot-1',
            title: 'Testar microfones sem fio',
            category: LotChecklistCategory.equipment,
            sortOrder: 2,
            isDone: false,
            createdAt: now,
          ),
          LotChecklistItem(
            id: 'cl-3',
            lotId: 'lot-1',
            title: 'Validar aterramento do gerador',
            category: LotChecklistCategory.structure,
            sortOrder: 3,
            isDone: false,
            createdAt: now,
          ),
          LotChecklistItem(
            id: 'cl-4',
            lotId: 'lot-1',
            title: 'Conferir documentação do evento',
            category: LotChecklistCategory.documentation,
            sortOrder: 4,
            isDone: true,
            completedAt: now,
            createdAt: now,
          ),
        ],
      ),
      teamRepository: FakeLotTeamMemberRepository(
        initialItems: [
          LotTeamMember(
            id: 'member-1',
            lotId: 'lot-1',
            teamMemberId: 'team-1',
            roleId: 'r-1',
            name: 'João Souza',
            roleName: 'Técnico de som',
            dailyRate: 35000,
            professionalRating: 4,
            isResponsible: true,
            createdAt: now,
          ),
          LotTeamMember(
            id: 'member-2',
            lotId: 'lot-1',
            teamMemberId: 'team-2',
            roleId: 'r-2',
            name: 'Maria Oliveira',
            roleName: 'Iluminadora',
            dailyRate: 32000,
            professionalRating: 5,
            isResponsible: false,
            createdAt: now,
          ),
          LotTeamMember(
            id: 'member-3',
            lotId: 'lot-1',
            teamMemberId: 'team-3',
            roleId: 'r-3',
            name: 'Pedro Santos',
            roleName: 'Motorista',
            dailyRate: 28000,
            professionalRating: 3,
            isResponsible: false,
            createdAt: now,
          ),
        ],
      ),
      vehicleRepository: FakeLotVehicleRepository(
        initialItems: [
          LotVehicle(
            id: 'vehicle-1',
            lotId: 'lot-1',
            vehicleId: 'veh-1',
            plate: 'ABC1D23',
            driverTeamMemberId: 'team-3',
            plannedDepartureAt: DateTime(2026, 9, 20, 14),
            plannedReturnAt: DateTime(2026, 9, 20, 23),
            createdAt: now,
            updatedAt: now,
          ),
          LotVehicle(
            id: 'vehicle-2',
            lotId: 'lot-1',
            vehicleId: 'veh-2',
            plate: 'XYZ9A87',
            driverTeamMemberId: null,
            plannedDepartureAt: DateTime(2026, 9, 20, 15),
            plannedReturnAt: DateTime(2026, 9, 20, 22),
            createdAt: now,
            updatedAt: now,
          ),
        ],
      ),
      movementRepository: FakeLotMovementRepository(
        initialItems: [
          LotMovement(
            id: 'mov-1',
            lotId: 'lot-1',
            kind: LotMovementKind.departure,
            occurredAt: DateTime(2026, 9, 20, 14, 30),
            lotVehicleId: 'vehicle-1',
            responsibleTeamMemberId: 'team-1',
            notes: 'Saída completa com checklist assinado.',
            createdAt: now,
          ),
        ],
      ),
    );

    final result = await service.generate('lot-1');
    expect(result.isSuccess, isTrue);

    final file = File('${outDir.path}/CHECKLIST_LOT-2026-0001.pdf');
    await file.writeAsBytes(result.bytes!, flush: true);
  });

  test(
    'gera PDF de evidência — lote vazio (sem equipamentos/checklist)',
    () async {
      final lot = OperationalLot(
        id: 'lot-2',
        quoteId: 'quote-2',
        number: 'LOT-2026-0002',
        status: OperationalLotStatus.planned,
        eventName: 'Reunião Executiva',
        clientName: 'Solução & Cia.',
        eventDate: DateTime(2026, 10, 5),
        venueName: null,
        responsibleTeamMemberId: null,
        createdAt: now,
        updatedAt: now,
      );

      final service = buildService(
        lotRepository: FakeOperationalLotRepository(initialLots: [lot]),
        equipmentRepository: FakeLotEquipmentItemRepository(),
        checklistRepository: FakeLotChecklistItemRepository(),
        teamRepository: FakeLotTeamMemberRepository(),
        vehicleRepository: FakeLotVehicleRepository(),
        movementRepository: FakeLotMovementRepository(),
      );

      final result = await service.generate('lot-2');
      expect(result.isSuccess, isTrue);

      final file = File('${outDir.path}/CHECKLIST_LOT-2026-0002_vazio.pdf');
      await file.writeAsBytes(result.bytes!, flush: true);
    },
  );

  test('gera PDF de evidência — lote grande com múltiplas páginas', () async {
    final lot = OperationalLot(
      id: 'lot-3',
      quoteId: 'quote-3',
      number: 'LOT-2026-0003',
      status: OperationalLotStatus.inOperation,
      eventName: 'Festival de Verão 2026',
      clientName: 'Festivais Brasil Produções',
      eventDate: DateTime(2026, 12, 12),
      venueName: 'Arena Parque Central',
      responsibleTeamMemberId: 'team-1',
      createdAt: now,
      updatedAt: now,
    );

    final equipment = <LotEquipmentItem>[
      for (var i = 0; i < 90; i++)
        LotEquipmentItem(
          id: 'eq-$i',
          lotId: 'lot-3',
          equipmentId: 'e-$i',
          equipmentName: 'Luminária de palco número $i',
          plannedQuantity: 2,
          separatedQuantity: i.isEven ? 2 : 1,
          checkedQuantity: i % 3 == 0 ? 2 : 0,
          departureQuantity: i % 4 == 0 ? 1 : 0,
          returnQuantity: 0,
          createdAt: now,
          updatedAt: now,
        ),
    ];
    final checklist = <LotChecklistItem>[
      for (var i = 0; i < 80; i++)
        LotChecklistItem(
          id: 'cl-$i',
          lotId: 'lot-3',
          title: 'Conferência técnica do item $i do festival',
          category: i.isEven
              ? LotChecklistCategory.equipment
              : LotChecklistCategory.cables,
          sortOrder: i,
          isDone: i % 5 != 0,
          completedAt: i % 5 != 0 ? now : null,
          createdAt: now,
        ),
    ];

    final service = buildService(
      lotRepository: FakeOperationalLotRepository(initialLots: [lot]),
      equipmentRepository: FakeLotEquipmentItemRepository(
        initialItems: equipment,
      ),
      checklistRepository: FakeLotChecklistItemRepository(
        initialItems: checklist,
      ),
      teamRepository: FakeLotTeamMemberRepository(),
      vehicleRepository: FakeLotVehicleRepository(),
      movementRepository: FakeLotMovementRepository(),
    );

    final result = await service.generate('lot-3');
    expect(result.isSuccess, isTrue);

    final file = File('${outDir.path}/CHECKLIST_LOT-2026-0003_multipagina.pdf');
    await file.writeAsBytes(result.bytes!, flush: true);
  });
}
