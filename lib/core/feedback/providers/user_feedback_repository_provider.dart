import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:eventpro/core/database/database_provider.dart';
import 'package:eventpro/core/feedback/data/repositories/drift_user_feedback_repository.dart';
import 'package:eventpro/core/feedback/data/repositories/user_feedback_repository.dart';

final userFeedbackRepositoryProvider = Provider<UserFeedbackRepository>((ref) {
  final database = ref.watch(appDatabaseProvider);
  return DriftUserFeedbackRepository(database);
});
