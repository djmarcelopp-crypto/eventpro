import 'package:drift/drift.dart';
import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/core/database/converters/timestamp_converter.dart';
import 'package:eventpro/features/operations/models/lot_movement.dart';
import 'package:eventpro/features/operations/models/lot_movement_kind.dart';

abstract class LotMovementMapper {
  static LotMovement toDomain(LotMovementRow row) {
    return LotMovement(
      id: row.id,
      lotId: row.lotId,
      lotVehicleId: row.lotVehicleId,
      kind: LotMovementKind.values.byName(row.kind),
      occurredAt: TimestampConverter.fromUtcMillis(row.occurredAt),
      responsibleTeamMemberId: row.responsibleTeamMemberId,
      notes: row.notes,
      createdAt: TimestampConverter.fromUtcMillis(row.createdAt),
    );
  }

  static LotMovementsCompanion toInsertCompanion(LotMovement movement) {
    return LotMovementsCompanion.insert(
      id: movement.id,
      lotId: movement.lotId,
      lotVehicleId: Value(movement.lotVehicleId),
      kind: movement.kind.name,
      occurredAt: TimestampConverter.toUtcMillis(movement.occurredAt),
      responsibleTeamMemberId: Value(movement.responsibleTeamMemberId),
      notes: Value(movement.notes),
      createdAt: TimestampConverter.toUtcMillis(movement.createdAt),
    );
  }
}
