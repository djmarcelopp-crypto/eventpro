// HOMOLOGAÇÃO — identidade e idempotência de orçamentos sobre o BANCO REAL
// (cópia isolada, nunca o original).
//
// Prova, com dados reais, as regras aprovadas pelo Product Owner:
//
//   1. repetir a mesma operação confirmada retoma o orçamento já criado;
//   2. um pedido para outro evento/data cria orçamento independente, mesmo com
//      cliente, itens e valores iguais;
//   3. a idempotência reconhece o rascunho mesmo quando o id dele veio de uma
//      geração anterior e não é reproduzível hoje;
//   4. os orçamentos reais existentes não são alterados nem excluídos.
//
// O caso mais crítico é o (3): o banco real contém um orçamento CRIADO PELO
// AGENTE cujo id (`asst-quote-794ae6993318be35`) foi derivado de `sessionId` +
// token de uso único — impossível de recalcular. Só a resolução por
// equivalência de proposta impede que ele seja duplicado.
//
// Rodar:
//   flutter test test/homologation/quote_identity_real_database_test.dart -r expanded
library;

import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:drift/native.dart';
import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/features/quotes/assistant/quote_create_write_port.dart';
import 'package:eventpro/features/quotes/data/repositories/drift_quote_repository.dart';
import 'package:eventpro/features/quotes/models/quote.dart';
import 'package:eventpro/features/quotes/utils/quote_draft_creation_service.dart';
import 'package:flutter_test/flutter_test.dart';

String _defaultRealDbPath() {
  final home = Platform.environment['HOME'] ?? '';
  return '$home/Library/Containers/com.example.eventpro/Data/Library/'
      'Application Support/com.example.eventpro/eventpro/db/eventpro.sqlite';
}

/// Reconstrói os parâmetros que o assistente enviaria para propor exatamente
/// este orçamento — o caminho inverso do registro persistido.
///
/// É o que o modelo faria ao repetir o pedido: o usuário não digita ids.
Map<String, Object?> _parametersFrom(Quote quote) {
  final event = quote.eventSnapshot;
  final date = event.date;
  return {
    'clientDisplayName': quote.clientSnapshot.displayName,
    'clientType': quote.clientSnapshot.type.name,
    if (event.name != null) 'eventName': event.name,
    if (event.type != null) 'eventType': event.type,
    if (date != null)
      'eventDate': '${date.year.toString().padLeft(4, '0')}-'
          '${date.month.toString().padLeft(2, '0')}-'
          '${date.day.toString().padLeft(2, '0')}',
    if (event.venueName != null) 'venueName': event.venueName,
    if (event.guestCount != null) 'guestCount': event.guestCount,
    if (quote.notes != null) 'notes': quote.notes,
    'items': [
      for (final item in quote.items)
        {
          'name': item.name,
          'unit': item.unit,
          'quantity': item.quantity,
          'unitPriceCents': item.unitPriceCents,
          if (item.catalogItemId != null) 'catalogItemId': item.catalogItemId,
        },
    ],
    'discountCents': quote.discountCents,
    'freightCents': quote.freightCents,
  };
}

/// Impressão digital do conteúdo real, para provar que nada mudou.
List<String> _fingerprint(List<Quote> quotes) {
  final sorted = [...quotes]..sort((a, b) => a.id.compareTo(b.id));
  return [
    for (final quote in sorted)
      '${quote.id}|${quote.number}|${quote.status.name}|${quote.totalCents}|'
          '${quote.clientSnapshot.displayName}|'
          '${quote.items.map((item) => item.name).join(',')}',
  ];
}

void main() {
  final realDbPath =
      Platform.environment['EVENTPRO_REAL_DB'] ?? _defaultRealDbPath();
  final realDb = File(realDbPath);

  group('HOMOLOGAÇÃO — identidade do orçamento sobre o BANCO REAL (cópia)', () {
    late Directory tmp;
    late AppDatabase db;
    late DriftQuoteRepository repo;
    late QuoteCreateWritePort port;
    late List<Quote> realQuotesBefore;
    late String originalHash;

    setUpAll(() {
      originalHash = sha256.convert(realDb.readAsBytesSync()).toString();
    });

    setUp(() async {
      tmp = await Directory.systemTemp.createTemp('quote_identity_real_');
      final copy = File('${tmp.path}/eventpro.sqlite');
      await realDb.copy(copy.path);
      db = AppDatabase(NativeDatabase(copy));
      repo = DriftQuoteRepository(db);

      final service = QuoteDraftCreationService(
        repo,
        clock: () => DateTime(2026, 10, 14, 9, 0),
      );
      port = QuoteCreateWritePort(
        createDraft: service.createDraft,
        readById: repo.findById,
        listAll: repo.listAll,
        clock: () => DateTime(2026, 10, 14, 9, 0),
      );

      realQuotesBefore = await repo.listAll();
    });

    tearDown(() async {
      await db.close();
      if (tmp.existsSync()) {
        await tmp.delete(recursive: true);
      }
    });

    test('1. o orçamento real criado pelo agente NÃO é duplicado', () async {
      final agentQuotes = realQuotesBefore
          .where((quote) => quote.id.startsWith('asst-'))
          .toList();
      expect(
        agentQuotes,
        isNotEmpty,
        reason: 'o banco real deve conter o orçamento criado pelo agente — é '
            'exatamente ele que não pode ser duplicado',
      );
      final real = agentQuotes.first;

      final outcome = await port.execute(_parametersFrom(real));

      expect(outcome.verified, isTrue, reason: outcome.failureReason);
      expect(
        outcome.data!['alreadyExisted'],
        isTrue,
        reason: 'repetir a proposta deve retomar o rascunho existente',
      );
      expect(
        outcome.recordId,
        real.id,
        reason: 'deve resolver para o orçamento real '
            '(${real.number} · ${real.id}), cujo id não é reproduzível hoje',
      );

      final after = await repo.listAll();
      expect(
        after,
        hasLength(realQuotesBefore.length),
        reason: 'nada novo pode ter sido criado',
      );
      expect(_fingerprint(after), _fingerprint(realQuotesBefore));
    });

    test('2. outra data de evento cria orçamento independente', () async {
      final real = realQuotesBefore
          .firstWhere((quote) => quote.id.startsWith('asst-'));

      final outcome = await port.execute({
        ..._parametersFrom(real),
        'eventDate': '2027-05-20',
      });

      expect(outcome.verified, isTrue, reason: outcome.failureReason);
      expect(outcome.data!['created'], isTrue);
      expect(outcome.recordId, isNot(real.id));

      final after = await repo.listAll();
      expect(after, hasLength(realQuotesBefore.length + 1));

      // O novo registro preserva os campos comerciais enviados.
      final created = after.firstWhere((q) => q.id == outcome.recordId);
      expect(created.eventSnapshot.date, DateTime(2027, 5, 20));
      expect(created.clientSnapshot.displayName, real.clientSnapshot.displayName);
      expect(created.eventSnapshot.guestCount, real.eventSnapshot.guestCount);
      expect(created.items.single.unitPriceCents, real.items.single.unitPriceCents);
      expect(created.status.name, 'draft');
    });

    test('3. repetir a proposta nova também não duplica', () async {
      final real = realQuotesBefore
          .firstWhere((quote) => quote.id.startsWith('asst-'));
      final parameters = {..._parametersFrom(real), 'eventDate': '2027-05-20'};

      final first = await port.execute(parameters);
      final second = await port.execute(parameters);

      expect(first.data!['created'], isTrue);
      expect(second.data!['alreadyExisted'], isTrue);
      expect(second.recordId, first.recordId);
      expect(await repo.listAll(), hasLength(realQuotesBefore.length + 1));
    });

    test('4. os orçamentos reais continuam intactos depois de tudo', () async {
      final real = realQuotesBefore
          .firstWhere((quote) => quote.id.startsWith('asst-'));
      await port.execute(_parametersFrom(real));
      await port.execute({..._parametersFrom(real), 'eventDate': '2027-05-20'});

      final after = await repo.listAll();
      for (final before in realQuotesBefore) {
        final still = after.firstWhere((quote) => quote.id == before.id);
        expect(still.number, before.number);
        expect(still.status, before.status);
        expect(still.totalCents, before.totalCents);
        expect(still.clientSnapshot.displayName, before.clientSnapshot.displayName);
        expect(
          still.items.map((item) => item.name).toList(),
          before.items.map((item) => item.name).toList(),
        );
        expect(still.companySnapshot?.logoReference,
            before.companySnapshot?.logoReference);
      }

      // Nenhum orçamento real foi excluído e nenhum aprovado mudou de estado.
      expect(
        after.where((quote) => quote.status.name == 'approved').length,
        realQuotesBefore.where((quote) => quote.status.name == 'approved').length,
      );
    });

    test('5. o arquivo do banco real NUNCA é tocado', () {
      final nowHash = sha256.convert(realDb.readAsBytesSync()).toString();
      expect(
        nowHash,
        originalHash,
        reason: 'a homologação roda sobre uma cópia; o banco real permanece '
            'byte a byte igual',
      );
    });
  }, skip: !realDb.existsSync()
      ? 'Banco real não encontrado em $realDbPath'
      : false);
}
