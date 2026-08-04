import 'package:eventpro/core/feedback/models/user_feedback.dart';

abstract class UserFeedbackRepository {
  Future<List<UserFeedback>> listNewestFirst();

  Future<List<UserFeedback>> listByContext(String contextKey);

  Future<UserFeedback?> findById(String id);

  Future<void> insert(UserFeedback feedback);

  Future<bool> delete(String id);
}
