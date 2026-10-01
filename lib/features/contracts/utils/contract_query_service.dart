import '../data/repositories/contract_repository.dart';
import '../models/contract.dart';
import '../models/contract_status.dart';

/// Read-only contract queries for the assistant adapter.
///
/// Mirrors `QuoteQueryService`. Uses [ContractRepository] **read** methods only
/// — never `insert`, `update` or `delete`, and never the Drift DAO directly.
/// List operations reuse [listAll] with mandatory pagination and an explicit
/// hard scan cap.
///
/// CP-4 is read-only: the absence of write methods here is deliberate, not an
/// omission.
class ContractQueryService {
  ContractQueryService(this._repository, {this.maxScan = defaultMaxScan});

  static const int defaultMaxScan = 500;

  final ContractRepository _repository;
  final int maxScan;

  Future<Contract?> findById(String id) => _repository.findById(id);

  Future<List<Contract>> listByQuoteId(String quoteId) =>
      _repository.listByQuoteId(quoteId);

  /// Filtered, sorted, paginated contract page.
  ///
  /// When [id] is set, uses [findById] and ignores list scan.
  Future<ContractQueryPage> query({
    String? id,
    String? number,
    bool numberContains = false,
    ContractStatus? status,
    Set<ContractStatus>? statuses,
    String? quoteId,
    required int offset,
    required int limit,
    String sortField = 'createdAt',
    bool ascending = false,
  }) async {
    final safeOffset = offset < 0 ? 0 : offset;
    final safeLimit = limit < 1 ? 1 : limit;
    final statusSet = {?status, ...?statuses};

    if (id != null && id.trim().isNotEmpty) {
      final contract = await _repository.findById(id.trim());
      final matched = contract == null
          ? const <Contract>[]
          : _matches(
              contract,
              number: number,
              numberContains: numberContains,
              statusSet: statusSet,
              quoteId: quoteId,
            )
          ? [contract]
          : const <Contract>[];
      return ContractQueryPage(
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
            number: number,
            numberContains: numberContains,
            statusSet: statusSet,
            quoteId: quoteId,
          ),
        )
        .toList(growable: false);
    _sortInPlace(matched, sortField: sortField, ascending: ascending);

    final page = matched.skip(safeOffset).take(safeLimit).toList(growable: false);
    return ContractQueryPage(
      items: page,
      totalMatched: matched.length,
      scannedCount: scan.length,
      scanCapped: scanCapped,
    );
  }

  static bool _matches(
    Contract contract, {
    String? number,
    bool numberContains = false,
    required Set<ContractStatus> statusSet,
    String? quoteId,
  }) {
    if (number != null && number.trim().isNotEmpty) {
      final needle = number.trim().toLowerCase();
      final hay = contract.contractNumber.toLowerCase();
      if (numberContains) {
        if (!hay.contains(needle)) return false;
      } else if (hay != needle) {
        return false;
      }
    }
    if (statusSet.isNotEmpty && !statusSet.contains(contract.status)) {
      return false;
    }
    if (quoteId != null && quoteId.trim().isNotEmpty) {
      if (contract.quoteId != quoteId.trim()) return false;
    }
    return true;
  }

  static void _sortInPlace(
    List<Contract> contracts, {
    required String sortField,
    required bool ascending,
  }) {
    int cmp(Contract a, Contract b) {
      switch (sortField) {
        case 'number':
          return a.contractNumber.compareTo(b.contractNumber);
        case 'status':
          return a.status.name.compareTo(b.status.name);
        case 'updatedAt':
          return a.updatedAt.compareTo(b.updatedAt);
        case 'createdAt':
        default:
          return a.createdAt.compareTo(b.createdAt);
      }
    }

    contracts.sort((a, b) => ascending ? cmp(a, b) : cmp(b, a));
  }
}

class ContractQueryPage {
  const ContractQueryPage({
    required this.items,
    required this.totalMatched,
    required this.scannedCount,
    required this.scanCapped,
  });

  final List<Contract> items;
  final int totalMatched;
  final int scannedCount;
  final bool scanCapped;
}
