// BUG #01 — GARANTIAS DO ORÇAMENTO (persistência real).
//
// Complementa `quote_guarantees_screens_test.dart`, que usa um repositório em
// memória. Aqui o orçamento passa pelo caminho de runtime de verdade:
//
//   Drift (arquivo .sqlite) -> mapeador -> Quote -> QuoteGuarantees
//   -> visualização / QuotePdfDocumentBuilder -> PDF
//
// O que se prova: o valor bruto `guarantees` é lido do banco exatamente como
// foi gravado (nulo, vazio, em branco ou texto próprio) e a resolução efetiva
// é a mesma na visualização e no PDF — texto próprio substitui o padrão,
// vazio/em branco cai nos 5 cards padrão, nunca somando os dois.
import 'dart:io';

import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/features/quotes/data/repositories/drift_quote_repository.dart';
import 'package:eventpro/features/quotes/models/quote.dart';
import 'package:eventpro/features/quotes/models/quote_event_snapshot.dart';
import 'package:eventpro/features/quotes/pdf/services/quote_pdf_generator_service.dart';
import 'package:eventpro/features/quotes/pdf/utils/quote_pdf_document_builder.dart';
import 'package:eventpro/features/quotes/utils/quote_guarantees.dart';
import 'package:flutter_test/flutter_test.dart';

import '../contracts/pdf/pdf_text_extractor.dart';
import 'pdf/quote_pdf_test_helpers.dart';
import 'quotes_test_helpers.dart';

String _compact(String value) => value.replaceAll(RegExp(r'\s+'), '');

Quote _quoteForPersistence({required String id, String? guarantees}) {
  return sampleQuoteDraft(
    id: id,
    companySnapshot: sampleCompanySnapshot(),
  ).copyWith(
    number: 'ORC-2026-0001',
    notes: 'Proposta válida em São Paulo.',
    guarantees: guarantees,
    validUntil: DateTime(2026, 7, 20),
    createdAt: DateTime(2026, 7, 13),
    approvedAt: null,
    eventSnapshot: QuoteEventSnapshot(
      name: 'Ação beneficente',
      type: 'Corporativo',
      date: DateTime(2026, 9, 15),
      startTime: '18:00',
      endTime: '23:00',
      venueName: 'Espaço Garden',
      addressSummary: 'Rua das Flores, 100 • Campo Grande - MS',
      guestCount: 120,
    ),
    subtotalCents: 300_000,
    discountCents: 10_000,
    freightCents: 5_000,
    totalCents: 295_000,
  );
}

void main() {
  late Directory tempDir;
  late File dbFile;
  late AppDatabase database;
  late DriftQuoteRepository repository;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('quote_guarantees_db_');
    dbFile = File('${tempDir.path}/eventpro.sqlite');
    database = AppDatabase.forTesting(dbFile);
    repository = DriftQuoteRepository(database);
  });

  tearDown(() async {
    await database.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  /// Relê o orçamento do banco — é o objeto que a visualização e o PDF usam.
  Future<Quote> persistThenReload({required String id, String? guarantees}) async {
    await repository.insert(_quoteForPersistence(id: id, guarantees: guarantees));
    final loaded = await repository.findById(id);
    expect(loaded, isNotNull, reason: 'o orçamento precisa estar persistido');
    return loaded!;
  }

  Future<String> pdfTextOf(Quote quote) async {
    final built = QuotePdfDocumentBuilder.build(quote);
    expect(built, isA<QuotePdfBuildSuccess>());
    final data = (built as QuotePdfBuildSuccess).data;
    final fonts = await loadQuotePdfTestFonts();
    final bytes = await const QuotePdfGeneratorService().generate(
      data: data,
      fonts: fonts,
    );
    return _compact(extractPdfText(bytes));
  }

  group('Garantias — orçamento persistido no banco', () {
    test('sem garantias (nulo), visualização e PDF usam os 5 padrões', () async {
      final loaded = await persistThenReload(id: 'q-nulo');

      expect(loaded.guarantees, isNull);
      expect(
        QuoteGuarantees.effectiveItems(loaded.guarantees),
        QuoteGuarantees.defaultItems,
      );

      final text = await pdfTextOf(loaded);
      for (final (title, body) in QuoteGuarantees.defaultItems) {
        expect(text, contains(_compact(title)), reason: 'faltou "$title"');
        expect(text, contains(_compact(body)), reason: 'faltou o corpo de "$title"');
      }
    });

    test('garantias vazias ou em branco caem no padrão', () async {
      for (final raw in <String>['', '   ', '\n\n', '  \n  ']) {
        final loaded = await persistThenReload(
          id: 'q-vazio-${raw.length}',
          guarantees: raw,
        );

        expect(
          QuoteGuarantees.effectiveItems(loaded.guarantees),
          QuoteGuarantees.defaultItems,
          reason: 'raw="$raw" precisa cair no padrão',
        );

        final text = await pdfTextOf(loaded);
        expect(
          text,
          contains(_compact('Equipe técnica')),
          reason: 'raw="$raw" não pode deixar a seção vazia no PDF',
        );
      }
    });

    test('garantias próprias persistidas substituem o padrão (sem duplicar)', () async {
      final loaded = await persistThenReload(
        id: 'q-proprio',
        guarantees: 'Gerador reserva no local.\nSeguro incluso.',
      );

      expect(loaded.guarantees, 'Gerador reserva no local.\nSeguro incluso.');
      expect(
        QuoteGuarantees.effectiveItems(loaded.guarantees),
        <(String, String)>[
          ('Gerador reserva no local.', ''),
          ('Seguro incluso.', ''),
        ],
      );

      final text = await pdfTextOf(loaded);
      expect(text, contains(_compact('Gerador reserva no local.')));
      expect(text, contains(_compact('Seguro incluso.')));
      for (final (title, body) in QuoteGuarantees.defaultItems) {
        expect(
          text,
          isNot(contains(_compact(body))),
          reason: 'o texto próprio tem precedência: "$title" não aparece',
        );
      }
    });

    test('salvar a edição preserva as garantias (ida e volta no banco)', () async {
      var loaded = await persistThenReload(id: 'q-edicao');

      // Salva com garantias preenchidas.
      await repository.update(loaded.copyWith(guarantees: 'Equipe dedicada.'));
      loaded = (await repository.findById('q-edicao'))!;
      expect(loaded.guarantees, 'Equipe dedicada.');

      // Salva de novo mantendo o texto: continua preservado.
      await repository.update(loaded.copyWith(guarantees: loaded.guarantees));
      loaded = (await repository.findById('q-edicao'))!;
      expect(loaded.guarantees, 'Equipe dedicada.');

      // O PDF reflete o texto salvo.
      final text = await pdfTextOf(loaded);
      expect(text, contains(_compact('Equipe dedicada.')));
    });
  });
}
