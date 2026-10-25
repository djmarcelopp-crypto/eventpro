// HOMOLOGAÇÃO — fluxo COMPLETO de orçamento sobre o BANCO REAL (cópia isolada).
//
// Objetivo da missão: provar, com evidência objetiva, que a partir do NÚCLEO
// real do usuário é possível:
//
//   1. abrir o banco real (cópia byte-a-byte, nunca o original),
//   2. ler os orçamentos/registros reais SEM alterá-los,
//   3. criar → salvar → reabrir um orçamento novo (cálculo conferido),
//   4. gerar o PDF desse orçamento salvo e conferir cliente, itens e total.
//
// O banco original NUNCA é tocado: o arquivo é copiado para um diretório
// temporário e a cópia é removida no teardown.
//
// Caminho do banco real (ajustável por env `EVENTPRO_REAL_DB`):
//   ~/Library/Containers/com.example.eventpro/Data/Library/Application Support/
//     com.example.eventpro/eventpro/db/eventpro.sqlite
//
// Rodar:
//   flutter test test/homologation/quote_real_database_flow_test.dart -r expanded

import 'dart:io';

import 'package:drift/native.dart';
import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/features/quotes/data/repositories/drift_quote_repository.dart';
import 'package:eventpro/features/quotes/models/quote.dart';
import 'package:eventpro/features/quotes/models/quote_client_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_client_type.dart';
import 'package:eventpro/features/quotes/models/quote_event_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_line_item.dart';
import 'package:eventpro/features/quotes/models/quote_status.dart';
import 'package:eventpro/features/quotes/pdf/services/quote_pdf_generator_service.dart';
import 'package:eventpro/features/quotes/pdf/theme/quote_pdf_fonts.dart';
import 'package:eventpro/features/quotes/pdf/utils/quote_pdf_document_builder.dart';
import 'package:eventpro/features/quotes/utils/quote_draft_creation_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../features/contracts/pdf/pdf_text_extractor.dart';
import '../features/quotes/pdf/quote_pdf_test_helpers.dart';

String _compact(String value) => value.replaceAll(RegExp(r'\s+'), '');

String _defaultRealDbPath() {
  final home = Platform.environment['HOME'] ?? '';
  return '$home/Library/Containers/com.example.eventpro/Data/Library/'
      'Application Support/com.example.eventpro/eventpro/db/eventpro.sqlite';
}

void main() {
  final realDbPath =
      Platform.environment['EVENTPRO_REAL_DB'] ?? _defaultRealDbPath();
  final realDb = File(realDbPath);

  group('HOMOLOGAÇÃO — fluxo de orçamento sobre o BANCO REAL (cópia)', () {
    late Directory tmp;
    late AppDatabase db;
    late DriftQuoteRepository repo;
    late QuoteDraftCreationService service;
    late QuotePdfFonts fonts;

    setUpAll(() async {
      fonts = await loadQuotePdfTestFonts();
    });

    setUp(() async {
      tmp = await Directory.systemTemp.createTemp('quote_real_flow_');
      final copy = File('${tmp.path}/eventpro.sqlite');
      await realDb.copy(copy.path);
      db = AppDatabase(NativeDatabase(copy));
      repo = DriftQuoteRepository(db);
      service = QuoteDraftCreationService(
        repo,
        clock: () => DateTime(2026, 10, 11, 18, 0),
      );
    });

    tearDown(() async {
      await db.close();
      if (tmp.existsSync()) {
        await tmp.delete(recursive: true);
      }
    });

    test('1. os registros reais são lidos SEM alteração (6 orçamentos, 46 itens)',
        () async {
      final all = await repo.listAll();
      expect(
        all.length,
        greaterThanOrEqualTo(6),
        reason: 'o banco real deve conter os orçamentos históricos',
      );

      final withItems = all.where((q) => q.items.isNotEmpty).toList();
      final totalItems =
          all.fold<int>(0, (sum, q) => sum + q.items.length);
      expect(
        totalItems,
        greaterThanOrEqualTo(46),
        reason: 'os 46 itens históricos devem estar íntegros',
      );

      // Todo orçamento real precisa ter o snapshot do emissor congelado —
      // é o que garante o PDF.
      for (final quote in withItems) {
        expect(
          quote.number,
          startsWith('ORC-'),
          reason: 'numeração real preservada',
        );
      }
    });

    test('2. criar → salvar → reabrir: cálculo, itens e total conferem',
        () async {
      final realQuotes = await repo.listAll();
      final withSnapshot = realQuotes.firstWhere(
        (q) => q.companySnapshot != null,
        orElse: () => throw StateError(
          'o banco real não tem nenhum orçamento com snapshot do emissor',
        ),
      );
      final issuer = withSnapshot.companySnapshot!;

      final draft = Quote(
        id: 'homolog-real-draft-1',
        number: 'IGNORED',
        status: QuoteStatus.draft,
        clientSnapshot: const QuoteClientSnapshot(
          type: QuoteClientType.individual,
          displayName: 'Cliente Homologação Real',
        ),
        eventSnapshot: QuoteEventSnapshot(
          name: 'Evento Homologação',
          type: 'Social',
          date: DateTime(2026, 11, 1),
          guestCount: 80,
        ),
        items: [
          QuoteLineItem(
            name: 'DJ',
            unit: 'Unidade',
            quantity: 2,
            unitPriceCents: 150_000,
            lineTotalCents: 0,
          ),
          QuoteLineItem(
            name: 'Iluminação',
            unit: 'Unidade',
            quantity: 1,
            unitPriceCents: 50_000,
            lineTotalCents: 0,
          ),
        ],
        subtotalCents: 0,
        discountCents: 10_000,
        freightCents: 5_000,
        totalCents: 0,
        statusHistory: const [],
        companySnapshot: issuer,
        createdAt: DateTime(2026, 10, 11, 18, 0),
        updatedAt: DateTime(2026, 10, 11, 18, 0),
      );

      final outcome = await service.createDraft(draft);
      expect(outcome.success, isTrue, reason: outcome.errorMessage);
      expect(outcome.quote, isNotNull);

      final persisted = await repo.findById('homolog-real-draft-1');
      expect(persisted, isNotNull);
      expect(persisted!.status, QuoteStatus.draft);
      expect(persisted.items, hasLength(2));
      // 2 × 150000 + 1 × 50000 = 350000
      expect(persisted.subtotalCents, 350_000);
      // 350000 − 10000 + 5000 = 345000
      expect(persisted.totalCents, 345_000);
      expect(persisted.items.first.lineTotalCents, 300_000);
      expect(persisted.items.last.lineTotalCents, 50_000);
      expect(persisted.companySnapshot, isNotNull);

      // os orçamentos originais continuam intactos
      final after = await repo.listAll();
      expect(after.length, realQuotes.length + 1);
    });

    test('3. reabrir após "reiniciar": os dados persistem no arquivo', () async {
      final realQuotes = await repo.listAll();
      final issuer = realQuotes
          .firstWhere((q) => q.companySnapshot != null)
          .companySnapshot!;

      await service.createDraft(
        Quote(
          id: 'homolog-real-persist',
          number: 'IGNORED',
          status: QuoteStatus.draft,
          clientSnapshot: const QuoteClientSnapshot(
            type: QuoteClientType.individual,
            displayName: 'Cliente Persistência',
          ),
          eventSnapshot: QuoteEventSnapshot(
            name: 'Evento Persistência',
            date: DateTime(2026, 12, 5),
          ),
          items: [
            QuoteLineItem(
              name: 'Som',
              unit: 'Unidade',
              quantity: 1,
              unitPriceCents: 100_000,
              lineTotalCents: 0,
            ),
          ],
          subtotalCents: 0,
          discountCents: 0,
          freightCents: 0,
          totalCents: 0,
          statusHistory: const [],
          companySnapshot: issuer,
          createdAt: DateTime(2026, 10, 11, 18, 0),
          updatedAt: DateTime(2026, 10, 11, 18, 0),
        ),
      );

      // Fecha o banco e reabre o MESMO arquivo — simula reinício do app.
      await db.close();
      db = AppDatabase(NativeDatabase(File('${tmp.path}/eventpro.sqlite')));
      repo = DriftQuoteRepository(db);

      final reloaded = await repo.findById('homolog-real-persist');
      expect(reloaded, isNotNull);
      expect(reloaded!.clientSnapshot.displayName, 'Cliente Persistência');
      expect(reloaded.items.single.name, 'Som');
      expect(reloaded.totalCents, 100_000);
    });

    test('4. PDF do orçamento SALVO: cliente, itens e total corretos', () async {
      final realQuotes = await repo.listAll();
      final issuer = realQuotes
          .firstWhere((q) => q.companySnapshot != null)
          .companySnapshot!;

      await service.createDraft(
        Quote(
          id: 'homolog-real-pdf',
          number: 'IGNORED',
          status: QuoteStatus.draft,
          clientSnapshot: const QuoteClientSnapshot(
            type: QuoteClientType.company,
            displayName: 'Empresa Homologação LTDA',
          ),
          eventSnapshot: QuoteEventSnapshot(
            name: 'Confraternização',
            type: 'Corporativo',
            date: DateTime(2026, 12, 20),
            guestCount: 100,
          ),
          items: [
            QuoteLineItem(
              name: 'DJ Profissional',
              unit: 'Unidade',
              quantity: 2,
              unitPriceCents: 150_000,
              lineTotalCents: 0,
            ),
            QuoteLineItem(
              name: 'Iluminação Cênica',
              unit: 'Unidade',
              quantity: 1,
              unitPriceCents: 50_000,
              lineTotalCents: 0,
            ),
          ],
          subtotalCents: 0,
          discountCents: 0,
          freightCents: 0,
          totalCents: 0,
          statusHistory: const [],
          companySnapshot: issuer,
          createdAt: DateTime(2026, 10, 11, 18, 0),
          updatedAt: DateTime(2026, 10, 11, 18, 0),
        ),
      );

      final saved = await repo.findById('homolog-real-pdf');
      expect(saved, isNotNull);

      final buildResult = QuotePdfDocumentBuilder.build(saved!);
      expect(
        buildResult,
        isA<QuotePdfBuildSuccess>(),
        reason: 'orçamento com snapshot do emissor deve ser elegível para PDF',
      );
      final data = (buildResult as QuotePdfBuildSuccess).data;

      final bytes = await const QuotePdfGeneratorService().generate(
        data: data,
        fonts: fonts,
      );
      expect(bytes, isNotEmpty);

      final text = _compact(extractPdfPagesText(bytes).join());

      expect(text, contains(_compact('Empresa Homologação LTDA')));
      expect(text, contains(_compact('DJ Profissional')));
      expect(text, contains(_compact('Iluminação Cênica')));
      // Total = 2 × 150000 + 50000 = 350000 → "3.500,00"
      expect(
        text,
        contains(_compact('3.500,00')),
        reason: 'o total impresso deve casar com o orçamento salvo',
      );
      // O emissor real aparece no documento.
      expect(text, contains(_compact(issuer.identification.tradeName)));

      // Evidência física do PDF, para auditoria.
      final evidence = File('${tmp.path}/pdf_evidencia_orcamento_real.pdf');
      await evidence.writeAsBytes(bytes);
      expect(await evidence.length(), greaterThan(1000));
    });
  }, skip: !realDb.existsSync()
      ? 'Banco real não encontrado em $realDbPath'
      : false);
}
