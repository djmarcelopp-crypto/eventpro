import 'package:drift/drift.dart';
import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/core/database/converters/timestamp_converter.dart';
import 'package:eventpro/features/operations/models/operational_lot.dart';
import 'package:eventpro/features/operations/models/operational_lot_status.dart';

abstract class OperationalLotMapper {
  static OperationalLot toDomain(OperationalLotRow row) {
    return OperationalLot(
      id: row.id,
      quoteId: row.quoteId,
      number: row.number,
      status: OperationalLotStatus.values.byName(row.status),
      eventName: row.eventName,
      clientName: row.clientName,
      eventDate: row.eventDate == null
          ? null
          : TimestampConverter.fromUtcMillis(row.eventDate!),
      eventEndDate: row.eventEndDate == null
          ? null
          : TimestampConverter.fromUtcMillis(row.eventEndDate!),
      venueName: row.venueName,
      responsibleTeamMemberId: row.responsibleTeamMemberId,
      notes: row.notes,
      createdAt: TimestampConverter.fromUtcMillis(row.createdAt),
      updatedAt: TimestampConverter.fromUtcMillis(row.updatedAt),
      finalizedAt: row.finalizedAt == null
          ? null
          : TimestampConverter.fromUtcMillis(row.finalizedAt!),
      cancelledAt: row.cancelledAt == null
          ? null
          : TimestampConverter.fromUtcMillis(row.cancelledAt!),
    );
  }

  static OperationalLotsCompanion toInsertCompanion(OperationalLot lot) {
    return OperationalLotsCompanion.insert(
      id: lot.id,
      quoteId: lot.quoteId,
      number: lot.number,
      status: lot.status.name,
      eventName: Value(lot.eventName),
      clientName: Value(lot.clientName),
      eventDate: Value(
        lot.eventDate == null
            ? null
            : TimestampConverter.toUtcMillis(lot.eventDate!),
      ),
      eventEndDate: Value(
        lot.eventEndDate == null
            ? null
            : TimestampConverter.toUtcMillis(lot.eventEndDate!),
      ),
      venueName: Value(lot.venueName),
      responsibleTeamMemberId: Value(lot.responsibleTeamMemberId),
      notes: Value(lot.notes),
      createdAt: TimestampConverter.toUtcMillis(lot.createdAt),
      updatedAt: TimestampConverter.toUtcMillis(lot.updatedAt),
      finalizedAt: Value(
        lot.finalizedAt == null
            ? null
            : TimestampConverter.toUtcMillis(lot.finalizedAt!),
      ),
      cancelledAt: Value(
        lot.cancelledAt == null
            ? null
            : TimestampConverter.toUtcMillis(lot.cancelledAt!),
      ),
    );
  }

  static OperationalLotsCompanion toUpdateCompanion(OperationalLot lot) {
    return OperationalLotsCompanion(
      id: Value(lot.id),
      quoteId: Value(lot.quoteId),
      number: Value(lot.number),
      status: Value(lot.status.name),
      eventName: Value(lot.eventName),
      clientName: Value(lot.clientName),
      eventDate: Value(
        lot.eventDate == null
            ? null
            : TimestampConverter.toUtcMillis(lot.eventDate!),
      ),
      eventEndDate: Value(
        lot.eventEndDate == null
            ? null
            : TimestampConverter.toUtcMillis(lot.eventEndDate!),
      ),
      venueName: Value(lot.venueName),
      responsibleTeamMemberId: Value(lot.responsibleTeamMemberId),
      notes: Value(lot.notes),
      createdAt: Value(TimestampConverter.toUtcMillis(lot.createdAt)),
      updatedAt: Value(TimestampConverter.toUtcMillis(lot.updatedAt)),
      finalizedAt: Value(
        lot.finalizedAt == null
            ? null
            : TimestampConverter.toUtcMillis(lot.finalizedAt!),
      ),
      cancelledAt: Value(
        lot.cancelledAt == null
            ? null
            : TimestampConverter.toUtcMillis(lot.cancelledAt!),
      ),
    );
  }
}
