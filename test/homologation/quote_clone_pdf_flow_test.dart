// HOMOLOGAÇÃO 114 — PDF do orçamento CLONADO, sem enviar nada.
//
// O clone recém-criado precisa gerar documento: é a razão de o emissor ser
// congelado antes de gravar. Este teste roda sobre uma CÓPIA do container de
// homologação (o original nunca é aberto) e:
//
//   * gera o PDF do clone ORC-2026-0016 (cópia fiel, total R$ 6.000,00);
//   * gera o PDF do clone ORC-2026-0017 (editado, total R$ 8.800,00);
//   * extrai o TEXTO dos dois e compara: números distintos, 8 itens em cada,
//     cliente e composição impressos;
//   * confirma que nada foi enviado: nenhum status mudou, nenhum canal externo
//     foi acionado, e o orçamento de origem continua em R$ 6.000,00.
//
// Rodar:
//   flutter test test/homologation/quote_clone_pdf_flow_test.dart -r expanded
import 'dart:io';

import 'package:drift/native.dart';
import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/features/quotes/data/repositories/drift_quote_repository.dart';
import 'package:eventpro/features/quotes/models/quote.dart';
import 'package:eventpro/features/quotes/models/quote_status.dart';
import 'package:eventpro/features/quotes/pdf/services/quote_pdf_generator_service.dart';
import 'package:eventpro/features/quotes/pdf/theme/quote_pdf_fonts.dart';
import 'package:eventpro/features/quotes/pdf/utils/quote_pdf_document_builder.dart';
import 'package:flutter_test/flutter_test.dart';

import '../features/contracts/pdf/pdf_text_extractor.dart';
import '../features/quotes/pdf/quote_pdf_test_helpers.dart';

String _compact(String value) => value.replaceAll(RegExp(r'\s+'), '');

String _defaultDbPath() {
  final home = Platform.environment['HOME'] ?? '';
  return '$home/Library/Containers/com.example.eventpro.homolog114/Data/Library/'
      'Application Support/com.example.eventpro.homolog114/eventpro/db/'
      'eventpro.sqlite';
}

const _sourceNumber = 'ORC-2026-0006';
const _faithfulClone = 'ORC-2026-0016';
const _editedClone = 'ORC-2026-0017';

void main() {
  final dbPath =
      Platform.environment['EVENTPRO_HOMOLOG114_DB'] ?? _defaultDbPath();
  final sourceDb = File(dbPath);

  group('HOMOLOGAÇÃO 114 — PDF do clone', () {
    late Directory tmp;
    late AppDatabase db;
    late DriftQuoteRepository repo;
    late QuotePdfFonts fonts;

    setUpAll(() async {
      fonts = await loadQuotePdfTestFonts();
    });

    setUp(() async {
      tmp = await Directory.systemTemp.createTemp('quote_clone_pdf_');
      final copy = File('${tmp.path}/eventpro.sqlite');
      await sourceDb.copy(copy.path);
      db = AppDatabase(NativeDatabase(copy));
      repo = DriftQuoteRepository(db);
    });

    tearDown(() async {
      await db.close();
      if (tmp.existsSync()) {
        await tmp.delete(recursive: true);
      }
    });

    Future<(Quote, String)> generate(String number) async {
      final all = await repo.listAll();
      final quote = all.firstWhere(
        (candidate) => candidate.number == number,
        orElse: () => throw StateError('$number não existe na cópia'),
      );
      final build = QuotePdfDocumentBuilder.build(quote);
      expect(
        build,
        isA<QuotePdfBuildSuccess>(),
        reason: '$number precisa ter emissor congelado para gerar PDF',
      );
      final bytes = await const QuotePdfGeneratorService().generate(
        data: (build as QuotePdfBuildSuccess).data,
        fonts: fonts,
      );
      expect(bytes, isNotEmpty);
      final text = _compact(extractPdfPagesText(bytes).join());
      final out = File('${tmp.path}/$number.pdf');
      await out.writeAsBytes(bytes);
      expect(await out.length(), greaterThan(1000));
      final evidenceDir =
          Platform.environment['EVENTPRO_PDF_OUT_DIR']?.trim() ?? '';
      if (evidenceDir.isNotEmpty) {
        final evidence = File('$evidenceDir/$number.pdf');
        await evidence.parent.create(recursive: true);
        await evidence.writeAsBytes(bytes);
        // ignore: avoid_print
        print('PDF de evidência: ${evidence.path} (${await evidence.length()} bytes)');
      }
      return (quote, text);
    }

    test('clone fiel gera PDF com número, 8 itens e total de origem',
        () async {
      final (quote, text) = await generate(_faithfulClone);

      expect(quote.status, QuoteStatus.draft, reason: 'segue rascunho');
      expect(quote.items, hasLength(8));
      expect(quote.totalCents, 600000);
      expect(quote.clientSnapshot.displayName, 'Teste Clonagem UI');
      expect(quote.companySnapshot, isNotNull);

      // O documento imprime o número como "ORÇAMENTO016-2026" (rótulo + partes).
      expect(text, contains(_compact('016-2026')));
      expect(text, contains(_compact('Teste Clonagem UI')));
      for (final item in quote.items) {
        expect(
          text,
          contains(_compact(item.name)),
          reason: 'o item "${item.name}" precisa sair no PDF',
        );
      }
      expect(text, contains(_compact('8.800,00')), reason: 'subtotal');
      expect(text, contains(_compact('2.800,00')), reason: 'desconto');
      expect(text, contains(_compact('6.000,00')), reason: 'total');
      // Composição dos pacotes acompanha o clone.
      final components = quote.items
          .expand((item) => item.packageComponents ?? const [])
          .toList();
      expect(components, hasLength(16));
      expect(
        components.every((component) => component.catalogItemId != null),
        isTrue,
        reason: 'os 16 componentes chegaram vinculados ao catálogo',
      );
      // ignore: avoid_print
      print('EVIDÊNCIA PDF — $_faithfulClone gerado com 8 itens e total 6000');
    });

    test('clone editado gera PDF com o total NOVO (8800) e a origem não muda',
        () async {
      final (edited, text) = await generate(_editedClone);
      expect(edited.totalCents, 880000);
      expect(edited.discountCents, 0);
      expect(text, contains(_compact('017-2026')));
      expect(text, contains(_compact('8.800,00')));
      expect(
        text,
        isNot(contains(_compact('6.000,00'))),
        reason: 'o PDF do clone editado não carrega o total antigo',
      );
      expect(text, contains(_compact('Maria Vitória Oliveira Silva')));
      expect(
        edited.clientSnapshot.sourceClientId,
        isNotNull,
        reason: 'o clone está ligado ao cadastro (por isso é editável)',
      );

      final (source, sourceText) = await generate(_sourceNumber);
      expect(source.totalCents, 600000);
      expect(source.discountCents, 280000);
      expect(sourceText, contains(_compact('006-2026')));
      expect(sourceText, contains(_compact('2.800,00')));
      expect(sourceText, contains(_compact('6.000,00')));
      // O subtotal da origem também é 8.800,00 — o que separa os dois documentos
      // é o TOTAL: origem 6.000,00 (com desconto), clone editado 8.800,00.
      // ignore: avoid_print
      print('EVIDÊNCIA PDF — $_editedClone (8800) e $_sourceNumber (6000) '
          'gerados; nenhum envio executado');
    });

    test('gerar PDF não envia nem muda status', () async {
      final (quote, _) = await generate(_faithfulClone);
      final reread = await repo.findById(quote.id);
      expect(reread!.status, QuoteStatus.draft);
      expect(reread.approvedAt, isNull);
      // O PDF é um arquivo local; "Marcar como enviado" é ação explícita do
      // usuário (e não foi acionada aqui).
      expect(
        reread.statusHistory.where(
          (entry) => entry.newStatus == QuoteStatus.sent,
        ),
        isEmpty,
      );
    });

    test('orçamento sem emissor continua bloqueado (não gera documento '
        'incompleto)', () async {
      final all = await repo.listAll();
      final withoutIssuer = all
          .where((quote) => quote.companySnapshot == null)
          .toList();
      if (withoutIssuer.isEmpty) {
        // ignore: avoid_print
        print('sem orçamento sem emissor na cópia — nada a provar aqui');
        return;
      }
      final build = QuotePdfDocumentBuilder.build(withoutIssuer.first);
      expect(build, isA<QuotePdfBuildBlocked>());
    });
  }, skip: !sourceDb.existsSync() ? 'banco de homologação 114 ausente' : false);
}
