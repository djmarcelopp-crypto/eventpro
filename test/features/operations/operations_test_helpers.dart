import 'package:eventpro/features/operations/models/lot_checklist_category.dart';
import 'package:eventpro/features/operations/models/lot_checklist_item.dart';
import 'package:eventpro/features/operations/models/lot_equipment_item.dart';
import 'package:eventpro/features/operations/models/lot_movement.dart';
import 'package:eventpro/features/operations/models/lot_movement_kind.dart';
import 'package:eventpro/features/operations/models/lot_status_history_entry.dart';
import 'package:eventpro/features/operations/models/lot_team_member.dart';
import 'package:eventpro/features/operations/models/lot_vehicle.dart';
import 'package:eventpro/features/operations/models/operational_lot.dart';
import 'package:eventpro/features/operations/models/operational_lot_status.dart';

final _baseCreatedAt = DateTime.utc(2026, 1, 1, 12, 0, 0);

OperationalLot buildOperationalLot({
  String id = 'lot-1',
  String quoteId = 'quote-1',
  String number = 'LOT-2026-0001',
  OperationalLotStatus status = OperationalLotStatus.planned,
  String? eventName = 'Casamento Ana & João',
  String? clientName = 'Ana Silva',
  DateTime? eventDate,
  DateTime? eventEndDate,
  String? venueName = 'Espaço Villa',
  String? responsibleTeamMemberId = 'tm-1',
  String? notes,
  DateTime? createdAt,
  DateTime? updatedAt,
  DateTime? finalizedAt,
  DateTime? cancelledAt,
}) {
  return OperationalLot(
    id: id,
    quoteId: quoteId,
    number: number,
    status: status,
    eventName: eventName,
    clientName: clientName,
    eventDate: eventDate ?? DateTime.utc(2026, 3, 14),
    eventEndDate: eventEndDate,
    venueName: venueName,
    responsibleTeamMemberId: responsibleTeamMemberId,
    notes: notes,
    createdAt: createdAt ?? _baseCreatedAt,
    updatedAt: updatedAt ?? _baseCreatedAt,
    finalizedAt: finalizedAt,
    cancelledAt: cancelledAt,
  );
}

LotEquipmentItem buildLotEquipmentItem({
  String id = 'lei-1',
  String lotId = 'lot-1',
  String equipmentId = 'eq-1',
  String equipmentName = 'Caixa de Som',
  int plannedQuantity = 10,
  int separatedQuantity = 0,
  int checkedQuantity = 0,
  int departureQuantity = 0,
  int returnQuantity = 0,
  String? observation,
  DateTime? createdAt,
  DateTime? updatedAt,
}) {
  return LotEquipmentItem(
    id: id,
    lotId: lotId,
    equipmentId: equipmentId,
    equipmentName: equipmentName,
    plannedQuantity: plannedQuantity,
    separatedQuantity: separatedQuantity,
    checkedQuantity: checkedQuantity,
    departureQuantity: departureQuantity,
    returnQuantity: returnQuantity,
    observation: observation,
    createdAt: createdAt ?? _baseCreatedAt,
    updatedAt: updatedAt ?? _baseCreatedAt,
  );
}

LotTeamMember buildLotTeamMember({
  String id = 'ltm-1',
  String lotId = 'lot-1',
  String teamMemberId = 'tm-1',
  String roleId = 'role-1',
  String name = 'João Souza',
  String roleName = 'Técnico de Áudio',
  int dailyRate = 45000,
  int? professionalRating = 5,
  bool isResponsible = false,
  DateTime? createdAt,
}) {
  return LotTeamMember(
    id: id,
    lotId: lotId,
    teamMemberId: teamMemberId,
    roleId: roleId,
    name: name,
    roleName: roleName,
    dailyRate: dailyRate,
    professionalRating: professionalRating,
    isResponsible: isResponsible,
    createdAt: createdAt ?? _baseCreatedAt,
  );
}

LotVehicle buildLotVehicle({
  String id = 'lv-1',
  String lotId = 'lot-1',
  String vehicleId = 'veh-1',
  String plate = 'ABC1D23',
  String? driverTeamMemberId = 'tm-2',
  DateTime? plannedDepartureAt,
  DateTime? plannedReturnAt,
  String? notes,
  DateTime? createdAt,
  DateTime? updatedAt,
}) {
  return LotVehicle(
    id: id,
    lotId: lotId,
    vehicleId: vehicleId,
    plate: plate,
    driverTeamMemberId: driverTeamMemberId,
    plannedDepartureAt: plannedDepartureAt ?? DateTime.utc(2026, 3, 14, 8, 0),
    plannedReturnAt: plannedReturnAt ?? DateTime.utc(2026, 3, 14, 23, 0),
    notes: notes,
    createdAt: createdAt ?? _baseCreatedAt,
    updatedAt: updatedAt ?? _baseCreatedAt,
  );
}

LotChecklistItem buildLotChecklistItem({
  String id = 'lci-1',
  String lotId = 'lot-1',
  String title = 'Documentação do evento conferida',
  LotChecklistCategory category = LotChecklistCategory.documentation,
  int sortOrder = 1,
  bool isDone = false,
  DateTime? completedAt,
  DateTime? createdAt,
}) {
  return LotChecklistItem(
    id: id,
    lotId: lotId,
    title: title,
    category: category,
    sortOrder: sortOrder,
    isDone: isDone,
    completedAt: completedAt,
    createdAt: createdAt ?? _baseCreatedAt,
  );
}

LotMovement buildLotMovement({
  String id = 'lm-1',
  String lotId = 'lot-1',
  String? lotVehicleId = 'lv-1',
  LotMovementKind kind = LotMovementKind.departure,
  DateTime? occurredAt,
  String? responsibleTeamMemberId = 'tm-1',
  String? notes,
  DateTime? createdAt,
}) {
  return LotMovement(
    id: id,
    lotId: lotId,
    lotVehicleId: lotVehicleId,
    kind: kind,
    occurredAt: occurredAt ?? DateTime.utc(2026, 3, 14, 8, 0),
    responsibleTeamMemberId: responsibleTeamMemberId,
    notes: notes,
    createdAt: createdAt ?? _baseCreatedAt,
  );
}

LotStatusHistoryEntry buildLotStatusHistoryEntry({
  String id = 'lsh-1',
  String lotId = 'lot-1',
  OperationalLotStatus fromStatus = OperationalLotStatus.planned,
  OperationalLotStatus toStatus = OperationalLotStatus.preparing,
  DateTime? changedAt,
  String? responsibleTeamMemberId = 'tm-1',
  String? observation,
  DateTime? createdAt,
}) {
  final at = changedAt ?? _baseCreatedAt;
  return LotStatusHistoryEntry(
    id: id,
    lotId: lotId,
    fromStatus: fromStatus,
    toStatus: toStatus,
    changedAt: at,
    responsibleTeamMemberId: responsibleTeamMemberId,
    observation: observation,
    createdAt: createdAt ?? at,
  );
}
