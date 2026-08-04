import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/core/feedback/data/mappers/user_feedback_mapper.dart';
import 'package:eventpro/core/feedback/data/repositories/user_feedback_repository.dart';
import 'package:eventpro/core/feedback/models/user_feedback.dart';

class DriftUserFeedbackRepository implements UserFeedbackRepository {
  DriftUserFeedbackRepository(this._database);

  final AppDatabase _database;

  @override
  Future<List<UserFeedback>> listNewestFirst() async {
    final rows = await _database.userFeedbacksDao.getAllNewestFirst();
    return rows.map(UserFeedbackMapper.toDomain).toList(growable: false);
  }

  @override
  Future<List<UserFeedback>> listByContext(String contextKey) async {
    final rows = await _database.userFeedbacksDao.getByContextNewestFirst(
      contextKey,
    );
    return rows.map(UserFeedbackMapper.toDomain).toList(growable: false);
  }

  @override
  Future<UserFeedback?> findById(String id) async {
    final row = await _database.userFeedbacksDao.getById(id);
    if (row == null) {
      return null;
    }
    return UserFeedbackMapper.toDomain(row);
  }

  @override
  Future<void> insert(UserFeedback feedback) async {
    await _database.userFeedbacksDao.insertRow(
      UserFeedbackMapper.toCompanion(feedback),
    );
  }

  @override
  Future<bool> delete(String id) async {
    return _database.userFeedbacksDao.deleteById(id);
  }
}
