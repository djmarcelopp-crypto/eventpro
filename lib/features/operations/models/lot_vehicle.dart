/// Vehicle line within an [OperationalLot].
///
/// References the existing `Vehicle` record (no second vehicle registry).
/// Planned window and driver are copied from `quote_vehicles` at lot creation
/// time; real departure/return are recorded through [LotMovement] entries
/// referencing this line.
class LotVehicle {
  const LotVehicle({
    required this.id,
    required this.lotId,
    required this.vehicleId,
    required this.plate,
    required this.createdAt,
    required this.updatedAt,
    this.driverTeamMemberId,
    this.plannedDepartureAt,
    this.plannedReturnAt,
    this.notes,
  });

  final String id;
  final String lotId;

  /// FK `Vehicles.id` (RESTRICT on delete).
  final String vehicleId;

  /// Plate snapshot at lot creation time.
  final String plate;

  /// FK `TeamMembers.id` (optional driver, SET NULL on delete).
  final String? driverTeamMemberId;

  /// Planned window copied from `quote_vehicles` at lot creation time.
  final DateTime? plannedDepartureAt;
  final DateTime? plannedReturnAt;

  final String? notes;
  final DateTime createdAt;
  final DateTime updatedAt;

  LotVehicle copyWith({
    String? id,
    String? lotId,
    String? vehicleId,
    String? plate,
    String? driverTeamMemberId,
    DateTime? plannedDepartureAt,
    DateTime? plannedReturnAt,
    String? notes,
    DateTime? createdAt,
    DateTime? updatedAt,
    bool clearDriver = false,
    bool clearPlannedDeparture = false,
    bool clearPlannedReturn = false,
    bool clearNotes = false,
  }) {
    return LotVehicle(
      id: id ?? this.id,
      lotId: lotId ?? this.lotId,
      vehicleId: vehicleId ?? this.vehicleId,
      plate: plate ?? this.plate,
      driverTeamMemberId: clearDriver
          ? null
          : (driverTeamMemberId ?? this.driverTeamMemberId),
      plannedDepartureAt: clearPlannedDeparture
          ? null
          : (plannedDepartureAt ?? this.plannedDepartureAt),
      plannedReturnAt: clearPlannedReturn
          ? null
          : (plannedReturnAt ?? this.plannedReturnAt),
      notes: clearNotes ? null : (notes ?? this.notes),
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is LotVehicle &&
            other.id == id &&
            other.lotId == lotId &&
            other.vehicleId == vehicleId &&
            other.plate == plate &&
            other.driverTeamMemberId == driverTeamMemberId &&
            other.plannedDepartureAt == plannedDepartureAt &&
            other.plannedReturnAt == plannedReturnAt &&
            other.notes == notes &&
            other.createdAt == createdAt &&
            other.updatedAt == updatedAt;
  }

  @override
  int get hashCode => Object.hash(
        id,
        lotId,
        vehicleId,
        plate,
        driverTeamMemberId,
        plannedDepartureAt,
        plannedReturnAt,
        notes,
        createdAt,
        updatedAt,
      );
}
