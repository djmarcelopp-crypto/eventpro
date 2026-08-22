import 'package:drift/drift.dart';
import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/core/database/converters/timestamp_converter.dart';
import 'package:eventpro/features/operations/models/lot_vehicle.dart';

abstract class LotVehicleMapper {
  static LotVehicle toDomain(LotVehicleRow row) {
    return LotVehicle(
      id: row.id,
      lotId: row.lotId,
      vehicleId: row.vehicleId,
      plate: row.plate,
      driverTeamMemberId: row.driverTeamMemberId,
      plannedDepartureAt: row.plannedDepartureAt == null
          ? null
          : TimestampConverter.fromUtcMillis(row.plannedDepartureAt!),
      plannedReturnAt: row.plannedReturnAt == null
          ? null
          : TimestampConverter.fromUtcMillis(row.plannedReturnAt!),
      notes: row.notes,
      createdAt: TimestampConverter.fromUtcMillis(row.createdAt),
      updatedAt: TimestampConverter.fromUtcMillis(row.updatedAt),
    );
  }

  static LotVehiclesCompanion toInsertCompanion(LotVehicle vehicle) {
    return LotVehiclesCompanion.insert(
      id: vehicle.id,
      lotId: vehicle.lotId,
      vehicleId: vehicle.vehicleId,
      plate: vehicle.plate,
      driverTeamMemberId: Value(vehicle.driverTeamMemberId),
      plannedDepartureAt: Value(
        vehicle.plannedDepartureAt == null
            ? null
            : TimestampConverter.toUtcMillis(vehicle.plannedDepartureAt!),
      ),
      plannedReturnAt: Value(
        vehicle.plannedReturnAt == null
            ? null
            : TimestampConverter.toUtcMillis(vehicle.plannedReturnAt!),
      ),
      notes: Value(vehicle.notes),
      createdAt: TimestampConverter.toUtcMillis(vehicle.createdAt),
      updatedAt: TimestampConverter.toUtcMillis(vehicle.updatedAt),
    );
  }

  static LotVehiclesCompanion toUpdateCompanion(LotVehicle vehicle) {
    return LotVehiclesCompanion(
      id: Value(vehicle.id),
      lotId: Value(vehicle.lotId),
      vehicleId: Value(vehicle.vehicleId),
      plate: Value(vehicle.plate),
      driverTeamMemberId: Value(vehicle.driverTeamMemberId),
      plannedDepartureAt: Value(
        vehicle.plannedDepartureAt == null
            ? null
            : TimestampConverter.toUtcMillis(vehicle.plannedDepartureAt!),
      ),
      plannedReturnAt: Value(
        vehicle.plannedReturnAt == null
            ? null
            : TimestampConverter.toUtcMillis(vehicle.plannedReturnAt!),
      ),
      notes: Value(vehicle.notes),
      createdAt: Value(TimestampConverter.toUtcMillis(vehicle.createdAt)),
      updatedAt: Value(TimestampConverter.toUtcMillis(vehicle.updatedAt)),
    );
  }
}
