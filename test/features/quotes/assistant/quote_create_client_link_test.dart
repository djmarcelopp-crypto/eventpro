/// CLIENT LINK — o rascunho nasce ligado ao cadastro quando o nome identifica
/// um único cliente.
///
/// Um orçamento com `sourceClientId` nulo é um beco sem saída: a tela de edição
/// resolve o cliente por id e recusa salvar ("Cliente não encontrado"). Como o
/// assistente cria orçamentos por NOME, este vínculo é o que separa um rascunho
/// editável de um registro morto.
///
/// Regras travadas aqui:
/// * nome exato (sem caixa/acento/espaço extra) de um único cliente → vincula e
///   copia o snapshot completo do cadastro;
/// * nome ausente do cadastro → segue sem vínculo (nada é inventado);
/// * nome ambíguo (dois clientes) → segue sem vínculo (nunca escolhe no escuro);
/// * falha ao listar clientes → segue sem vínculo, sem bloquear a gravação;
/// * nada disso altera itens, preços, desconto ou total.
library;

import 'package:eventpro/features/clients/models/client.dart';
import 'package:eventpro/features/clients/client_type.dart';
import 'package:eventpro/features/clients/data/repositories/client_repository.dart';
import 'package:eventpro/features/quotes/assistant/quote_create_write_port.dart';
import 'package:eventpro/features/quotes/models/quote.dart';
import 'package:eventpro/features/quotes/utils/quote_draft_creation_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../catalog/fakes/fake_catalog_repository.dart';
import '../../clients/fakes/fake_client_repository.dart';
import '../fakes/fake_quote_repository.dart';

class _Clients implements ClientRepository {
  _Clients(List<Client> clients)
    : _inner = FakeClientRepository(initialClients: clients);

  final FakeClientRepository _inner;
  var failListing = false;

  @override
  Future<List<Client>> listAll() async {
    if (failListing) throw StateError('clients unavailable');
    return _inner.listAll();
  }

  @override
  Future<Client?> findById(String id) => _inner.findById(id);

  @override
  Future<void> insert(Client client) => _inner.insert(client);

  @override
  Future<void> update(Client client) => _inner.update(client);

  @override
  Future<void> delete(String id) => _inner.delete(id);
}

Client _client(
  String id,
  String name, {
  ClientType type = ClientType.individual,
  String? tradeName,
  String? document,
  String? phone,
}) => Client(
  id: id,
  createdAt: DateTime(2026, 1, 1),
  type: type,
  name: name,
  tradeName: tradeName,
  document: document,
  phone: phone,
);

void main() {
  var now = DateTime(2026, 10, 20, 11, 0);
  DateTime clock() => now;

  late FakeQuoteRepository quotes;
  late _Clients clients;

  QuoteCreateWritePort buildPort() => QuoteCreateWritePort(
    createDraft: QuoteDraftCreationService(quotes, clock: clock).createDraft,
    readById: quotes.findById,
    listAll: quotes.listAll,
    findCatalogItem: FakeCatalogRepository().findById,
    listClients: clients.listAll,
    clock: clock,
  );

  Map<String, Object?> proposal(String client, {int discount = 0}) => {
    'clientDisplayName': client,
    'items': [
      {
        'name': 'MOVING HEAD 9R',
        'unit': 'Unidade',
        'quantity': 2,
        'unitPriceCents': 10000,
      },
    ],
    if (discount != 0) 'discountCents': discount,
  };

  setUp(() {
    now = DateTime(2026, 10, 20, 11, 0);
    quotes = FakeQuoteRepository();
    clients = _Clients([
      _client(
        'cli-maria',
        'Maria Vitória Oliveira Silva',
        document: '123.456.789-00',
        phone: '(11) 98888-7777',
      ),
      _client(
        'cli-empresa',
        'Opper Produções Ltda',
        type: ClientType.company,
        tradeName: 'Opper Pro',
      ),
      _client('cli-ana-1', 'Ana Souza'),
      _client('cli-ana-2', 'Ana Souza'),
    ]);
  });

  group('vínculo por nome', () {
    test('nome exato de um único cliente vincula e copia o cadastro',
        () async {
      final outcome = await buildPort().execute(proposal('maria vitória oliveira silva'));
      expect(outcome.succeeded, isTrue);

      final created = (await quotes.listAll()).single;
      expect(created.clientSnapshot.sourceClientId, 'cli-maria');
      expect(created.clientSnapshot.document, '12345678900');
      expect(created.clientSnapshot.phone, '11988887777');
      expect(created.clientSnapshot.displayName, 'Maria Vitória Oliveira Silva');
      // O valor da proposta não muda ao vincular.
      expect(created.totalCents, 20000);
    });

    test('nome fantasia também vincula e adota o snapshot do cadastro',
        () async {
      final outcome = await buildPort().execute(proposal('Opper Pro'));
      expect(outcome.succeeded, isTrue);

      final created = (await quotes.listAll()).single;
      expect(created.clientSnapshot.sourceClientId, 'cli-empresa');
      expect(created.clientSnapshot.displayName, 'Opper Pro');
      expect(created.clientSnapshot.legalName, 'Opper Produções Ltda');
    });

    test('cliente fora do cadastro segue sem vínculo', () async {
      final outcome = await buildPort().execute(proposal('Cliente Novo Sem Cadastro'));
      expect(outcome.succeeded, isTrue);

      final created = (await quotes.listAll()).single;
      expect(created.clientSnapshot.sourceClientId, isNull);
      expect(created.clientSnapshot.displayName, 'Cliente Novo Sem Cadastro');
    });

    test('nome ambíguo NÃO escolhe cliente no escuro', () async {
      final outcome = await buildPort().execute(proposal('Ana Souza'));
      expect(outcome.succeeded, isTrue);

      final created = (await quotes.listAll()).single;
      expect(created.clientSnapshot.sourceClientId, isNull);
      expect(created.clientSnapshot.displayName, 'Ana Souza');
    });

    test('falha ao listar clientes não bloqueia a gravação', () async {
      clients.failListing = true;
      final outcome = await buildPort().execute(proposal('Maria Vitória Oliveira Silva'));
      expect(outcome.succeeded, isTrue);

      final created = (await quotes.listAll()).single;
      expect(created.clientSnapshot.sourceClientId, isNull);
    });

    test('sem lista de clientes ligada o comportamento é o anterior', () async {
      final port = QuoteCreateWritePort(
        createDraft: QuoteDraftCreationService(quotes, clock: clock).createDraft,
        readById: quotes.findById,
        listAll: quotes.listAll,
        clock: clock,
      );
      final outcome = await port.execute(proposal('Maria Vitória Oliveira Silva'));
      expect(outcome.succeeded, isTrue);

      final created = (await quotes.listAll()).single;
      expect(created.clientSnapshot.sourceClientId, isNull);
    });

    test('preparação bloqueada por preço não vincula nada nem grava', () async {
      final port = buildPort();
      final preparation = await port.prepare({
        'clientDisplayName': 'Maria Vitória Oliveira Silva',
        'items': [
          {'name': 'Serviço', 'unit': 'Serviço', 'quantity': 1},
        ],
      });
      expect(preparation.canProceed, isFalse);
      expect(await quotes.listAll(), isEmpty);
    });

    test('a proposta lida na preparação já mostra o cliente do cadastro',
        () async {
      final preparation = await buildPort().prepare(
        proposal('Opper Pro', discount: 1000),
      );
      expect(preparation.canProceed, isTrue);
      expect(preparation.summary, contains('"Opper Pro"'));
      expect(preparation.summary, contains('Total: R\$ 190,00'));
    });
  });

  group('clone vinculado é editável', () {
    test('o rascunho relido tem sourceClientId (a tela de edição exige)',
        () async {
      final outcome = await buildPort().execute(
        proposal('Maria Vitória Oliveira Silva', discount: 2000),
      );
      expect(outcome.succeeded, isTrue);

      final Quote clone = (await quotes.listAll()).single;
      final reread = await quotes.findById(clone.id);
      expect(reread!.clientSnapshot.sourceClientId, 'cli-maria');
      expect(reread.discountCents, 2000);
      expect(reread.totalCents, 18000);
    });
  });
}
