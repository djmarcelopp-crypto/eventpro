part of '../app_database.dart';

@DriftAccessor(tables: [UserFeedbacks])
class UserFeedbacksDao extends DatabaseAccessor<AppDatabase>
    with _$UserFeedbacksDaoMixin {
  UserFeedbacksDao(super.db);

  Future<List<UserFeedbackRow>> getAllNewestFirst() {
    return (select(userFeedbacks)..orderBy([
          (row) => OrderingTerm.desc(row.createdAt),
        ]))
        .get();
  }

  Future<List<UserFeedbackRow>> getByContextNewestFirst(String contextKey) {
    return (select(userFeedbacks)
      ..where((row) => row.contextKey.equals(contextKey))
      ..orderBy([(row) => OrderingTerm.desc(row.createdAt)]))
        .get();
  }

  Future<UserFeedbackRow?> getById(String id) {
    return (select(
      userFeedbacks,
    )..where((row) => row.id.equals(id))).getSingleOrNull();
  }

  Future<void> insertRow(UserFeedbacksCompanion row) {
    return into(userFeedbacks).insert(row);
  }

  Future<bool> deleteById(String id) {
    return (delete(
      userFeedbacks,
    )..where((row) => row.id.equals(id))).go().then((rows) => rows > 0);
  }
}
