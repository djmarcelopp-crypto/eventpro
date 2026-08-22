/// Operational line for an [Equipment] within an [OperationalLot].
///
/// References the existing `Equipment` catalog (no inventory duplication).
/// Quantities are the operational photograph of the lot: they are filled by
/// the team during separation/check/departure/return and never mutate the
/// `Equipment` record (no stock reservation in this version).
class LotEquipmentItem {
  const LotEquipmentItem({
    required this.id,
    required this.lotId,
    required this.equipmentId,
    required this.equipmentName,
    required this.plannedQuantity,
    required this.createdAt,
    required this.updatedAt,
    this.separatedQuantity = 0,
    this.checkedQuantity = 0,
    this.departureQuantity = 0,
    this.returnQuantity = 0,
    this.observation,
  });

  final String id;
  final String lotId;

  /// FK `Equipments.id` (RESTRICT on delete).
  final String equipmentId;

  /// Name snapshot at lot creation time.
  final String equipmentName;

  /// Planned quantity copied from the quote at creation time (frozen).
  final int plannedQuantity;

  final int separatedQuantity;
  final int checkedQuantity;
  final int departureQuantity;
  final int returnQuantity;
  final String? observation;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// Still missing separation work.
  bool get hasSeparationShortage => separatedQuantity < plannedQuantity;

  /// Separation is complete (at least the planned quantity).
  bool get isFullySeparated => separatedQuantity >= plannedQuantity;

  /// Check is complete (at least the planned quantity).
  bool get isFullyChecked => checkedQuantity >= plannedQuantity;

  /// Material that left but did not return (return < departure).
  bool get hasReturnDiscrepancy => returnQuantity < departureQuantity;

  /// Final return short of the planned quantity (even if departure matched).
  bool get hasFinalShortage => returnQuantity < plannedQuantity;

  LotEquipmentItem copyWith({
    String? id,
    String? lotId,
    String? equipmentId,
    String? equipmentName,
    int? plannedQuantity,
    int? separatedQuantity,
    int? checkedQuantity,
    int? departureQuantity,
    int? returnQuantity,
    String? observation,
    DateTime? createdAt,
    DateTime? updatedAt,
    bool clearObservation = false,
  }) {
    return LotEquipmentItem(
      id: id ?? this.id,
      lotId: lotId ?? this.lotId,
      equipmentId: equipmentId ?? this.equipmentId,
      equipmentName: equipmentName ?? this.equipmentName,
      plannedQuantity: plannedQuantity ?? this.plannedQuantity,
      separatedQuantity: separatedQuantity ?? this.separatedQuantity,
      checkedQuantity: checkedQuantity ?? this.checkedQuantity,
      departureQuantity: departureQuantity ?? this.departureQuantity,
      returnQuantity: returnQuantity ?? this.returnQuantity,
      observation: clearObservation
          ? null
          : (observation ?? this.observation),
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is LotEquipmentItem &&
            other.id == id &&
            other.lotId == lotId &&
            other.equipmentId == equipmentId &&
            other.equipmentName == equipmentName &&
            other.plannedQuantity == plannedQuantity &&
            other.separatedQuantity == separatedQuantity &&
            other.checkedQuantity == checkedQuantity &&
            other.departureQuantity == departureQuantity &&
            other.returnQuantity == returnQuantity &&
            other.observation == observation &&
            other.createdAt == createdAt &&
            other.updatedAt == updatedAt;
  }

  @override
  int get hashCode => Object.hash(
        id,
        lotId,
        equipmentId,
        equipmentName,
        plannedQuantity,
        separatedQuantity,
        checkedQuantity,
        departureQuantity,
        returnQuantity,
        observation,
        createdAt,
        updatedAt,
      );
}
