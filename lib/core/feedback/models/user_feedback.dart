/// User reaction collected from the UI about a given context (LOTE 6).
enum UserFeedbackReaction {
  positive,
  negative;

  /// Serialized value persisted in the database.
  String get storageValue => name;

  static UserFeedbackReaction fromStorage(String value) {
    return UserFeedbackReaction.values.firstWhere(
      (reaction) => reaction.name == value,
      orElse: () => UserFeedbackReaction.positive,
    );
  }
}

class UserFeedback {
  const UserFeedback({
    required this.id,
    required this.contextKey,
    required this.reaction,
    required this.createdAt,
    this.comment,
  });

  final String id;
  final String contextKey;
  final UserFeedbackReaction reaction;
  final String? comment;
  final DateTime createdAt;

  UserFeedback copyWith({
    String? id,
    String? contextKey,
    UserFeedbackReaction? reaction,
    String? comment,
    DateTime? createdAt,
    bool clearComment = false,
  }) {
    return UserFeedback(
      id: id ?? this.id,
      contextKey: contextKey ?? this.contextKey,
      reaction: reaction ?? this.reaction,
      comment: clearComment ? null : (comment ?? this.comment),
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
