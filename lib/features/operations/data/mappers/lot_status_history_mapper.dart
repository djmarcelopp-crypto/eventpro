import 'package:drift/drift.dart';
import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/core/database/converters/timestamp_converter.dart';
import 'package:eventpro/features/operations/models/lot_status_history_entry.dart';
import 'package:eventpro/features/operations/models/operational_lot_status.dart';

abstract class LotStatusHistoryMapper {
  static LotStatusHistoryEntry toDomain(LotStatusHistoryRow row) {
    return LotStatusHistoryEntry(
      id: row.id,
      lotId: row.lotId,
      fromStatus: OperationalLotStatus.values.byName(row.fromStatus),
      toStatus: OperationalLotStatus.values.byName(row.toStatus),
      changedAt: TimestampConverter.fromUtcMillis(row.changedAt),
      responsibleTeamMemberId: row.responsibleTeamMemberId,
      observation: row.observation,
      createdAt: TimestampConverter.fromUtcMillis(row.createdAt),
    );
  }

  static LotStatusHistoryCompanion toInsertCompanion(
    LotStatusHistoryEntry entry,
  ) {
    return LotStatusHistoryCompanion.insert(
      id: entry.id,
      lotId: entry.lotId,
      fromStatus: entry.fromStatus.name,
      toStatus: entry.toStatus.name,
      changedAt: TimestampConverter.toUtcMillis(entry.changedAt),
      responsibleTeamMemberId: Value(entry.responsibleTeamMemberId),
      observation: Value(entry.observation),
      createdAt: TimestampConverter.toUtcMillis(entry.createdAt),
    );
  }
}
