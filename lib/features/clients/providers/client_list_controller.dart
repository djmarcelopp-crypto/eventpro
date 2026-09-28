import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../client_type.dart';
import '../models/client.dart';
import '../utils/client_search_matcher.dart';
import 'clients_provider.dart';

/// Sorting options available on the clients list screen.
enum ClientListSort { name }

/// UI state driving the clients list screen.
class ClientListUiState {
  const ClientListUiState({
    this.query = '',
    this.typeFilter,
    this.sort = ClientListSort.name,
    this.page = 0,
  });

  final String query;
  final ClientType? typeFilter;
  final ClientListSort sort;
  final int page;

  static const int pageSize = 8;

  bool get hasActiveFilters => query.trim().isNotEmpty || typeFilter != null;

  ClientListUiState copyWith({
    String? query,
    ClientType? typeFilter,
    bool clearTypeFilter = false,
    ClientListSort? sort,
    int? page,
  }) {
    return ClientListUiState(
      query: query ?? this.query,
      typeFilter: clearTypeFilter ? null : (typeFilter ?? this.typeFilter),
      sort: sort ?? this.sort,
      page: page ?? this.page,
    );
  }
}

class ClientListController extends Notifier<ClientListUiState> {
  @override
  ClientListUiState build() => const ClientListUiState();

  void setQuery(String value) {
    state = state.copyWith(query: value, page: 0);
  }

  void setTypeFilter(ClientType? value) {
    state = state.copyWith(
      typeFilter: value,
      clearTypeFilter: value == null,
      page: 0,
    );
  }

  void setSort(ClientListSort value) {
    state = state.copyWith(sort: value, page: 0);
  }

  void nextPage() {
    final totalPages = _totalPages();
    if (state.page + 1 < totalPages) {
      state = state.copyWith(page: state.page + 1);
    }
  }

  void previousPage() {
    if (state.page > 0) {
      state = state.copyWith(page: state.page - 1);
    }
  }

  int _totalPages() {
    final filtered = filterClientsByState(ref.read(clientsProvider), state);
    if (filtered.isEmpty) {
      return 0;
    }
    return (filtered.length / ClientListUiState.pageSize).ceil();
  }
}

final clientListControllerProvider =
    NotifierProvider<ClientListController, ClientListUiState>(
      ClientListController.new,
    );

/// Applies the query + type filter (no sorting or pagination).
List<Client> filterClientsByState(
  List<Client> clients,
  ClientListUiState state,
) {
  final query = state.query.trim();
  return clients.where((client) {
    final matchesQuery = clientMatchesQuery(client, query);
    final matchesType = clientMatchesType(client, state.typeFilter);
    return matchesQuery && matchesType;
  }).toList();
}

/// Sorts clients according to the selected option.
List<Client> sortClients(List<Client> clients, ClientListSort sort) {
  final sorted = [...clients];
  switch (sort) {
    case ClientListSort.name:
      sorted.sort(
        (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
      );
  }
  return sorted;
}

/// Latest registered clients (used by the "ÚLTIMOS CADASTROS" section).
List<Client> recentClientsOf(List<Client> clients) {
  final sorted = [...clients]
    ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  return sorted.take(3).toList();
}

/// Whether [birthday] falls on [now]'s day and month.
///
/// Only day + month are compared — the birth year is intentionally ignored.
bool isBirthdayToday(DateTime? birthday, DateTime now) {
  if (birthday == null) {
    return false;
  }
  return birthday.day == now.day && birthday.month == now.month;
}

/// Clients whose birthday falls in [now]'s month, ordered by day.
///
/// Only the month is considered — the birth year is ignored, so a client born
/// on 15/08/2000 is still an "Aniversariante do mês" on 15/08/2026.
List<Client> birthdayClientsOf(List<Client> clients, DateTime now) {
  final birthdays =
      clients
          .where(
            (client) =>
                client.birthday != null && client.birthday!.month == now.month,
          )
          .toList()
        ..sort((a, b) => a.birthday!.day.compareTo(b.birthday!.day));
  return birthdays;
}

/// Deduplicated union of the highlight sections (recent + birthday).
List<Client> featuredClientsOf(List<Client> clients, DateTime now) {
  final seen = <String>{};
  return <Client>[
    for (final client in [
      ...recentClientsOf(clients),
      ...birthdayClientsOf(clients, now),
    ])
      if (seen.add(client.id)) client,
  ];
}

/// Immutable derived data used by the clients list screen.
///
/// All sections, filters, sorting and pagination are computed in a single
/// pass over the real database data, keeping the widget build simple and the
/// logic unit-testable without a widget tree.
class ClientListView {
  const ClientListView({
    required this.pageItems,
    required this.totalFiltered,
    required this.totalPages,
    required this.recent,
    required this.birthday,
    required this.featured,
    required this.showHighlights,
  });

  /// Clients of the current page ("TODOS OS CLIENTES").
  final List<Client> pageItems;

  /// Total of clients in the "TODOS OS CLIENTES" pool, before pagination.
  final int totalFiltered;

  /// Total page count for the active filters.
  final int totalPages;

  /// Latest registered clients ("ÚLTIMOS CADASTRADOS").
  final List<Client> recent;

  /// Birthday clients of the current month ("ANIVERSARIANTES DO MÊS").
  final List<Client> birthday;

  /// Deduplicated union of the highlight sections.
  final List<Client> featured;

  /// Whether the highlight sections should be rendered.
  final bool showHighlights;
}

/// Computes every derived list shown by the clients screen.
///
/// [now] is injectable for deterministic tests; production uses the current
/// date/time.
ClientListView computeClientListView({
  required List<Client> clients,
  required ClientListUiState state,
  DateTime? now,
}) {
  final referenceNow = now ?? DateTime.now();

  final recent = recentClientsOf(clients);
  final birthday = birthdayClientsOf(clients, referenceNow);
  // A client that is both recently registered and a birthday of the month
  // appears in both highlight panels — they are distinct pieces of
  // information. featuredClientsOf dedupes the union for consumers that need
  // a single list.
  final featured = featuredClientsOf(clients, referenceNow);

  final showHighlights = !state.hasActiveFilters;

  final filtered = filterClientsByState(clients, state);
  final sorted = sortClients(filtered, state.sort);

  // "TODOS OS CLIENTES" always presents the full sorted list. The highlight
  // sections (recent/birthday) are an overview rendered on top of the
  // complete list, mirroring the approved reference (its counter equals the
  // total number of clients).
  final pool = sorted;

  final totalFiltered = pool.length;
  final totalPages = totalFiltered == 0
      ? 0
      : (totalFiltered / ClientListUiState.pageSize).ceil();

  final start = state.page * ClientListUiState.pageSize;
  final end = (start + ClientListUiState.pageSize).clamp(0, pool.length);
  final pageItems = start >= pool.length
      ? const <Client>[]
      : pool.sublist(start, end);

  return ClientListView(
    pageItems: pageItems,
    totalFiltered: totalFiltered,
    totalPages: totalPages,
    recent: recent,
    birthday: birthday,
    featured: featured,
    showHighlights: showHighlights,
  );
}
