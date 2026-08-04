import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../data/repositories/user_feedback_repository.dart';
import '../models/user_feedback.dart';
import 'user_feedback_repository_provider.dart';

class UserFeedbacksNotifier extends AsyncNotifier<List<UserFeedback>> {
  static const _uuid = Uuid();

  UserFeedbackRepository get _repository =>
      ref.read(userFeedbackRepositoryProvider);

  List<UserFeedback> get _current => state.value ?? const [];

  @override
  Future<List<UserFeedback>> build() {
    return _repository.listNewestFirst();
  }

  Future<bool> add({
    required String contextKey,
    required UserFeedbackReaction reaction,
    String? comment,
  }) async {
    final trimmedComment = comment?.trim();
    final feedback = UserFeedback(
      id: _uuid.v7(),
      contextKey: contextKey,
      reaction: reaction,
      comment: (trimmedComment == null || trimmedComment.isEmpty)
          ? null
          : trimmedComment,
      createdAt: DateTime.now(),
    );

    try {
      await _repository.insert(feedback);
      final updated = await _repository.listNewestFirst();
      state = AsyncValue.data(updated);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> remove(String id) async {
    try {
      final removed = await _repository.delete(id);
      if (!removed) {
        return false;
      }
      state = AsyncValue.data([
        for (final item in _current)
          if (item.id != id) item,
      ]);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> clear() async {
    final all = List.of(_current);
    for (final feedback in all) {
      await remove(feedback.id);
    }
  }
}

final userFeedbacksProvider =
    AsyncNotifierProvider<UserFeedbacksNotifier, List<UserFeedback>>(
      UserFeedbacksNotifier.new,
    );
