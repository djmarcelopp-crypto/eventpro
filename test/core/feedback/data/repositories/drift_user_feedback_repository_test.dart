import 'dart:io';

import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/core/feedback/context_keys.dart';
import 'package:eventpro/core/feedback/data/repositories/drift_user_feedback_repository.dart';
import 'package:eventpro/core/feedback/models/user_feedback.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('DriftUserFeedbackRepository', () {
    late Directory tempDir;
    late File dbFile;
    late AppDatabase database;
    late DriftUserFeedbackRepository repository;

    UserFeedback buildFeedback({
      required String id,
      String contextKey = UserFeedbackContextKeys.quotesSearch,
      UserFeedbackReaction reaction = UserFeedbackReaction.positive,
      String? comment,
      DateTime? createdAt,
    }) {
      return UserFeedback(
        id: id,
        contextKey: contextKey,
        reaction: reaction,
        comment: comment,
        createdAt: createdAt ?? DateTime(2026, 8, 3, 10, 0),
      );
    }

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp(
        'user_feedback_repo_test_',
      );
      dbFile = File('${tempDir.path}/eventpro.sqlite');
      database = AppDatabase.forTesting(dbFile);
      repository = DriftUserFeedbackRepository(database);
    });

    tearDown(() async {
      await database.close();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('inserts, lists newest first and finds by id', () async {
      final older = buildFeedback(
        id: 'fb-older',
        createdAt: DateTime(2026, 8, 3, 8, 0),
      );
      final newer = buildFeedback(
        id: 'fb-newer',
        createdAt: DateTime(2026, 8, 3, 11, 0),
        reaction: UserFeedbackReaction.negative,
        comment: 'Queria filtrar também por data.',
      );

      await repository.insert(older);
      await repository.insert(newer);

      final listed = await repository.listNewestFirst();
      expect(listed.map((f) => f.id).toList(), ['fb-newer', 'fb-older']);
      expect(listed.first.reaction, UserFeedbackReaction.negative);
      expect(listed.first.comment, 'Queria filtrar também por data.');

      final loaded = await repository.findById('fb-older');
      expect(loaded?.reaction, UserFeedbackReaction.positive);
    });

    test('filters by context key', () async {
      await repository.insert(
        buildFeedback(
          id: 'fb-busca',
          contextKey: UserFeedbackContextKeys.quotesSearch,
        ),
      );
      await repository.insert(
        buildFeedback(
          id: 'fb-outro',
          contextKey: 'outra_feature',
          createdAt: DateTime(2026, 8, 3, 12, 0),
        ),
      );

      final busca = await repository.listByContext(
        UserFeedbackContextKeys.quotesSearch,
      );
      expect(busca, hasLength(1));
      expect(busca.single.id, 'fb-busca');
    });

    test('delete returns false when the feedback does not exist', () async {
      expect(await repository.delete('missing'), isFalse);
    });

    test('delete removes the feedback and returns true', () async {
      await repository.insert(buildFeedback(id: 'fb-to-delete'));
      expect(await repository.delete('fb-to-delete'), isTrue);
      expect(await repository.findById('fb-to-delete'), isNull);
    });

    test('close and reopen database keeps persisted feedback', () async {
      await repository.insert(
        buildFeedback(id: 'fb-persisted', comment: 'Muito útil!'),
      );
      await database.close();

      final reopenedDb = AppDatabase.forTesting(dbFile);
      addTearDown(reopenedDb.close);
      final reopenedRepository = DriftUserFeedbackRepository(reopenedDb);

      final all = await reopenedRepository.listNewestFirst();
      expect(all, hasLength(1));
      expect(all.single.id, 'fb-persisted');
      expect(all.single.comment, 'Muito útil!');
    });
  });
}
