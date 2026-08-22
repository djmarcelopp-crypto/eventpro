import 'package:eventpro/features/operations/models/lot_checklist_item.dart';
import 'package:eventpro/features/operations/models/lot_equipment_item.dart';
import 'package:eventpro/features/operations/models/lot_team_member.dart';
import 'package:eventpro/features/operations/models/lot_vehicle.dart';
import 'package:eventpro/features/operations/models/operational_lot.dart';
import 'package:eventpro/features/operations/models/operational_lot_status.dart';

/// Domain contract for persisting [OperationalLot] records.
///
/// Storage-agnostic: no Drift (or other) implementation in this checkpoint.
abstract class OperationalLotRepository {
  Future<List<OperationalLot>> listAll();

  Future<OperationalLot?> findById(String id);

  Future<OperationalLot?> findByNumber(String number);

  /// Lots for a given quote, ordered by [OperationalLot.createdAt].
  Future<List<OperationalLot>> listByQuoteId(String quoteId);

  /// Lots in a given status, ordered by [OperationalLot.createdAt].
  Future<List<OperationalLot>> listByStatus(OperationalLotStatus status);

  Future<void> insert(OperationalLot lot);

  Future<void> update(OperationalLot lot);

  Future<void> delete(String id);

  /// Persists the full lot graph (lot + equipment + team + vehicles +
  /// checklist) inside a single transaction, assigns the definitive
  /// `LOT-YYYY-NNNN` number for [year] and returns the persisted [lot] with
  /// that number. On any failure the whole graph is rolled back.
  Future<OperationalLot> createLot({
    required int year,
    required OperationalLot lot,
    required List<LotEquipmentItem> equipmentItems,
    required List<LotTeamMember> teamMembers,
    required List<LotVehicle> vehicles,
    required List<LotChecklistItem> checklistItems,
  });
}
