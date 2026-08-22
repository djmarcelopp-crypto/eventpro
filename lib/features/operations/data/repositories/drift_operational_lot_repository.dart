import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/features/operations/data/mappers/lot_checklist_item_mapper.dart';
import 'package:eventpro/features/operations/data/mappers/lot_equipment_item_mapper.dart';
import 'package:eventpro/features/operations/data/mappers/lot_team_member_mapper.dart';
import 'package:eventpro/features/operations/data/mappers/lot_vehicle_mapper.dart';
import 'package:eventpro/features/operations/data/mappers/operational_lot_mapper.dart';
import 'package:eventpro/features/operations/data/repositories/operational_lot_repository.dart';
import 'package:eventpro/features/operations/models/lot_checklist_item.dart';
import 'package:eventpro/features/operations/models/lot_equipment_item.dart';
import 'package:eventpro/features/operations/models/lot_team_member.dart';
import 'package:eventpro/features/operations/models/lot_vehicle.dart';
import 'package:eventpro/features/operations/models/operational_lot.dart';
import 'package:eventpro/features/operations/models/operational_lot_status.dart';

/// Drift-backed persistence for [OperationalLot]. No business rules.
class DriftOperationalLotRepository implements OperationalLotRepository {
  DriftOperationalLotRepository(this._database);

  final AppDatabase _database;

  @override
  Future<List<OperationalLot>> listAll() async {
    final rows = await _database.operationalLotsDao.getAllOrdered();
    return rows.map(OperationalLotMapper.toDomain).toList(growable: false);
  }

  /// Paginated list, newest first. `limit`/`offset` are optional for callers
  /// that do not need paging yet (providers/UI may refine the API contract).
  Future<List<OperationalLot>> listPage({
    int? limit,
    int? offset,
  }) async {
    final rows = await _database.operationalLotsDao.getPage(
      limit: limit,
      offset: offset,
    );
    return rows.map(OperationalLotMapper.toDomain).toList(growable: false);
  }

  /// Total number of lots (drives pagination).
  Future<int> countAll() {
    return _database.operationalLotsDao.countAll();
  }

  @override
  Future<OperationalLot?> findById(String id) async {
    final row = await _database.operationalLotsDao.getById(id);
    if (row == null) {
      return null;
    }
    return OperationalLotMapper.toDomain(row);
  }

  @override
  Future<OperationalLot?> findByNumber(String number) async {
    final row = await _database.operationalLotsDao.getByNumber(number);
    if (row == null) {
      return null;
    }
    return OperationalLotMapper.toDomain(row);
  }

  @override
  Future<List<OperationalLot>> listByQuoteId(String quoteId) async {
    final rows = await _database.operationalLotsDao.getAllByQuoteId(quoteId);
    return rows.map(OperationalLotMapper.toDomain).toList(growable: false);
  }

  @override
  Future<List<OperationalLot>> listByStatus(
    OperationalLotStatus status,
  ) async {
    final rows = await _database.operationalLotsDao.getAllByStatus(status.name);
    return rows.map(OperationalLotMapper.toDomain).toList(growable: false);
  }

  /// Paginated list filtered by status, newest first.
  Future<List<OperationalLot>> listPageByStatus(
    OperationalLotStatus status, {
    int? limit,
    int? offset,
  }) async {
    final rows = await _database.operationalLotsDao.getPageByStatus(
      status.name,
      limit: limit,
      offset: offset,
    );
    return rows.map(OperationalLotMapper.toDomain).toList(growable: false);
  }

  /// Number of lots in the given status.
  Future<int> countByStatus(OperationalLotStatus status) {
    return _database.operationalLotsDao.countByStatus(status.name);
  }

  @override
  Future<void> insert(OperationalLot lot) async {
    await _database.operationalLotsDao.insertRow(
      OperationalLotMapper.toInsertCompanion(lot),
    );
  }

  @override
  Future<OperationalLot> createLot({
    required int year,
    required OperationalLot lot,
    required List<LotEquipmentItem> equipmentItems,
    required List<LotTeamMember> teamMembers,
    required List<LotVehicle> vehicles,
    required List<LotChecklistItem> checklistItems,
  }) async {
    final number = await _database.operationalLotsDao.insertLotGraph(
      year: year,
      lot: OperationalLotMapper.toInsertCompanion(lot),
      equipmentItems: equipmentItems
          .map(LotEquipmentItemMapper.toInsertCompanion)
          .toList(growable: false),
      teamMembers: teamMembers
          .map(LotTeamMemberMapper.toInsertCompanion)
          .toList(growable: false),
      vehicles: vehicles
          .map(LotVehicleMapper.toInsertCompanion)
          .toList(growable: false),
      checklistItems: checklistItems
          .map(LotChecklistItemMapper.toInsertCompanion)
          .toList(growable: false),
    );
    return lot.copyWith(number: number);
  }

  @override
  Future<void> update(OperationalLot lot) async {
    final updated = await _database.operationalLotsDao.updateRow(
      OperationalLotMapper.toUpdateCompanion(lot),
    );
    if (!updated) {
      throw StateError('OperationalLot not found for update: ${lot.id}');
    }
  }

  @override
  Future<void> delete(String id) async {
    final deleted = await _database.operationalLotsDao.deleteById(id);
    if (!deleted) {
      throw StateError('OperationalLot not found for delete: $id');
    }
  }
}
