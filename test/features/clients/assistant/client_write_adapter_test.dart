import 'package:eventpro/features/clients/assistant/client_write_adapter.dart';
import 'package:eventpro/features/clients/client_type.dart';
import 'package:eventpro/features/clients/models/client.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fakes/fake_client_repository.dart';

Client _client({
  String id = 'c1',
  String name = 'João',
  String? phone,
  String? email,
}) => Client(
  id: id,
  createdAt: DateTime(2026, 10, 5),
  type: ClientType.individual,
  name: name,
  phone: phone,
  email: email,
);

void main() {
  group('FASE 3 — create_client (preview → execute → read-back)', () {
    late FakeClientRepository repository;
    late int writeCalls;

    ClientCreateWritePort buildPort() {
      writeCalls = 0;
      return ClientCreateWritePort(
        create: (draft) async {
          writeCalls++;
          final created = draft.copyWith(id: 'client-new');
          await repository.insert(created);
          return created;
        },
        readById: repository.findById,
      );
    }

    setUp(() {
      repository = FakeClientRepository();
    });

    test('prepare produz preview e NÃO grava nada', () async {
      final port = buildPort();

      final preparation = await port.prepare({'name': 'João da Silva'});

      expect(preparation.canProceed, isTrue);
      expect(preparation.summary, contains('João da Silva'));
      expect(preparation.preview, isNotNull);
      expect(preparation.preview!.operation, 'create_client');
      expect(preparation.preview!.module, 'clients');
      expect(preparation.preview!.changes, contains('Criar cliente João da Silva'));
      expect(writeCalls, 0);
      expect(await repository.listAll(), isEmpty);
    });

    test('sem nome não pode prosseguir e pede o dado que falta', () async {
      final port = buildPort();

      final preparation = await port.prepare({});

      expect(preparation.canProceed, isFalse);
      expect(preparation.question, isNotNull);
      expect(preparation.preview, isNull);
      expect(writeCalls, 0);
    });

    test('execute grava e confirma pelo read-back', () async {
      final port = buildPort();

      final outcome = await port.execute({'name': 'João da Silva'});

      expect(outcome.succeeded, isTrue);
      expect(outcome.verified, isTrue);
      expect(outcome.recordId, 'client-new');
      expect(outcome.data!['name'], 'João da Silva');
      // O registro realmente existe na persistência.
      final persisted = await repository.listAll();
      expect(persisted, hasLength(1));
      expect(persisted.single.name, 'João da Silva');
    });

    test('gravação aceita mas sem read-back NÃO vira sucesso', () async {
      final repository = FakeClientRepository();
      final port = ClientCreateWritePort(
        create: (draft) async {
          // Grava em outra persistência: o read-back não encontra.
          return draft.copyWith(id: 'client-new');
        },
        readById: repository.findById,
      );

      final outcome = await port.execute({'name': 'João'});

      expect(outcome.succeeded, isTrue, reason: 'o ERP pode ter mudado');
      expect(outcome.verified, isFalse, reason: 'sem confirmação real');
      expect(outcome.failureReason, isNotNull);
    });

    test('falha de persistência não vira sucesso', () async {
      final port = ClientCreateWritePort(
        create: (_) async => null,
        readById: repository.findById,
      );

      final outcome = await port.execute({'name': 'João'});

      expect(outcome.succeeded, isFalse);
      expect(outcome.verified, isFalse);
    });
  });

  group('FASE 3 — update_client (locate → execute → read-back)', () {
    late FakeClientRepository repository;

    ClientUpdateWritePort buildPort() => ClientUpdateWritePort(
      readAll: repository.listAll,
      update: (client) async {
        await repository.update(client);
        return true;
      },
      readById: repository.findById,
    );

    setUp(() {
      repository = FakeClientRepository(
        initialClients: [_client(id: 'c1', name: 'João da Silva', phone: '11999')],
      );
    });

    test('resolve o cliente pelo nome e prepara o preview', () async {
      final port = buildPort();

      final preparation = await port.prepare({
        'clientNameContains': 'João',
        'phone': '16999999999',
      });

      expect(preparation.canProceed, isTrue);
      expect(preparation.summary, contains('João da Silva'));
      expect(preparation.preview!.targetId, 'c1');
      expect(preparation.preview!.changes.single, contains('16999999999'));
      // Nada foi gravado ainda.
      final persisted = await repository.findById('c1');
      expect(persisted!.phone, '11999');
    });

    test('cliente inexistente bloqueia com pergunta', () async {
      final port = buildPort();

      final preparation = await port.prepare({
        'clientNameContains': 'Ninguém',
        'phone': '16999999999',
      });

      expect(preparation.canProceed, isFalse);
      expect(preparation.question, isNotNull);
    });

    test('sem campo a alterar não prossegue', () async {
      final port = buildPort();

      final preparation = await port.prepare({'clientNameContains': 'João'});

      expect(preparation.canProceed, isFalse);
    });

    test('execute altera e confirma pelo read-back', () async {
      final port = buildPort();

      final outcome = await port.execute({
        'clientNameContains': 'João',
        'phone': '16999999999',
      });

      expect(outcome.verified, isTrue);
      expect(outcome.recordId, 'c1');
      final persisted = await repository.findById('c1');
      expect(persisted!.phone, '16999999999');
    });

    test('read-back divergente NÃO vira sucesso', () async {
      final port = ClientUpdateWritePort(
        readAll: repository.listAll,
        // Update "some": não persiste de verdade.
        update: (_) async => true,
        readById: repository.findById,
      );

      final outcome = await port.execute({
        'clientNameContains': 'João',
        'phone': '16999999999',
      });

      expect(outcome.succeeded, isTrue);
      expect(outcome.verified, isFalse);
    });
  });
}
