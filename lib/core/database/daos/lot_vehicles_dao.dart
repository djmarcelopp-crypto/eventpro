part of '../app_database.dart';

@DriftAccessor(tables: [LotVehicles])
class LotVehiclesDao extends DatabaseAccessor<AppDatabase>
    with _$LotVehiclesDaoMixin {
  LotVehiclesDao(super.db);

  Future<List<LotVehicleRow>> getAllByLotId(String lotId) {
    return (select(lotVehicles)
          ..where((row) => row.lotId.equals(lotId))
          ..orderBy([(row) => OrderingTerm.asc(row.createdAt)]))
        .get();
  }

  Future<LotVehicleRow?> getById(String id) {
    return (select(
      lotVehicles,
    )..where((row) => row.id.equals(id))).getSingleOrNull();
  }

  Future<void> insertRow(LotVehiclesCompanion row) {
    return into(lotVehicles).insert(row);
  }

  Future<bool> updateRow(LotVehiclesCompanion row) {
    return update(lotVehicles).replace(row);
  }

  Future<bool> deleteById(String id) {
    return (delete(
      lotVehicles,
    )..where((row) => row.id.equals(id))).go().then((rows) => rows > 0);
  }
}
