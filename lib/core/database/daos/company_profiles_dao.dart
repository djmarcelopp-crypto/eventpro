part of '../app_database.dart';

@DriftAccessor(tables: [CompanyProfiles])
class CompanyProfilesDao extends DatabaseAccessor<AppDatabase>
    with _$CompanyProfilesDaoMixin {
  CompanyProfilesDao(super.db);

  Future<CompanyProfileRow?> getSingleton() {
    return (select(
      companyProfiles,
    )..where((row) => row.id.equals('default'))).getSingleOrNull();
  }

    Future<void> upsertRow(CompanyProfilesCompanion row) {
      return into(companyProfiles).insertOnConflictUpdate(row);
    }

    /// Removes the singleton profile. Used only by the demo seeder to undo a
    /// profile it created itself (never invoked on a user-configured profile).
    Future<void> deleteSingleton() {
      return (delete(
        companyProfiles,
      )..where((row) => row.id.equals('default'))).go();
    }
  }
