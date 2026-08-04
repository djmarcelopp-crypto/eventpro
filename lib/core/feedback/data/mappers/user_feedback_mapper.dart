import 'package:drift/drift.dart';
import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/core/database/converters/timestamp_converter.dart';
import 'package:eventpro/core/feedback/models/user_feedback.dart';

abstract class UserFeedbackMapper {
  static UserFeedback toDomain(UserFeedbackRow row) {
    return UserFeedback(
      id: row.id,
      contextKey: row.contextKey,
      reaction: UserFeedbackReaction.fromStorage(row.reaction),
      comment: row.comment,
      createdAt: TimestampConverter.fromUtcMillis(row.createdAt),
    );
  }

  static UserFeedbacksCompanion toCompanion(UserFeedback feedback) {
    return UserFeedbacksCompanion.insert(
      id: feedback.id,
      contextKey: feedback.contextKey,
      reaction: feedback.reaction.storageValue,
      comment: Value(feedback.comment),
      createdAt: TimestampConverter.toUtcMillis(feedback.createdAt),
    );
  }
}
