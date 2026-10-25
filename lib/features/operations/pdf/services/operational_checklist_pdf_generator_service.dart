import 'dart:typed_data';

import 'package:eventpro/features/contracts/pdf/theme/contract_pdf_font_loader.dart';
import 'package:eventpro/features/contracts/pdf/theme/contract_pdf_fonts.dart';
import 'package:eventpro/features/operations/data/repositories/lot_checklist_item_repository.dart';
import 'package:eventpro/features/operations/data/repositories/lot_equipment_item_repository.dart';
import 'package:eventpro/features/operations/data/repositories/lot_movement_repository.dart';
import 'package:eventpro/features/operations/data/repositories/lot_team_member_repository.dart';
import 'package:eventpro/features/operations/data/repositories/lot_vehicle_repository.dart';
import 'package:eventpro/features/operations/data/repositories/operational_lot_repository.dart';
import 'package:eventpro/features/operations/models/lot_checklist_category.dart';
import 'package:eventpro/features/operations/models/lot_checklist_item.dart';
import 'package:eventpro/features/operations/models/lot_equipment_item.dart';
import 'package:eventpro/features/operations/models/lot_movement.dart';
import 'package:eventpro/features/operations/models/lot_movement_kind.dart';
import 'package:eventpro/features/operations/models/lot_team_member.dart';
import 'package:eventpro/features/operations/models/lot_vehicle.dart';
import 'package:eventpro/features/operations/models/operational_lot.dart';
import 'package:eventpro/features/operations/models/operational_lot_progress.dart';
import 'package:eventpro/features/operations/models/operational_lot_status.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../models/operational_checklist_pdf_ready_data.dart';
import '../utils/operational_checklist_pdf_filename_builder.dart';
import 'operational_checklist_pdf_document_builder.dart';

/// Resultado da geração do PDF operacional do checklist.
class OperationalChecklistPdfGenerationResult {
  const OperationalChecklistPdfGenerationResult._({
    this.bytes,
    this.filename,
    this.errorMessage,
  });

  factory OperationalChecklistPdfGenerationResult.success(
    Uint8List bytes,
    String filename,
  ) {
    return OperationalChecklistPdfGenerationResult._(
      bytes: bytes,
      filename: filename,
    );
  }

  factory OperationalChecklistPdfGenerationResult.failure(String message) {
    return OperationalChecklistPdfGenerationResult._(errorMessage: message);
  }

  final Uint8List? bytes;
  final String? filename;
  final String? errorMessage;

  bool get isSuccess => bytes != null;
}

typedef OperationalChecklistPdfFontLoaderDelegate =
    Future<ContractPdfFonts> Function();

typedef OperationalChecklistPdfLogoLoaderDelegate =
    Future<Uint8List?> Function();

/// Gera o PDF operacional do checklist a partir dos DADOS REAIS do lote.
///
/// O PDF é uma fotografia do estado atual: lê somente (nunca grava) lotes,
/// equipamentos, checklist, equipe, veículos e movimentos. O progresso usa o
/// objeto derivado do domínio ([OperationalLotProgress]) — não é recalculado
/// na camada PDF.
class OperationalChecklistPdfGeneratorService {
  OperationalChecklistPdfGeneratorService({
    required OperationalLotRepository lotRepository,
    required LotEquipmentItemRepository equipmentItemRepository,
    required LotChecklistItemRepository checklistItemRepository,
    required LotTeamMemberRepository teamMemberRepository,
    required LotVehicleRepository vehicleRepository,
    required LotMovementRepository movementRepository,
    OperationalChecklistPdfFontLoaderDelegate? fontLoader,
    OperationalChecklistPdfLogoLoaderDelegate? logoLoader,
  }) : _lotRepository = lotRepository,
       _equipmentItemRepository = equipmentItemRepository,
       _checklistItemRepository = checklistItemRepository,
       _teamMemberRepository = teamMemberRepository,
       _vehicleRepository = vehicleRepository,
       _movementRepository = movementRepository,
       _fontLoader = fontLoader ?? _assetFontLoader,
       _logoLoader = logoLoader ?? _assetLogoLoader;

  final OperationalLotRepository _lotRepository;
  final LotEquipmentItemRepository _equipmentItemRepository;
  final LotChecklistItemRepository _checklistItemRepository;
  final LotTeamMemberRepository _teamMemberRepository;
  final LotVehicleRepository _vehicleRepository;
  final LotMovementRepository _movementRepository;
  final OperationalChecklistPdfFontLoaderDelegate _fontLoader;
  final OperationalChecklistPdfLogoLoaderDelegate _logoLoader;

  static Future<ContractPdfFonts> _assetFontLoader() =>
      ContractPdfFontLoader.loadFromAssets();

  static Future<Uint8List?> _assetLogoLoader() async {
    try {
      final bytes = await rootBundle.load(
        'assets/branding/opper_pro/opper_pro_wordmark.png',
      );
      return bytes.buffer.asUint8List();
    } catch (_) {
      return null;
    }
  }

  Future<OperationalChecklistPdfGenerationResult> generate(String lotId) async {
    try {
      final lot = await _lotRepository.findById(lotId);
      if (lot == null) {
        return OperationalChecklistPdfGenerationResult.failure(
          'Lote operacional não encontrado.',
        );
      }

      // Leituras em paralelo (somente leitura — o PDF nunca grava).
      final equipmentFuture = _equipmentItemRepository.listByLotId(lotId);
      final checklistFuture = _checklistItemRepository.listByLotId(lotId);
      final teamFuture = _teamMemberRepository.listByLotId(lotId);
      final vehiclesFuture = _vehicleRepository.listByLotId(lotId);
      final movementsFuture = _movementRepository.listByLotId(lotId);

      final equipment = await equipmentFuture;
      final checklist = await checklistFuture;
      final teamMembers = await teamFuture;
      final vehicles = await vehiclesFuture;
      final movements = await movementsFuture;

      final progress = OperationalLotProgress(
        equipmentTotal: equipment.length,
        equipmentSeparated: equipment
            .where((item) => item.isFullySeparated)
            .length,
        equipmentChecked: equipment.where((item) => item.isFullyChecked).length,
        equipmentReturned: equipment
            .where((item) => !item.hasReturnDiscrepancy)
            .length,
        checklistTotal: checklist.length,
        checklistDone: checklist.where((item) => item.isDone).length,
      );

      final data = OperationalChecklistPdfData(
        lotNumber: lot.number,
        statusLabel: lot.status.label,
        eventName: lot.eventName,
        clientName: lot.clientName,
        eventDate: lot.eventDate,
        eventEndDate: lot.eventEndDate,
        venueName: lot.venueName,
        responsibleName: _responsibleName(lot, teamMembers),
        lotNotes: lot.notes,
        progress: OperationalChecklistPdfProgress(
          equipmentSeparated: progress.equipmentSeparated,
          equipmentTotal: progress.equipmentTotal,
          teamCount: teamMembers.length,
          vehiclesCount: vehicles.length,
          checklistDone: progress.checklistDone,
          checklistTotal: progress.checklistTotal,
          overallPercent: progress.overallPercent,
        ),
        equipmentItems: [
          for (final item in equipment)
            OperationalChecklistPdfEquipmentItem(
              name: item.equipmentName,
              plannedQuantity: item.plannedQuantity,
              separatedQuantity: item.separatedQuantity,
              checkedQuantity: item.checkedQuantity,
              departureQuantity: item.departureQuantity,
              returnQuantity: item.returnQuantity,
            ),
        ],
        checklistGroups: _checklistGroups(checklist),
        pendingItems: _pendingItems(
          lot: lot,
          equipment: equipment,
          checklist: checklist,
          vehicles: vehicles,
          movements: movements,
        ),
        teamMembers: [
          for (final member in teamMembers)
            OperationalChecklistPdfTeamMember(
              name: member.name,
              roleName: member.roleName,
              dailyRateCents: member.dailyRate,
              professionalRating: member.professionalRating,
              isResponsible: member.isResponsible,
            ),
        ],
        vehicles: [
          for (final vehicle in vehicles)
            OperationalChecklistPdfVehicle(
              vehicleName: _vehicleName(vehicle.plate),
              plate: vehicle.plate,
              driverName: _memberName(teamMembers, vehicle.driverTeamMemberId),
              plannedDepartureAt: vehicle.plannedDepartureAt,
              plannedReturnAt: vehicle.plannedReturnAt,
            ),
        ],
        movements: [
          for (final movement in movements)
            OperationalChecklistPdfMovement(
              kindLabel: movement.kind.label,
              occurredAt: movement.occurredAt,
              vehiclePlate: _vehiclePlate(vehicles, movement.lotVehicleId),
              responsibleName: _memberName(
                teamMembers,
                movement.responsibleTeamMemberId,
              ),
              notes: movement.notes,
            ),
        ],
        eventProLogo: await _logoLoader(),
      );

      final fonts = await _fontLoader();
      final builder = OperationalChecklistPdfDocumentBuilder(
        fonts: fonts,
        data: data,
      );
      final bytes = await builder.save();
      return OperationalChecklistPdfGenerationResult.success(
        bytes,
        OperationalChecklistPdfFilenameBuilder.build(lot.number),
      );
    } catch (_) {
      return OperationalChecklistPdfGenerationResult.failure(
        'Não foi possível gerar o PDF do checklist.',
      );
    }
  }

  static List<OperationalChecklistPdfChecklistGroup> _checklistGroups(
    List<LotChecklistItem> checklist,
  ) {
    final groups = <OperationalChecklistPdfChecklistGroup>[];
    for (final item in checklist) {
      final label = item.category.label;
      var group = groups.isNotEmpty && groups.last.categoryLabel == label
          ? groups.last
          : null;
      if (group == null) {
        group = OperationalChecklistPdfChecklistGroup(
          categoryLabel: label,
          items: [],
        );
        groups.add(group);
      }
      group.items.add(
        OperationalChecklistPdfChecklistEntry(
          title: item.title,
          isDone: item.isDone,
        ),
      );
    }
    return groups;
  }

  static String? _responsibleName(
    OperationalLot lot,
    List<LotTeamMember> teamMembers,
  ) {
    if (lot.responsibleTeamMemberId != null) {
      final match = _memberName(teamMembers, lot.responsibleTeamMemberId);
      if (match != null) return match;
    }
    for (final member in teamMembers) {
      if (member.isResponsible) {
        return member.name;
      }
    }
    return null;
  }

  static String? _memberName(List<LotTeamMember> members, String? id) {
    if (id == null) return null;
    for (final member in members) {
      if (member.teamMemberId == id) {
        return member.name;
      }
    }
    return null;
  }

  static String _vehicleName(String plate) {
    // O snapshot do lote não possui nome do veículo — apresenta a placa.
    return 'Veículo $plate';
  }

  static String? _vehiclePlate(List<LotVehicle> vehicles, String? vehicleId) {
    if (vehicleId == null) return null;
    for (final vehicle in vehicles) {
      if (vehicle.id == vehicleId) {
        return vehicle.plate;
      }
    }
    return null;
  }

  static List<String> _pendingItems({
    required OperationalLot lot,
    required List<LotEquipmentItem> equipment,
    required List<LotChecklistItem> checklist,
    required List<LotVehicle> vehicles,
    required List<LotMovement> movements,
  }) {
    final pending = <String>[];

    for (final item in equipment) {
      if (!item.isFullySeparated) {
        pending.add(
          'Equipamento ${item.equipmentName} — separação pendente '
          '(${item.separatedQuantity}/${item.plannedQuantity})',
        );
      }
      if (!item.isFullyChecked) {
        pending.add(
          'Equipamento ${item.equipmentName} — conferência pendente '
          '(${item.checkedQuantity}/${item.plannedQuantity})',
        );
      }
    }

    for (final item in checklist) {
      if (!item.isDone) {
        pending.add('Checklist — ${item.title}');
      }
    }

    if (lot.status == OperationalLotStatus.ready ||
        lot.status == OperationalLotStatus.inOperation) {
      final departedVehicleIds = <String>{
        for (final movement in movements)
          if (movement.kind == LotMovementKind.departure &&
              movement.lotVehicleId != null)
            movement.lotVehicleId!,
      };
      for (final vehicle in vehicles) {
        if (!departedVehicleIds.contains(vehicle.id)) {
          pending.add('Veículo ${vehicle.plate} — saída não registrada');
        }
      }
    }

    return pending;
  }
}
