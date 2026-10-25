// HOMOLOGAÇÃO — o orçamento CRIADO PELO DJ PRO AI gera PDF.
//
// Fecha a pendência real da entrega anterior ("criar orçamento por conversa NÃO
// está ligado"): aqui se prova, sobre o registro **real** que o agente gravou no
// container isolado (`com.example.eventpro.beta100`), que
//
//   1. o rascunho existe, com cliente PROVISÓRIO (sem cadastro fiscal),
//   2. o emissor foi congelado junto (por isso o PDF não fica bloqueado),
//   3. o PDF é gerado e imprime cliente, item e total corretos.
//
// O banco NUNCA é usado no original: é copiado para um diretório temporário e a
// cópia é removida no teardown.
//
// Rodar:
//   flutter test test/homologation/quote_created_by_agent_pdf_test.dart -r expanded

import 'dart:io';

import 'package:drift/native.dart';
import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/features/quotes/data/repositories/drift_quote_repository.dart';
import 'package:eventpro/features/quotes/pdf/services/quote_pdf_generator_service.dart';
import 'package:eventpro/features/quotes/pdf/theme/quote_pdf_fonts.dart';
import 'package:eventpro/features/quotes/pdf/utils/quote_pdf_document_builder.dart';
import 'package:flutter_test/flutter_test.dart';

import '../features/contracts/pdf/pdf_text_extractor.dart';
import '../features/quotes/pdf/quote_pdf_test_helpers.dart';

String _compact(String value) => value.replaceAll(RegExp(r'\s+'), '');

String _defaultAgentDbPath() {
  final home = Platform.environment['HOME'] ?? '';
  return '$home/Library/Containers/com.example.eventpro.beta100/Data/Library/'
      'Application Support/com.example.eventpro.beta100/eventpro/db/'
      'eventpro.sqlite';
}

/// O cliente provisório que o agente usa quando não há cadastro — o rascunho
/// guarda só o nome, sem inventar dados fiscais.
const String _provisionalClient = 'Maria Vitoria';

void main() {
  final dbPath = Platform.environment['EVENTPRO_AGENT_DB'] ?? _defaultAgentDbPath();
  final sourceDb = File(dbPath);

  group('HOMOLOGAÇÃO — rascunho criado pelo DJ PRO AI vira PDF', () {
    late Directory tmp;
    late AppDatabase db;
    late DriftQuoteRepository repo;
    late QuotePdfFonts fonts;

    setUpAll(() async {
      fonts = await loadQuotePdfTestFonts();
    });

    setUp(() async {
      tmp = await Directory.systemTemp.createTemp('quote_agent_pdf_');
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

    test('1. o rascunho do agente existe com cliente provisório e emissor '
        'congelado', () async {
      final all = await repo.listAll();
      final created = all.where(
        (quote) =>
            quote.clientSnapshot.displayName.trim() == _provisionalClient,
      );

      expect(
        created,
        isNotEmpty,
        reason: 'nenhum orçamento do cliente "$_provisionalClient" no banco '
            '($dbPath) — rode o fluxo do DJ PRO AI para gerá-lo',
      );

      final quote = created.first;
      // Rascunho — o agente nunca aprova, envia ou fatura.
      expect(quote.status.name, 'draft');
      // Cliente sem cadastro fiscal não impede o orçamento…
      expect(quote.clientSnapshot.displayName, _provisionalClient);
      // …e o emissor congelado mantém o PDF possível.
      expect(
        quote.companySnapshot,
        isNotNull,
        reason: 'sem snapshot do emissor o PDF ficaria bloqueado',
      );
      expect(quote.items, isNotEmpty);
      expect(quote.totalCents, greaterThan(0));
    });

    test('2. o PDF do rascunho do agente imprime cliente, item e total',
        () async {
      final all = await repo.listAll();
      final quote = all.firstWhere(
        (q) => q.clientSnapshot.displayName.trim() == _provisionalClient,
        orElse: () => throw StateError(
          'orçamento do cliente "$_provisionalClient" não encontrado',
        ),
      );

      final buildResult = QuotePdfDocumentBuilder.build(quote);
      expect(
        buildResult,
        isA<QuotePdfBuildSuccess>(),
        reason: 'rascunho com emissor congelado deve ser elegível para PDF',
      );
      final data = (buildResult as QuotePdfBuildSuccess).data;

      final bytes = await const QuotePdfGeneratorService().generate(
        data: data,
        fonts: fonts,
      );
      expect(bytes, isNotEmpty);

      final text = _compact(extractPdfPagesText(bytes).join());

      expect(text, contains(_compact(_provisionalClient)));
      for (final item in quote.items) {
        expect(
          text,
          contains(_compact(item.name)),
          reason: 'o item "${item.name}" deve aparecer no PDF',
        );
      }
      // Total do orçamento, como o PDF imprime (ex.: 800,00).
      final reais = (quote.totalCents / 100).toStringAsFixed(2).replaceAll('.', ',');
      expect(
        text,
        contains(_compact(reais)),
        reason: 'o total $reais deve casar com o orçamento salvo',
      );
      // O emissor real da empresa aparece no documento.
      expect(
        text,
        contains(_compact(quote.companySnapshot!.identification.tradeName)),
      );

      // Evidência física, para auditoria.
      final evidence = File('${tmp.path}/pdf_orcamento_do_agente.pdf');
      await evidence.writeAsBytes(bytes);
      expect(await evidence.length(), greaterThan(1000));

      // Caminho de evidência estável, quando pedido (entrega / auditoria).
      final outPath = Platform.environment['EVENTPRO_PDF_OUT'];
      if (outPath != null && outPath.trim().isNotEmpty) {
        final out = File(outPath.trim());
        await out.parent.create(recursive: true);
        await out.writeAsBytes(bytes);
        // ignore: avoid_print
        print('PDF de evidência: ${out.path} (${await out.length()} bytes)');
      } else {
        // ignore: avoid_print
        print('PDF de evidência: ${evidence.path} (${await evidence.length()} bytes)');
      }
    });

    test('3. os orçamentos históricos continuam intactos na cópia', () async {
      final all = await repo.listAll();
      expect(
        all.length,
        greaterThanOrEqualTo(6),
        reason: 'os orçamentos históricos devem estar todos presentes',
      );
      for (final quote in all) {
        expect(quote.number, startsWith('ORC-'));
      }
    });
  }, skip: !sourceDb.existsSync() ? 'banco do Beta 100 não encontrado em $dbPath' : false);
}
