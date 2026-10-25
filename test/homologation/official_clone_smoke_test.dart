// SMOKE OFICIAL — clonagem com valores sobre uma CÓPIA do banco de produção.
//
// Prova, no ambiente real (dados reais, build liberada), que copiar um
// orçamento existente preserva número novo, itens, quantidades, preços,
// pacotes, composição, desconto e total — e que editar o clone não altera a
// origem.
//
// O banco oficial NUNCA é aberto para escrita: ele é copiado para um diretório
// temporário no setUp e todas as operações acontecem na cópia. Se o arquivo não
// existir, o teste é pulado (não falha numa máquina sem produção).
//
// Rodar:
//   flutter test test/homologation/official_clone_smoke_test.dart -r expanded
import 'dart:io';

import 'package:drift/native.dart';
import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/features/catalog/data/repositories/drift_catalog_repository.dart';
import 'package:eventpro/features/quotes/assistant/quote_create_write_port.dart';
import 'package:eventpro/features/quotes/data/repositories/drift_quote_repository.dart';
import 'package:eventpro/features/quotes/models/quote_status.dart';
import 'package:eventpro/features/quotes/utils/quote_draft_creation_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// Banco de produção do app oficial.
File _officialDatabase() {
  final home = Platform.environment['HOME'] ?? '';
  return File(
    '$home/Library/Containers/com.example.eventpro/Data/Library/'
    'Application Support/com.example.eventpro/eventpro/db/eventpro.sqlite',
  );
}

const _source = 'ORC-2026-0006';
const _sourceClient = 'Maria Vitória Oliveira Silva';

void main() {
  final official = _officialDatabase();

  group('OFICIAL — clonagem com valores (sobre cópia)', () {
    late Directory tmp;
    late AppDatabase db;
    late DriftQuoteRepository repo;

    setUp(() async {
      tmp = await Directory.systemTemp.createTemp('opp_official_clone_');
      final copy = File('${tmp.path}/eventpro.sqlite');
      official.copySync(copy.path);
      db = AppDatabase(NativeDatabase(copy));
      repo = DriftQuoteRepository(db);
    });

    tearDown(() async {
      await db.close();
      if (tmp.existsSync()) await tmp.delete(recursive: true);
    });

    test('origem real está íntegra e é a esperada', () async {
      final all = await repo.listAll();
      expect(all.length, greaterThanOrEqualTo(6));
      final source = all.firstWhere((q) => q.number == _source);

      expect(source.clientSnapshot.displayName, _sourceClient);
      expect(source.items, hasLength(8));
      expect(source.subtotalCents, 880000);
      expect(source.discountCents, 280000);
      expect(source.totalCents, 600000);
      expect(
        source.items.where((i) => i.packageComponents != null),
        hasLength(2),
        reason: 'os dois pacotes precisam trazer composição',
      );
      expect(
        source.items
            .where((i) => i.packageComponents != null)
            .fold<int>(0, (sum, i) => sum + i.packageComponents!.length),
        16,
      );

      // ignore: avoid_print
      print(
        'EVIDÊNCIA OFICIAL — origem $_source: ${source.items.length} itens, '
        'subtotal ${source.subtotalCents}, desconto ${source.discountCents}, '
        'total ${source.totalCents}',
      );
    });

    test('clone pelo assistente preserva valores, pacotes e cria origem nova',
        () async {
      final all = await repo.listAll();
      final source = all.firstWhere((q) => q.number == _source);

      // Catálogo REAL do banco de produção: todo id copiado tem de resolver.
      final catalog = DriftCatalogRepository(db);
      final port = QuoteCreateWritePort(
        createDraft: QuoteDraftCreationService(repo).createDraft,
        readById: repo.findById,
        listAll: repo.listAll,
        findCatalogItem: catalog.findById,
        clock: () => DateTime(2026, 10, 20, 14),
      );

      final payload = <String, Object?>{
        'clientDisplayName': 'Cliente Smoke Oficial',
        'operationId': 'copy-OFFICIAL-SMOKE-001',
        'discountCents': source.discountCents,
        'notes': 'Cópia do orçamento $_source. Desconto de R\$ 2.800,00.',
        'items': [
          for (final item in source.items)
            {
              'name': item.name,
              'unit': item.unit,
              'quantity': item.quantity,
              'unitPriceCents': item.unitPriceCents,
              'catalogItemId': ?item.catalogItemId,
              'description': ?item.description,
              if (item.packageComponents != null)
                'packageComponents': [
                  for (final c in item.packageComponents!)
                    {
                      'name': c.name,
                      'unit': c.unit,
                      'typeLabel': c.typeLabel,
                      'categoryLabel': c.categoryLabel,
                      'quantityPerPackage': c.quantityPerPackage,
                      'catalogItemId': ?c.catalogItemId,
                    },
                ],
            },
        ],
      };

      final outcome = await port.execute(payload);
      expect(outcome.verified, isTrue, reason: outcome.failureReason ?? '');
      expect(outcome.data!['catalogVerified'], isTrue);

      final clone = (await repo.listAll())
          .firstWhere((q) => q.id == outcome.recordId);
      expect(clone.number, isNot(_source));
      expect(clone.status, QuoteStatus.draft);

      // Valores idênticos, linha a linha.
      expect(clone.items, hasLength(source.items.length));
      for (var i = 0; i < source.items.length; i++) {
        expect(clone.items[i].name, source.items[i].name);
        expect(clone.items[i].quantity, source.items[i].quantity);
        expect(clone.items[i].unitPriceCents, source.items[i].unitPriceCents);
        expect(clone.items[i].catalogItemId, source.items[i].catalogItemId);
        expect(
          clone.items[i].packageComponents?.length,
          source.items[i].packageComponents?.length,
        );
      }
      expect(clone.subtotalCents, 880000);
      expect(clone.discountCents, 280000);
      expect(clone.totalCents, 600000);

      // Observação de cópia sem valor volátil.
      expect(clone.notes, contains(_source));
      expect(clone.notes, isNot(contains('R\$')));
      expect(clone.notes!.toLowerCase(), isNot(contains('2.800')));

      // EDIÇÃO do clone não toca a origem.
      await repo.update(
        clone.copyWith(discountCents: 0, totalCents: 880000),
      );
      final sourceAfter = (await repo.listAll())
          .firstWhere((q) => q.number == _source);
      expect(sourceAfter.discountCents, 280000);
      expect(sourceAfter.totalCents, 600000);
      expect(sourceAfter.status, source.status);
      expect(sourceAfter.items, hasLength(8));

      // ignore: avoid_print
      print(
        'EVIDÊNCIA OFICIAL — clone ${clone.number}: ${clone.items.length} itens, '
        '${clone.items.where((i) => i.packageComponents != null).length} pacotes, '
        'total ${clone.totalCents}; origem intacta em ${sourceAfter.totalCents}',
      );
    });

    test('reenvio da mesma operação termina sem duplicar', () async {
      final all = await repo.listAll();
      final source = all.firstWhere((q) => q.number == _source);
      final catalog = DriftCatalogRepository(db);
      final port = QuoteCreateWritePort(
        createDraft: QuoteDraftCreationService(repo).createDraft,
        readById: repo.findById,
        listAll: repo.listAll,
        findCatalogItem: catalog.findById,
        clock: () => DateTime(2026, 10, 20, 14),
      );

      Map<String, Object?> payload(String notes) => {
        'clientDisplayName': 'Cliente Smoke Reenvio',
        'operationId': 'copy-OFFICIAL-SMOKE-002',
        'discountCents': source.discountCents,
        'notes': notes,
        'items': [
          for (final item in source.items)
            {
              'name': item.name,
              'unit': item.unit,
              'quantity': item.quantity,
              'unitPriceCents': item.unitPriceCents,
              'catalogItemId': ?item.catalogItemId,
            },
        ],
      };

      final first = await port.execute(
        payload('Cópia do orçamento $_source com desconto de R\$ 2.800,00.'),
      );
      expect(first.verified, isTrue);

      final second = await port.execute(
        payload('Cópia fiel do orçamento $_source (8 itens, desconto 2.800,00).'),
      );
      expect(second.verified, isTrue, reason: 'reenvio não pode ser recusado');
      expect(second.data!['quoteNumber'], first.data!['quoteNumber']);
      expect(second.data!['created'], isFalse);
      expect(
        (await repo.listAll())
            .where((q) => q.clientSnapshot.displayName == 'Cliente Smoke Reenvio'),
        hasLength(1),
      );
    });
  }, skip: official.existsSync() ? false : 'banco oficial ausente');
}
