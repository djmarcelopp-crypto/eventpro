import 'dart:io';

import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/core/feedback/data/repositories/drift_user_feedback_repository.dart';
import 'package:eventpro/core/feedback/models/user_feedback.dart';
import 'package:eventpro/core/feedback/providers/user_feedback_repository_provider.dart';
import 'package:eventpro/core/feedback/providers/user_feedbacks_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('UserFeedbacksNotifier', () {
    late Directory tempDir;
    late File dbFile;
    late AppDatabase database;
    late DriftUserFeedbackRepository repository;
    late ProviderContainer container;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp(
        'user_feedback_provider_test_',
      );
      dbFile = File('${tempDir.path}/eventpro.sqlite');
      database = AppDatabase.forTesting(dbFile);
      repository = DriftUserFeedbackRepository(database);
      container = ProviderContainer(
        overrides: [
          userFeedbackRepositoryProvider.overrideWithValue(repository),
        ],
      );
      addTearDown(container.dispose);
    });

    tearDown(() async {
      await database.close();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('add persists a positive feedback with comment', () async {
      final saved = await container
          .read(userFeedbacksProvider.notifier)
          .add(
            contextKey: 'quotes_search',
            reaction: UserFeedbackReaction.positive,
            comment: 'A busca ajudou muito!',
          );

      expect(saved, isTrue);

      final list = await container.read(userFeedbacksProvider.future);
      expect(list, hasLength(1));
      expect(list.single.reaction, UserFeedbackReaction.positive);
      expect(list.single.comment, 'A busca ajudou muito!');
    });

    test('add trims blank comment to null', () async {
      await container
          .read(userFeedbacksProvider.notifier)
          .add(
            contextKey: 'quotes_search',
            reaction: UserFeedbackReaction.negative,
            comment: '   ',
          );

      final list = await container.read(userFeedbacksProvider.future);
      expect(list.single.comment, isNull);
    });

    test('add without comment keeps null comment', () async {
      await container
          .read(userFeedbacksProvider.notifier)
          .add(
            contextKey: 'quotes_search',
            reaction: UserFeedbackReaction.positive,
          );

      final list = await container.read(userFeedbacksProvider.future);
      expect(list.single.comment, isNull);
    });

    test('remove deletes the feedback', () async {
      await container
          .read(userFeedbacksProvider.notifier)
          .add(
            contextKey: 'quotes_search',
            reaction: UserFeedbackReaction.positive,
          );
      final list = await container.read(userFeedbacksProvider.future);
      final id = list.single.id;

      final removed = await container
          .read(userFeedbacksProvider.notifier)
          .remove(id);
      expect(removed, isTrue);

      final after = await container.read(userFeedbacksProvider.future);
      expect(after, isEmpty);
    });

    test('list persists across reopen (build reads from repository)', () async {
      await container
          .read(userFeedbacksProvider.notifier)
          .add(
            contextKey: 'quotes_search',
            reaction: UserFeedbackReaction.positive,
            comment: 'Persistido',
          );
      await database.close();

      final reopenedDb = AppDatabase.forTesting(dbFile);
      addTearDown(reopenedDb.close);
      final reopenedRepo = DriftUserFeedbackRepository(reopenedDb);
      final reopenedContainer = ProviderContainer(
        overrides: [
          userFeedbackRepositoryProvider.overrideWithValue(reopenedRepo),
        ],
      );
      addTearDown(reopenedContainer.dispose);

      final list = await reopenedContainer.read(userFeedbacksProvider.future);
      expect(list, hasLength(1));
      expect(list.single.comment, 'Persistido');
    });
  });
}
