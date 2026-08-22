/// Derived progress of an [OperationalLot], computed from its children.
///
/// Pure Dart — never persisted (consistent with availability summaries in
/// Estoque/Equipe/Logística).
class OperationalLotProgress {
  const OperationalLotProgress({
    this.equipmentTotal = 0,
    this.equipmentSeparated = 0,
    this.equipmentChecked = 0,
    this.equipmentReturned = 0,
    this.checklistTotal = 0,
    this.checklistDone = 0,
  });

  final int equipmentTotal;

  /// Items with [LotEquipmentItem.isFullySeparated] == true.
  final int equipmentSeparated;

  /// Items with [LotEquipmentItem.isFullyChecked] == true.
  final int equipmentChecked;

  /// Items with no return discrepancy (return == departure).
  final int equipmentReturned;

  final int checklistTotal;
  final int checklistDone;

  int get separationPercent => _percent(equipmentSeparated, equipmentTotal);
  int get checkPercent => _percent(equipmentChecked, equipmentTotal);
  int get returnPercent => _percent(equipmentReturned, equipmentTotal);
  int get checklistPercent => _percent(checklistDone, checklistTotal);

  /// Overall progress: weighted average of check (equipment) and checklist.
  int get overallPercent {
    final parts = <int>[
      if (equipmentTotal > 0) checkPercent,
      if (checklistTotal > 0) checklistPercent,
    ];
    if (parts.isEmpty) {
      return 0;
    }
    final sum = parts.fold<int>(0, (acc, value) => acc + value);
    return (sum / parts.length).round();
  }

  static int _percent(int done, int total) {
    if (total <= 0) {
      return 0;
    }
    final value = (done * 100 / total).floor();
    return value.clamp(0, 100);
  }
}
