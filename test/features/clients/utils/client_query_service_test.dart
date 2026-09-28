import 'package:eventpro/features/clients/client_type.dart';
import 'package:eventpro/features/clients/models/client.dart';
import 'package:eventpro/features/clients/utils/client_query_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fakes/fake_client_repository.dart';

Client sample({required String id, required String name, DateTime? createdAt}) {
  return Client.fromForm(
    id: id,
    type: ClientType.company,
    name: name,
    tradeName: '$name LTDA',
    createdAt: createdAt ?? DateTime(2026, 1, 1),
  );
}

void main() {
  group('ClientQueryService', () {
    test('query por id usa findById e desconsidera listAll', () async {
      final repo = FakeClientRepository(
        initialClients: [
          sample(id: 'c1', name: 'Ana'),
          sample(id: 'c2', name: 'Bia'),
        ],
      );
      final service = ClientQueryService(repo);

      final page = await service.query(id: 'c2', offset: 0, limit: 10);

      expect(page.items, hasLength(1));
      expect(page.items.single.name, 'Bia');
      expect(page.totalMatched, 1);
      expect(page.scanCapped, isFalse);
    });

    test('filtra por nome contido (inclui tradeName)', () async {
      final repo = FakeClientRepository(
        initialClients: [
          sample(id: 'c1', name: 'Ana Souza'),
          sample(id: 'c2', name: 'Bia Lima'),
          sample(id: 'c3', name: 'Carla'),
        ],
      );
      final service = ClientQueryService(repo);

      final page = await service.query(
        nameContains: 'ana',
        offset: 0,
        limit: 10,
      );

      expect(page.items, hasLength(1));
      expect(page.items.single.name, 'Ana Souza');
    });

    test('pagina e ordena por createdAt descendente por padrão', () async {
      final repo = FakeClientRepository(
        initialClients: [
          sample(
            id: 'c1',
            name: 'Mais antigo',
            createdAt: DateTime(2026, 1, 1),
          ),
          sample(id: 'c2', name: 'Meio', createdAt: DateTime(2026, 2, 1)),
          sample(id: 'c3', name: 'Mais novo', createdAt: DateTime(2026, 3, 1)),
        ],
      );
      final service = ClientQueryService(repo);

      final page = await service.query(offset: 0, limit: 2);

      expect(page.items, hasLength(2));
      expect(page.items.first.name, 'Mais novo');
      expect(page.totalMatched, 3);
    });

    test('respeita o limite de varredura (scanCapped)', () async {
      final clients = [
        for (var i = 0; i < 5; i++) sample(id: 'c$i', name: 'Cliente $i'),
      ];
      final repo = FakeClientRepository(initialClients: clients);
      final service = ClientQueryService(repo, maxScan: 3);

      final page = await service.query(
        nameContains: 'cliente',
        offset: 0,
        limit: 10,
      );

      expect(page.scanCapped, isTrue);
      expect(page.scannedCount, 3);
      expect(page.totalMatched, 3);
      expect(page.items, hasLength(3));
    });

    test('id inexistente retorna página vazia', () async {
      final repo = FakeClientRepository();
      final service = ClientQueryService(repo);

      final page = await service.query(id: 'missing', offset: 0, limit: 10);

      expect(page.items, isEmpty);
      expect(page.totalMatched, 0);
    });
  });
}
