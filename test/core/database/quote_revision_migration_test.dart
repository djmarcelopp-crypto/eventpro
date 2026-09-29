// FASE 3 ORÇAMENTOS — Etapa 1 (fundação de dados): testa a migração real de
// schema v15 -> v16 contra um banco SQLite genuíno, criado a partir do schema
// congelado em test/core/database/legacy_schema/legacy_tables_v15.dart
// (fotografia real do schema pré-Etapa 1: quotes sem revision /
// responsible_name / payment_terms e sem a tabela quote_revision_changes).
//
// Fluxo: grava dados usando o schema legado (v15) -> fecha -> reabre o MESMO
// arquivo com o AppDatabase atual (v16) -> onUpgrade adiciona as 3 colunas em
// quotes (revision com default 1) e cria quote_revision_changes -> valida que
// nenhum dado anterior foi perdido e que a nova tabela aceita registros.
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:eventpro/core/database/app_database.dart';
import 'package:flutter_test/flutter_test.dart';

import 'legacy_schema/legacy_app_database_v15.dart';

void main() {
  group('schema migration v15 -> v16 (quote revision foundation)', () {
    late Directory tempDir;
    late File dbFile;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp(
        'eventpro_quote_revision_migration_',
      );
      dbFile = File('${tempDir.path}/eventpro.sqlite');
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test(
      'upgrading a genuine v15 database adds quote revision columns, creates '
      'quote_revision_changes and preserves all existing data',
      () async {
        final legacy = LegacyAppDatabaseV15.forTesting(dbFile);
        await legacy.batch((batch) {
          batch.insert(
            legacy.legacyQuotes,
            LegacyQuotesCompanion.insert(
              id: 'quote-v15',
              number: 'ORC-2026-0001',
              status: 'approved',
              subtotalCents: 50_000,
              discountCents: 5_000,
              freightCents: 0,
              totalCents: 45_000,
              validUntil: const Value('2026-09-01'),
              notes: const Value('Nota legada'),
              createdAt: 1_700_000_000_000,
              updatedAt: 1_700_000_000_000,
              approvedAt: Value(1_700_000_100_000),
            ),
          );
          batch.insert(
            legacy.legacyQuoteClientSnapshots,
            LegacyQuoteClientSnapshotsCompanion.insert(
              quoteId: 'quote-v15',
              sourceClientId: const Value('client-v15'),
              type: 'individual',
              displayName: 'Cliente Legado',
            ),
          );
          batch.insert(
            legacy.legacyQuoteEventSnapshots,
            LegacyQuoteEventSnapshotsCompanion.insert(
              quoteId: 'quote-v15',
              name: const Value('Casamento Legado'),
              eventDate: const Value('2026-09-15'),
            ),
          );
          batch.insert(
            legacy.legacyQuoteLineItems,
            LegacyQuoteLineItemsCompanion.insert(
              id: 'line-v15',
              quoteId: 'quote-v15',
              sortOrder: 0,
              name: 'Pacote Legado',
              unit: 'pacote',
              quantity: 1,
              unitPriceCents: 50_000,
              lineTotalCents: 50_000,
            ),
          );
          batch.insert(
            legacy.legacyQuoteStatusHistory,
            LegacyQuoteStatusHistoryCompanion.insert(
              id: 'history-v15',
              quoteId: 'quote-v15',
              sortOrder: 0,
              newStatus: 'approved',
              changedAt: 1_700_000_100_000,
            ),
          );
        });
        expect(legacy.schemaVersion, 15);
        await legacy.close();

        final upgraded = AppDatabase.forTesting(dbFile);
        addTearDown(upgraded.close);

        expect(upgraded.schemaVersion, 34);

        // As 3 colunas novas existem em quotes.
        final quoteColumns = await upgraded
            .customSelect('PRAGMA table_info(quotes)')
            .get();
        final quoteColumnNames = quoteColumns
            .map((row) => row.data['name'])
            .toList();
        expect(quoteColumnNames, contains('revision'));
        expect(quoteColumnNames, contains('responsible_name'));
        expect(quoteColumnNames, contains('payment_terms'));

        // A tabela nova de alterações pós-aprovação existe.
        final tableNames = await upgraded
            .customSelect(
              "SELECT name FROM sqlite_master WHERE type = 'table' AND "
              "name = 'quote_revision_changes'",
            )
            .get();
        expect(tableNames, hasLength(1));
        expect(
          await upgraded.select(upgraded.quoteRevisionChanges).get(),
          isEmpty,
        );

        // Dados legados preservados intactos.
        expect(await upgraded.select(upgraded.quotes).get(), hasLength(1));
        final quote = await upgraded.select(upgraded.quotes).getSingle();
        expect(quote.id, 'quote-v15');
        expect(quote.number, 'ORC-2026-0001');
        expect(quote.status, 'approved');
        expect(quote.totalCents, 45_000);
        expect(quote.notes, 'Nota legada');
        expect(quote.approvedAt, 1_700_000_100_000);
        // Orçamentos existentes ganham revisão 1 (default da migração).
        expect(quote.revision, 1);
        expect(quote.responsibleName, isNull);
        expect(quote.paymentTerms, isNull);

        expect(
          await upgraded.select(upgraded.quoteClientSnapshots).get(),
          hasLength(1),
        );
        expect(
          await upgraded.select(upgraded.quoteEventSnapshots).get(),
          hasLength(1),
        );
        expect(
          await upgraded.select(upgraded.quoteLineItems).get(),
          hasLength(1),
        );
        expect(
          await upgraded.select(upgraded.quoteStatusHistory).get(),
          hasLength(1),
        );

        final integrity = await upgraded
            .customSelect('PRAGMA integrity_check')
            .getSingle();
        expect(integrity.data.values.single, 'ok');

        // A tabela nova aceita registros e lê de volta (FK quote_id ok).
        await upgraded
            .into(upgraded.quoteRevisionChanges)
            .insert(
              QuoteRevisionChangesCompanion.insert(
                id: 'change-post-migration',
                quoteId: 'quote-v15',
                sortOrder: 0,
                kind: 'item_quantity_changed',
                description: 'Quantidade alterada após aprovação',
                fieldName: const Value('quantity'),
                beforeValue: const Value('1'),
                afterValue: const Value('2'),
                changedAt: 1_700_000_200_000,
              ),
            );
        final change = await upgraded
            .select(upgraded.quoteRevisionChanges)
            .getSingle();
        expect(change.quoteId, 'quote-v15');
        expect(change.kind, 'item_quantity_changed');
        expect(change.description, 'Quantidade alterada após aprovação');
        expect(change.beforeValue, '1');
        expect(change.afterValue, '2');
        expect(change.reviewed, isFalse);
        expect(change.reviewedAt, isNull);

        // Orçamento novo (pós-migração) persiste os campos novos.
        await upgraded
            .into(upgraded.quotes)
            .insert(
              QuotesCompanion.insert(
                id: 'quote-new',
                number: 'ORC-2026-0002',
                status: 'draft',
                subtotalCents: 0,
                discountCents: 0,
                freightCents: 0,
                totalCents: 0,
                revision: const Value(3),
                responsibleName: const Value('Marcelo'),
                paymentTerms: const Value('50% entrada'),
                createdAt: 1_700_000_000_000,
                updatedAt: 1_700_000_000_000,
              ),
            );
        final newQuote = await (upgraded.select(
          upgraded.quotes,
        )..where((row) => row.id.equals('quote-new'))).getSingle();
        expect(newQuote.revision, 3);
        expect(newQuote.responsibleName, 'Marcelo');
        expect(newQuote.paymentTerms, '50% entrada');
      },
    );
  });
}
