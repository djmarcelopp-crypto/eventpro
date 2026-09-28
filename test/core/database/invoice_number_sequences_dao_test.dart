import 'dart:io';

import 'package:eventpro/core/database/app_database.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('InvoiceNumberSequencesDao', () {
    late Directory tempDir;
    late File dbFile;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('eventpro_invoice_seq_');
      dbFile = File('${tempDir.path}/eventpro.sqlite');
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('reserves sequential numbers and never regresses', () async {
      final db = AppDatabase.forTesting(dbFile);
      addTearDown(db.close);
      final dao = db.invoiceNumberSequencesDao;

      expect(await dao.reserveNext(2026), 1);
      expect(await dao.reserveNext(2026), 2);
      expect(await dao.reserveNext(2026), 3);

      // Independent per-year counters.
      expect(await dao.reserveNext(2027), 1);

      // Reopening the DB keeps the watermark (persistence).
      await db.close();
      final reopened = AppDatabase.forTesting(dbFile);
      addTearDown(reopened.close);
      expect(await reopened.invoiceNumberSequencesDao.reserveNext(2026), 4);
    });

    test(
      'persisted watermark survives even when no invoice references stay',
      () async {
        final db = AppDatabase.forTesting(dbFile);
        addTearDown(db.close);
        final dao = db.invoiceNumberSequencesDao;

        // Burn numbers 0001..0002 even though we simulate their invoices being
        // gone — the next reservation must be 0003, never reusing old values.
        expect(await dao.reserveNext(2026), 1);
        expect(await dao.reserveNext(2026), 2);
        expect(await dao.lastSequenceFor(2026), 2);

        await db.close();
        final reopened = AppDatabase.forTesting(dbFile);
        addTearDown(reopened.close);
        expect(await reopened.invoiceNumberSequencesDao.reserveNext(2026), 3);
      },
    );
  });
}
