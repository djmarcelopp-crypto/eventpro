import 'package:eventpro/features/operations/data/repositories/operational_lot_repository.dart';
import 'package:eventpro/features/operations/models/lot_checklist_item.dart';
import 'package:eventpro/features/operations/models/lot_equipment_item.dart';
import 'package:eventpro/features/operations/models/lot_team_member.dart';
import 'package:eventpro/features/operations/models/lot_vehicle.dart';
import 'package:eventpro/features/operations/models/operational_lot.dart';
import 'package:eventpro/features/operations/models/operational_lot_status.dart';

class FakeOperationalLotRepository implements OperationalLotRepository {
  FakeOperationalLotRepository({List<OperationalLot>? initialLots})
    : _lots = List<OperationalLot>.from(initialLots ?? const []);

  final List<OperationalLot> _lots;
  final List<LotEquipmentItem> _equipmentItems = [];
  final List<LotTeamMember> _teamMembers = [];
  final List<LotVehicle> _vehicles = [];
  final List<LotChecklistItem> _checklistItems = [];
  final Map<int, int> _lastSequenceByYear = {};

  /// Makes the next operation (including [createLot]) throw once, before any
  /// state is written — modeling an atomic failure/rollback.
  var shouldFailOnNextOperation = false;

  /// Makes the next [listAll] throw once, then resets itself (models a read
  /// failure for loading/error state tests).
  var shouldFailOnNextListAll = false;

  @override
  Future<List<OperationalLot>> listAll() async {
    if (shouldFailOnNextListAll) {
      shouldFailOnNextListAll = false;
      throw StateError('Simulated repository failure');
    }
    return List<OperationalLot>.unmodifiable(_lots);
  }

  @override
  Future<OperationalLot?> findById(String id) async {
    for (final lot in _lots) {
      if (lot.id == id) {
        return lot;
      }
    }
    return null;
  }

  @override
  Future<OperationalLot?> findByNumber(String number) async {
    for (final lot in _lots) {
      if (lot.number == number) {
        return lot;
      }
    }
    return null;
  }

  @override
  Future<List<OperationalLot>> listByQuoteId(String quoteId) async {
    final matches =
        _lots.where((lot) => lot.quoteId == quoteId).toList()
          ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return List<OperationalLot>.unmodifiable(matches);
  }

  @override
  Future<List<OperationalLot>> listByStatus(
    OperationalLotStatus status,
  ) async {
    final matches = _lots.where((lot) => lot.status == status).toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return List<OperationalLot>.unmodifiable(matches);
  }

  @override
  Future<void> insert(OperationalLot lot) async {
    _failIfRequested();
    _lots.add(lot);
  }

  @override
  Future<void> update(OperationalLot lot) async {
    _failIfRequested();
    final index = _lots.indexWhere((current) => current.id == lot.id);
    if (index == -1) {
      throw StateError('OperationalLot not found for update: ${lot.id}');
    }
    _lots[index] = lot;
  }

  @override
  Future<void> delete(String id) async {
    _failIfRequested();
    final lengthBefore = _lots.length;
    _lots.removeWhere((lot) => lot.id == id);
    if (_lots.length == lengthBefore) {
      throw StateError('OperationalLot not found for delete: $id');
    }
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
    _failIfRequested();
    final nextSequence = (_lastSequenceByYear[year] ?? 0) + 1;
    final number = 'LOT-$year-${nextSequence.toString().padLeft(4, '0')}';
    _lastSequenceByYear[year] = nextSequence;

    final persisted = lot.copyWith(number: number);
    _lots.add(persisted);
    _equipmentItems.addAll(equipmentItems);
    _teamMembers.addAll(teamMembers);
    _vehicles.addAll(vehicles);
    _checklistItems.addAll(checklistItems);
    return persisted;
  }

  List<LotEquipmentItem> equipmentItemsOf(String lotId) =>
      List.unmodifiable(
        _equipmentItems.where((item) => item.lotId == lotId),
      );

  List<LotTeamMember> teamMembersOf(String lotId) =>
      List.unmodifiable(_teamMembers.where((item) => item.lotId == lotId));

  List<LotVehicle> vehiclesOf(String lotId) =>
      List.unmodifiable(_vehicles.where((item) => item.lotId == lotId));

  List<LotChecklistItem> checklistItemsOf(String lotId) =>
      List.unmodifiable(
        _checklistItems.where((item) => item.lotId == lotId),
      );

  void _failIfRequested() {
    if (!shouldFailOnNextOperation) {
      return;
    }
    shouldFailOnNextOperation = false;
    throw StateError('Simulated repository failure');
  }
}
