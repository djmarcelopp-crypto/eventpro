import '../data/repositories/client_repository.dart';
import '../models/client.dart';

/// Read-only client queries for the assistant adapter.
///
/// Uses [ClientRepository] only — never DAO. List operations reuse [listAll]
/// with mandatory pagination and an explicit hard scan cap.
class ClientQueryService {
  ClientQueryService(this._repository, {this.maxScan = defaultMaxScan});

  static const int defaultMaxScan = 500;

  final ClientRepository _repository;
  final int maxScan;

  Future<Client?> findById(String id) => _repository.findById(id);

  /// Filtered, sorted, paginated client page.
  ///
  /// When [id] is set, uses [findById] and ignores list scan.
  Future<ClientQueryPage> query({
    String? id,
    String? nameContains,
    String? phoneDigitsEquals,
    String? whatsappDigitsEquals,
    required int offset,
    required int limit,
    String sortField = 'createdAt',
    bool ascending = false,
  }) async {
    final safeOffset = offset < 0 ? 0 : offset;
    final safeLimit = limit < 1 ? 1 : limit;

    if (id != null && id.trim().isNotEmpty) {
      final client = await _repository.findById(id.trim());
      final matched = client == null
          ? const <Client>[]
          : _matches(
              client,
              nameContains: nameContains,
              phoneDigitsEquals: phoneDigitsEquals,
              whatsappDigitsEquals: whatsappDigitsEquals,
            )
          ? [client]
          : const <Client>[];
      return ClientQueryPage(
        items: matched,
        totalMatched: matched.length,
        scannedCount: matched.length,
        scanCapped: false,
      );
    }

    final all = await _repository.listAll();
    final scanCapped = all.length > maxScan;
    final scan = scanCapped ? all.take(maxScan).toList(growable: false) : all;

    final matched = scan
        .where(
          (c) => _matches(
            c,
            nameContains: nameContains,
            phoneDigitsEquals: phoneDigitsEquals,
            whatsappDigitsEquals: whatsappDigitsEquals,
          ),
        )
        .toList(growable: false);
    _sortInPlace(matched, sortField: sortField, ascending: ascending);

    final page = matched
        .skip(safeOffset)
        .take(safeLimit)
        .toList(growable: false);
    return ClientQueryPage(
      items: page,
      totalMatched: matched.length,
      scannedCount: scan.length,
      scanCapped: scanCapped,
    );
  }

  static bool _matches(
    Client client, {
    String? nameContains,
    String? phoneDigitsEquals,
    String? whatsappDigitsEquals,
  }) {
    if (nameContains != null && nameContains.trim().isNotEmpty) {
      final needle = nameContains.trim().toLowerCase();
      final tradeName = client.tradeName?.trim().toLowerCase();
      final nameMatch =
          client.name.toLowerCase().contains(needle) ||
          (tradeName != null && tradeName.contains(needle));
      if (!nameMatch) return false;
    }
    if (phoneDigitsEquals != null && phoneDigitsEquals.isNotEmpty) {
      if (!_phoneMatches(client.phone, phoneDigitsEquals)) return false;
    }
    if (whatsappDigitsEquals != null && whatsappDigitsEquals.isNotEmpty) {
      if (!_phoneMatches(client.whatsApp, whatsappDigitsEquals)) return false;
    }
    return true;
  }

  /// Match determinístico de telefone: dígitos idênticos ou o telefone do
  /// cliente como sufixo do wa_id (cobre o prefixo de país `55`).
  static bool _phoneMatches(String? stored, String needle) {
    if (stored == null || stored.isEmpty) return false;
    if (stored == needle) return true;
    if (needle.length > stored.length &&
        needle.endsWith(stored) &&
        needle.length - stored.length <= 2) {
      return true;
    }
    return false;
  }

  static void _sortInPlace(
    List<Client> clients, {
    required String sortField,
    required bool ascending,
  }) {
    int cmp(Client a, Client b) {
      switch (sortField) {
        case 'name':
          return a.name.toLowerCase().compareTo(b.name.toLowerCase());
        case 'createdAt':
        default:
          return a.createdAt.compareTo(b.createdAt);
      }
    }

    clients.sort((a, b) => ascending ? cmp(a, b) : cmp(b, a));
  }
}

class ClientQueryPage {
  const ClientQueryPage({
    required this.items,
    required this.totalMatched,
    required this.scannedCount,
    required this.scanCapped,
  });

  final List<Client> items;
  final int totalMatched;
  final int scannedCount;
  final bool scanCapped;
}
