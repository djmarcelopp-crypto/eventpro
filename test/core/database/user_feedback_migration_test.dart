// LOTE 6 — migração schema v12 -> v13 (user_feedbacks), testada a partir da
// base v11 (último schema legacy ponderado) saltando direto para v13.
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:eventpro/core/database/app_database.dart';
import 'package:flutter_test/flutter_test.dart';

import 'legacy_schema/legacy_app_database_v11.dart';

void main() {
  group('schema migration v11 -> v13 (UserFeedbacks)', () {
    late Directory tempDir;
    late File dbFile;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp(
        'eventpro_user_feedback_migration_',
      );
      dbFile = File('${tempDir.path}/eventpro.sqlite');
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test(
      'upgrading a legacy v11 database creates user_feedbacks and preserves data',
      () async {
        final legacy = LegacyAppDatabaseV11.forTesting(dbFile);
        await legacy.batch((batch) {
          batch.insert(
            legacy.legacyQuotes,
            LegacyQuotesCompanion.insert(
              id: 'quote-legacy',
              number: 'ORC-2026-0001',
              status: 'draft',
              subtotalCents: 0,
              discountCents: 0,
              freightCents: 0,
              totalCents: 0,
              createdAt: 1_700_000_000_000,
              updatedAt: 1_700_000_000_000,
            ),
          );
        });
        expect(legacy.schemaVersion, 11);
        await legacy.close();

        final upgraded = AppDatabase.forTesting(dbFile);
        addTearDown(upgraded.close);

        expect(upgraded.schemaVersion, 35);
        expect(
          (await upgraded.select(upgraded.quotes).get()).single.id,
          'quote-legacy',
        );
        expect(await upgraded.select(upgraded.userFeedbacks).get(), isEmpty);

        final integrity = await upgraded
            .customSelect('PRAGMA integrity_check')
            .getSingle();
        expect(integrity.data.values.single, 'ok');

        await upgraded
            .into(upgraded.userFeedbacks)
            .insert(
              UserFeedbacksCompanion.insert(
                id: 'fb-1',
                contextKey: 'quotes_search',
                reaction: 'positive',
                comment: const Value(null),
                createdAt: 1_700_000_000_000,
              ),
            );
        expect(
          (await upgraded.select(upgraded.userFeedbacks).get()).single.id,
          'fb-1',
        );
      },
    );
  });
}
