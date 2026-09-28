import 'package:drift/drift.dart';
import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/core/database/converters/timestamp_converter.dart';
import 'package:eventpro/features/operations/models/lot_checkpoint.dart';
import 'package:eventpro/features/operations/models/lot_checkpoint_status.dart';
import 'package:eventpro/features/operations/models/lot_checkpoint_type.dart';

abstract class LotCheckpointMapper {
  static LotCheckpoint toDomain(LotCheckpointRow row) {
    return LotCheckpoint(
      id: row.id,
      lotId: row.lotId,
      type: LotCheckpointType.values.byName(row.type),
      status: LotCheckpointStatus.values.byName(row.status),
      occurredAt: TimestampConverter.fromUtcMillis(row.occurredAt),
      responsibleTeamMemberId: row.responsibleTeamMemberId,
      observation: row.observation,
      quantityChecked: row.quantityChecked,
      createdAt: TimestampConverter.fromUtcMillis(row.createdAt),
    );
  }

  static LotCheckpointsCompanion toInsertCompanion(LotCheckpoint checkpoint) {
    return LotCheckpointsCompanion.insert(
      id: checkpoint.id,
      lotId: checkpoint.lotId,
      type: checkpoint.type.name,
      status: checkpoint.status.name,
      occurredAt: TimestampConverter.toUtcMillis(checkpoint.occurredAt),
      responsibleTeamMemberId: Value(checkpoint.responsibleTeamMemberId),
      observation: Value(checkpoint.observation),
      quantityChecked: Value(checkpoint.quantityChecked),
      createdAt: TimestampConverter.toUtcMillis(checkpoint.createdAt),
    );
  }
}
