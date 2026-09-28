import 'package:flutter_test/flutter_test.dart';
import 'package:eventpro/features/clients/client_type.dart';
import 'package:eventpro/features/clients/models/client.dart';
import 'package:eventpro/features/clients/providers/client_list_controller.dart';

Client _client({
  required String id,
  required String name,
  ClientType type = ClientType.individual,
  DateTime? createdAt,
  String? phone,
  String? whatsApp,
  String? email,
  String? document,
  DateTime? birthday,
  String? tradeName,
}) {
  return Client(
    id: id,
    createdAt: createdAt ?? DateTime(2026, 8, 1),
    type: type,
    name: name,
    phone: phone,
    whatsApp: whatsApp,
    email: email,
    document: document,
    birthday: birthday,
    tradeName: tradeName,
  );
}

void main() {
  group('filterClientsByState', () {
    final clients = [
      _client(id: '1', name: 'Ana Souza', type: ClientType.individual),
      _client(
        id: '2',
        name: 'Empresa ABC',
        type: ClientType.company,
        document: '11222333000181',
        email: 'contato@empresaabc.com.br',
        phone: '6732321234',
      ),
      _client(id: '3', name: 'Bruna Lima', type: ClientType.individual),
    ];

    test('match por nome com acento/caixa ignorados', () {
      final state = const ClientListUiState(query: 'ana souza');
      final result = filterClientsByState(clients, state);
      expect(result.map((c) => c.id), ['1']);
    });

    test('match por e-mail', () {
      final state = const ClientListUiState(query: 'EMPRESAABC.COM');
      final result = filterClientsByState(clients, state);
      expect(result.map((c) => c.id), ['2']);
    });

    test('match por dígitos do CNPJ', () {
      final state = const ClientListUiState(query: '11222333000181');
      final result = filterClientsByState(clients, state);
      expect(result.map((c) => c.id), ['2']);
    });

    test('match por dígitos do telefone', () {
      final state = const ClientListUiState(query: '6732321234');
      final result = filterClientsByState(clients, state);
      expect(result.map((c) => c.id), ['2']);
    });

    test('filtro por tipo Pessoa Física', () {
      final state = const ClientListUiState(typeFilter: ClientType.individual);
      final result = filterClientsByState(clients, state);
      expect(result.map((c) => c.id), ['1', '3']);
    });

    test('filtro por tipo Pessoa Jurídica', () {
      final state = const ClientListUiState(typeFilter: ClientType.company);
      final result = filterClientsByState(clients, state);
      expect(result.map((c) => c.id), ['2']);
    });

    test('busca vazia retorna todos', () {
      final result = filterClientsByState(clients, const ClientListUiState());
      expect(result.length, 3);
    });
  });

  group('sortClients', () {
    test('ordena por nome (case-insensitive)', () {
      final clients = [
        _client(id: '1', name: 'bruna', type: ClientType.individual),
        _client(id: '2', name: 'Ana', type: ClientType.individual),
        _client(id: '3', name: 'caio', type: ClientType.individual),
      ];
      final result = sortClients(clients, ClientListSort.name);
      expect(result.map((c) => c.name), ['Ana', 'bruna', 'caio']);
    });
  });

  group('recentClientsOf', () {
    test('retorna os 3 mais recentes por createdAt', () {
      final clients = [
        _client(id: '1', name: 'Antiga', createdAt: DateTime(2026, 1, 1)),
        _client(id: '2', name: 'Nova', createdAt: DateTime(2026, 8, 10)),
        _client(id: '3', name: 'Meio', createdAt: DateTime(2026, 5, 1)),
        _client(id: '4', name: 'Nova2', createdAt: DateTime(2026, 8, 12)),
      ];
      final result = recentClientsOf(clients);
      expect(result.map((c) => c.name), ['Nova2', 'Nova', 'Meio']);
    });
  });

  group('isBirthdayToday', () {
    test('considera apenas dia + mês, ignorando o ano', () {
      expect(
        isBirthdayToday(DateTime(2000, 8, 15), DateTime(2026, 8, 15)),
        isTrue,
      );
      expect(
        isBirthdayToday(DateTime(1990, 8, 15), DateTime(2027, 8, 15)),
        isTrue,
      );
    });

    test('retorna false quando dia ou mês diferem', () {
      expect(
        isBirthdayToday(DateTime(2000, 8, 15), DateTime(2026, 8, 16)),
        isFalse,
      );
      expect(
        isBirthdayToday(DateTime(2000, 7, 15), DateTime(2026, 8, 15)),
        isFalse,
      );
    });

    test('retorna false quando não há birthday', () {
      expect(isBirthdayToday(null, DateTime(2026, 8, 15)), isFalse);
    });
  });

  group('birthdayClientsOf', () {
    test('retorna somente aniversariantes do mês, ordenados por dia', () {
      final clients = [
        _client(
          id: '1',
          name: 'Janeiro',
          type: ClientType.individual,
          birthday: DateTime(1990, 1, 10),
        ),
        _client(
          id: '2',
          name: 'Agosto 05',
          type: ClientType.individual,
          birthday: DateTime(1991, 8, 5),
        ),
        _client(
          id: '3',
          name: 'Agosto 20',
          type: ClientType.individual,
          birthday: DateTime(1992, 8, 20),
        ),
      ];
      final now = DateTime(2026, 8, 14);
      final result = birthdayClientsOf(clients, now);
      expect(result.map((c) => c.name), ['Agosto 05', 'Agosto 20']);
    });

    test('retorna vazio quando não há aniversariantes no mês', () {
      final clients = [
        _client(
          id: '1',
          name: 'Janeiro',
          type: ClientType.individual,
          birthday: DateTime(1990, 1, 10),
        ),
      ];
      final result = birthdayClientsOf(clients, DateTime(2026, 8, 14));
      expect(result, isEmpty);
    });

    test('ignora clientes sem birthday', () {
      final clients = [
        _client(id: '1', name: 'Sem data', type: ClientType.individual),
      ];
      final result = birthdayClientsOf(clients, DateTime(2026, 8, 14));
      expect(result, isEmpty);
    });

    test('15/08/2000 é aniversariante em 15/08/2026 (ano ignorado)', () {
      final clients = [
        _client(
          id: 'ana',
          name: 'Ana Souza',
          type: ClientType.individual,
          birthday: DateTime(2000, 8, 15),
        ),
      ];
      final result = birthdayClientsOf(clients, DateTime(2026, 8, 15));
      expect(result.map((c) => c.id), ['ana']);
    });

    test(
      '15/08/2000 é aniversariante em 20/08/2026 (dia diferente, mês igual)',
      () {
        final clients = [
          _client(
            id: 'ana',
            name: 'Ana Souza',
            type: ClientType.individual,
            birthday: DateTime(2000, 8, 15),
          ),
        ];
        final result = birthdayClientsOf(clients, DateTime(2026, 8, 20));
        expect(result.map((c) => c.id), ['ana']);
      },
    );

    test('15/08/2000 NÃO é aniversariante em 15/09/2026', () {
      final clients = [
        _client(
          id: 'ana',
          name: 'Ana Souza',
          type: ClientType.individual,
          birthday: DateTime(2000, 8, 15),
        ),
      ];
      final result = birthdayClientsOf(clients, DateTime(2026, 9, 15));
      expect(result, isEmpty);
    });

    test('o ano de nascimento nunca interfere no mês', () {
      final clients = [
        for (var year = 1950; year <= 2020; year += 10)
          _client(
            id: 'y$year',
            name: 'Nascido $year',
            type: ClientType.individual,
            birthday: DateTime(year, 8, 15),
          ),
      ];
      final result = birthdayClientsOf(clients, DateTime(2026, 8, 15));
      expect(result.length, 8);
      expect(result.map((c) => c.id), [
        'y1950',
        'y1960',
        'y1970',
        'y1980',
        'y1990',
        'y2000',
        'y2010',
        'y2020',
      ]);
    });
  });

  group('featuredClientsOf', () {
    test('une recentes e aniversariantes sem duplicar', () {
      final clients = [
        _client(
          id: '1',
          name: 'Recente e aniversariante',
          type: ClientType.individual,
          createdAt: DateTime(2026, 8, 12),
          birthday: DateTime(1990, 8, 3),
        ),
        _client(
          id: '2',
          name: 'Só recente',
          type: ClientType.individual,
          createdAt: DateTime(2026, 8, 13),
        ),
      ];
      final now = DateTime(2026, 8, 14);
      final result = featuredClientsOf(clients, now);
      expect(result.map((c) => c.id), ['2', '1']);
    });
  });

  group('computeClientListView', () {
    test('pagina os clientes respeitando pageSize', () {
      // 3 recentes (destaque) + 9 antigos → pool completo de 12 → 2 páginas.
      final clients = [
        for (var i = 0; i < 3; i++)
          _client(
            id: 'r$i',
            name: 'Recente $i',
            type: ClientType.individual,
            createdAt: DateTime(2026, 8, 10 + i),
          ),
        for (var i = 0; i < 9; i++)
          _client(
            id: 'o$i',
            name: 'Antigo $i',
            type: ClientType.individual,
            createdAt: DateTime(2026, 1, 1).add(Duration(days: i)),
          ),
      ];
      final state = const ClientListUiState(page: 1);
      final view = computeClientListView(clients: clients, state: state);

      expect(view.pageItems.length, 4);
      expect(view.totalFiltered, 12);
      expect(view.totalPages, 2);
    });

    test('TODOS OS CLIENTES inclui a lista completa mesmo com destaques', () {
      final clients = [
        for (var i = 0; i < 3; i++)
          _client(
            id: 'r$i',
            name: 'Recente $i',
            type: ClientType.individual,
            createdAt: DateTime(2026, 8, 10 + i),
          ),
        _client(
          id: 'o1',
          name: 'Outro',
          type: ClientType.individual,
          createdAt: DateTime(2026, 1, 1),
        ),
      ];
      final view = computeClientListView(
        clients: clients,
        state: const ClientListUiState(),
      );

      expect(view.showHighlights, isTrue);
      expect(view.recent.map((c) => c.id), ['r2', 'r1', 'r0']);
      // A lista completa (ordenada por nome) inclui todos, inclusive os
      // clientes que também aparecem nas seções de destaque.
      expect(view.pageItems.map((c) => c.id), ['o1', 'r0', 'r1', 'r2']);
      expect(view.totalFiltered, 4);
    });

    test('mostra destaques mesmo quando todos os clientes são destaque', () {
      final only = _client(
        id: 'only',
        name: 'Único',
        type: ClientType.individual,
        createdAt: DateTime(2026, 8, 13),
      );
      final view = computeClientListView(
        clients: [only],
        state: const ClientListUiState(),
      );

      expect(view.showHighlights, isTrue);
      expect(view.recent.map((c) => c.id), ['only']);
      expect(view.pageItems.map((c) => c.id), ['only']);
      expect(view.totalFiltered, 1);
    });

    test('cliente recente e aniversariante aparece nos dois painéis', () {
      // Cenário real do PO: poucos clientes, todos recentes, um deles com
      // aniversário hoje. A seção "ANIVERSARIANTES DO MÊS" não pode esvaziar
      // por causa da deduplicação com "ÚLTIMOS CADASTRADOS".
      final now = DateTime(2026, 8, 15);
      final clients = [
        _client(
          id: 'testanderson',
          name: 'TESTANDERSON',
          type: ClientType.individual,
          createdAt: DateTime(2026, 8, 15, 15, 42),
          birthday: DateTime(2012, 8, 15),
        ),
        _client(
          id: 'teste',
          name: 'Teste',
          type: ClientType.individual,
          createdAt: DateTime(2026, 8, 14, 23, 32),
        ),
        _client(
          id: 'ana',
          name: 'Ana Souza',
          type: ClientType.individual,
          createdAt: DateTime(2026, 8, 14, 17, 0),
          birthday: DateTime(2000, 8, 15),
        ),
      ];
      final view = computeClientListView(
        clients: clients,
        state: const ClientListUiState(),
        now: now,
      );

      expect(view.recent.map((c) => c.id), ['testanderson', 'teste', 'ana']);
      // Ana Souza é aniversariante do mês e aparece em ANIVERSARIANTES DO MÊS.
      expect(view.birthday.map((c) => c.id), contains('ana'));
      expect(view.birthday.map((c) => c.id), contains('testanderson'));
      // A união deduplicada mantém exatamente os clientes únicos.
      expect(view.featured.map((c) => c.id), ['testanderson', 'teste', 'ana']);
      expect(view.pageItems.map((c) => c.id), ['ana', 'testanderson', 'teste']);
    });

    test('aniversário exatamente hoje recebe estado "Hoje"', () {
      final now = DateTime(2026, 8, 15);
      final ana = _client(
        id: 'ana',
        name: 'Ana Souza',
        type: ClientType.individual,
        birthday: DateTime(2000, 8, 15),
      );
      expect(isBirthdayToday(ana.birthday, now), isTrue);

      final view = computeClientListView(
        clients: [ana],
        state: const ClientListUiState(),
        now: now,
      );
      expect(view.birthday.map((c) => c.id), ['ana']);
    });

    test('com filtro ativo não exclui destaques e mostra resultados', () {
      final recent = _client(
        id: 'r1',
        name: 'Recente',
        type: ClientType.individual,
        createdAt: DateTime(2026, 8, 13),
      );
      final other = _client(
        id: 'o1',
        name: 'Outro',
        type: ClientType.company,
        createdAt: DateTime(2026, 1, 1),
      );
      final clients = [recent, other];
      final view = computeClientListView(
        clients: clients,
        state: const ClientListUiState(typeFilter: ClientType.company),
      );

      expect(view.showHighlights, isFalse);
      expect(view.pageItems.map((c) => c.id), ['o1']);
      expect(view.totalFiltered, 1);
    });

    test('filtro de busca sem resultados retorna lista vazia', () {
      final clients = [
        _client(id: '1', name: 'Ana', type: ClientType.individual),
      ];
      final view = computeClientListView(
        clients: clients,
        state: const ClientListUiState(query: 'inexistente'),
      );

      expect(view.pageItems, isEmpty);
      expect(view.totalFiltered, 0);
      expect(view.totalPages, 0);
    });
  });
}
