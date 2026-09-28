part of '../app_database.dart';

@DriftAccessor(
  tables: [
    OperationalLots,
    LotEquipmentItems,
    LotTeamMembers,
    LotVehicles,
    LotChecklistItems,
  ],
)
class OperationalLotsDao extends DatabaseAccessor<AppDatabase>
    with _$OperationalLotsDaoMixin {
  OperationalLotsDao(super.db);

  /// Persists the full lot graph (lot + equipment + team + vehicles +
  /// checklist) inside a single transaction and returns the definitive
  /// `LOT-YYYY-NNNN` number assigned for [year]. If any step fails the whole
  /// transaction is rolled back — including the number sequence, so the
  /// sequence never advances on failure (same pattern as
  /// [QuotesDao.insertQuoteGraph]).
  Future<String> insertLotGraph({
    required int year,
    required OperationalLotsCompanion lot,
    required List<LotEquipmentItemsCompanion> equipmentItems,
    required List<LotTeamMembersCompanion> teamMembers,
    required List<LotVehiclesCompanion> vehicles,
    required List<LotChecklistItemsCompanion> checklistItems,
  }) {
    return transaction(() async {
      final number = await _nextLotNumber(year);

      await into(operationalLots).insert(lot.copyWith(number: Value(number)));
      for (final item in equipmentItems) {
        await into(lotEquipmentItems).insert(item);
      }
      for (final member in teamMembers) {
        await into(lotTeamMembers).insert(member);
      }
      for (final vehicle in vehicles) {
        await into(lotVehicles).insert(vehicle);
      }
      for (final item in checklistItems) {
        await into(lotChecklistItems).insert(item);
      }

      return number;
    });
  }

  /// Derives the next `LOT-YYYY-NNNN` from the highest existing sequence of
  /// that year. Runs inside [insertLotGraph], so the read+insert is atomic in
  /// SQLite and the `UNIQUE` constraint on `operational_lots.number` is the
  /// final safeguard. No separate sequence table is needed (matching the
  /// invoice numbering pattern).
  Future<String> _nextLotNumber(int year) async {
    final prefix = 'LOT-$year-';
    final rows = await (select(
      operationalLots,
    )..where((row) => row.number.like('$prefix%'))).get();
    var maxSequence = 0;
    for (final row in rows) {
      final suffix = row.number.substring(prefix.length);
      final sequence = int.tryParse(suffix);
      if (sequence != null && sequence > maxSequence) {
        maxSequence = sequence;
      }
    }
    final next = (maxSequence + 1).toString().padLeft(4, '0');
    return '$prefix$next';
  }

  Future<List<OperationalLotRow>> getAllOrdered() {
    return (select(
      operationalLots,
    )..orderBy([(row) => OrderingTerm.asc(row.createdAt)])).get();
  }

  /// Paginated list of lots, newest first. `limit`/`offset` are optional for
  /// callers that do not need paging yet.
  Future<List<OperationalLotRow>> getPage({int? limit, int? offset}) {
    final query = select(operationalLots)
      ..orderBy([
        (row) => OrderingTerm.desc(row.createdAt),
        // Deterministic tie-breaker for rows sharing the same timestamp.
        (row) => OrderingTerm.desc(row.number),
      ]);
    if (limit != null) {
      query.limit(limit, offset: offset ?? 0);
    }
    return query.get();
  }

  /// Total number of lots (used to drive pagination).
  Future<int> countAll() {
    final query = selectOnly(operationalLots)
      ..addColumns([operationalLots.id.count()]);
    return query
        .map((row) => row.read(operationalLots.id.count())!)
        .getSingle();
  }

  Future<OperationalLotRow?> getById(String id) {
    return (select(
      operationalLots,
    )..where((row) => row.id.equals(id))).getSingleOrNull();
  }

  Future<OperationalLotRow?> getByNumber(String number) {
    return (select(
      operationalLots,
    )..where((row) => row.number.equals(number))).getSingleOrNull();
  }

  Future<List<OperationalLotRow>> getAllByQuoteId(String quoteId) {
    return (select(operationalLots)
          ..where((row) => row.quoteId.equals(quoteId))
          ..orderBy([(row) => OrderingTerm.asc(row.createdAt)]))
        .get();
  }

  Future<List<OperationalLotRow>> getAllByStatus(String status) {
    return (select(operationalLots)
          ..where((row) => row.status.equals(status))
          ..orderBy([(row) => OrderingTerm.asc(row.createdAt)]))
        .get();
  }

  /// Paginated list filtered by status, newest first.
  Future<List<OperationalLotRow>> getPageByStatus(
    String status, {
    int? limit,
    int? offset,
  }) {
    final query = select(operationalLots)
      ..where((row) => row.status.equals(status))
      ..orderBy([
        (row) => OrderingTerm.desc(row.createdAt),
        // Deterministic tie-breaker for rows sharing the same timestamp.
        (row) => OrderingTerm.desc(row.number),
      ]);
    if (limit != null) {
      query.limit(limit, offset: offset ?? 0);
    }
    return query.get();
  }

  Future<int> countByStatus(String status) {
    final query = selectOnly(operationalLots)
      ..where(operationalLots.status.equals(status))
      ..addColumns([operationalLots.id.count()]);
    return query
        .map((row) => row.read(operationalLots.id.count())!)
        .getSingle();
  }

  Future<void> insertRow(OperationalLotsCompanion row) {
    return into(operationalLots).insert(row);
  }

  Future<bool> updateRow(OperationalLotsCompanion row) {
    return update(operationalLots).replace(row);
  }

  Future<bool> deleteById(String id) {
    return (delete(
      operationalLots,
    )..where((row) => row.id.equals(id))).go().then((rows) => rows > 0);
  }
}
