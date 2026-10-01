import '../data/repositories/operational_lot_repository.dart';
import '../models/operational_lot.dart';
import '../models/operational_lot_status.dart';

/// One allowlisted operational-lot read row for the assistant stack.
///
/// Only fields that may reach the LLM live here — never the ERP id, the
/// originating `quoteId`, the responsible team-member id or the internal notes.
class OperationalLotQueryItem {
  const OperationalLotQueryItem({required this.lot});

  final OperationalLot lot;

  String get displayName => lot.number;
}

/// Read-only operational-lot page — deterministic and bounded.
class OperationalLotQueryPage {
  const OperationalLotQueryPage({
    required this.items,
    required this.totalMatched,
    required this.scannedCount,
    required this.scanCapped,
  });

  final List<OperationalLotQueryItem> items;
  final int totalMatched;
  final int scannedCount;
  final bool scanCapped;
}

/// Read-only structured operational-lot queries for the assistant adapter.
///
/// Mirrors `ContractQueryService`. Uses [OperationalLotRepository] **read**
/// methods only — never `insert`, `update`, `delete` or `createLot`, and never
/// the Drift DAO directly. List operations reuse [listAll] with mandatory
/// pagination and an explicit hard scan cap.
///
/// CP-5 is read-only: the absence of write methods here is deliberate, not an
/// omission. The assistant never creates a lot, advances its status, registers
/// a movement or closes a checklist from the conversation.
class OperationalLotQueryService {
  OperationalLotQueryService(this._repository, {this.maxScan = defaultMaxScan});

  static const int defaultMaxScan = 500;

  final OperationalLotRepository _repository;
  final int maxScan;

  Future<OperationalLot?> findById(String id) => _repository.findById(id);

  Future<OperationalLot?> findByNumber(String number) =>
      _repository.findByNumber(number);

  Future<List<OperationalLot>> listByQuoteId(String quoteId) =>
      _repository.listByQuoteId(quoteId);

  /// Filtered, sorted, paginated operational-lot page.
  ///
  /// When [id] is set, uses [findById] and ignores the list scan.
  Future<OperationalLotQueryPage> query({
    String? id,
    String? number,
    bool numberContains = false,
    OperationalLotStatus? status,
    Set<OperationalLotStatus>? statuses,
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
      final lot = await _repository.findById(id.trim());
      final matched = lot == null
          ? const <OperationalLot>[]
          : _matches(
                  lot,
                  number: number,
                  numberContains: numberContains,
                  statusSet: statusSet,
                  quoteId: quoteId,
                )
                ? [lot]
                : const <OperationalLot>[];
      return OperationalLotQueryPage(
        items: [for (final item in matched) OperationalLotQueryItem(lot: item)],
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
          (lot) => _matches(
            lot,
            number: number,
            numberContains: numberContains,
            statusSet: statusSet,
            quoteId: quoteId,
          ),
        )
        .toList(growable: false);
    _sortInPlace(matched, sortField: sortField, ascending: ascending);

    final page = matched
        .skip(safeOffset)
        .take(safeLimit)
        .toList(growable: false);

    return OperationalLotQueryPage(
      items: [for (final lot in page) OperationalLotQueryItem(lot: lot)],
      totalMatched: matched.length,
      scannedCount: scan.length,
      scanCapped: scanCapped,
    );
  }

  static bool _matches(
    OperationalLot lot, {
    String? number,
    bool numberContains = false,
    required Set<OperationalLotStatus> statusSet,
    String? quoteId,
  }) {
    if (number != null && number.trim().isNotEmpty) {
      final needle = number.trim().toLowerCase();
      final hay = lot.number.toLowerCase();
      if (numberContains) {
        if (!hay.contains(needle)) return false;
      } else if (hay != needle) {
        return false;
      }
    }
    if (statusSet.isNotEmpty && !statusSet.contains(lot.status)) {
      return false;
    }
    if (quoteId != null && quoteId.trim().isNotEmpty) {
      if (lot.quoteId != quoteId.trim()) return false;
    }
    return true;
  }

  static void _sortInPlace(
    List<OperationalLot> lots, {
    required String sortField,
    required bool ascending,
  }) {
    int cmp(OperationalLot a, OperationalLot b) {
      switch (sortField) {
        case 'number':
          return a.number.compareTo(b.number);
        case 'status':
          return a.status.name.compareTo(b.status.name);
        case 'eventDate':
          final aDate = a.eventDate;
          final bDate = b.eventDate;
          if (aDate == null && bDate == null) return 0;
          if (aDate == null) return 1;
          if (bDate == null) return -1;
          return aDate.compareTo(bDate);
        case 'updatedAt':
          return a.updatedAt.compareTo(b.updatedAt);
        case 'createdAt':
        default:
          return a.createdAt.compareTo(b.createdAt);
      }
    }

    lots.sort((a, b) => ascending ? cmp(a, b) : cmp(b, a));
  }
}
