part of '../app_database.dart';

@DriftAccessor(tables: [LotTeamMembers])
class LotTeamMembersDao extends DatabaseAccessor<AppDatabase>
    with _$LotTeamMembersDaoMixin {
  LotTeamMembersDao(super.db);

  Future<List<LotTeamMemberRow>> getAllByLotId(String lotId) {
    return (select(lotTeamMembers)
          ..where((row) => row.lotId.equals(lotId))
          ..orderBy([(row) => OrderingTerm.asc(row.createdAt)]))
        .get();
  }

  Future<LotTeamMemberRow?> getById(String id) {
    return (select(
      lotTeamMembers,
    )..where((row) => row.id.equals(id))).getSingleOrNull();
  }

  Future<void> insertRow(LotTeamMembersCompanion row) {
    return into(lotTeamMembers).insert(row);
  }

  Future<bool> deleteById(String id) {
    return (delete(
      lotTeamMembers,
    )..where((row) => row.id.equals(id))).go().then((rows) => rows > 0);
  }
}
