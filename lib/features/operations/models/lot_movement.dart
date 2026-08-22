import 'lot_movement_kind.dart';

/// Audit event of a lot departure/return.
///
/// A lot may have multiple vehicles, so each movement identifies which
/// [LotVehicle] performed it ([lotVehicleId]). The movement also records
/// occurred-at, responsible member and free notes.
class LotMovement {
  const LotMovement({
    required this.id,
    required this.lotId,
    required this.kind,
    required this.occurredAt,
    required this.createdAt,
    this.lotVehicleId,
    this.responsibleTeamMemberId,
    this.notes,
  });

  final String id;
  final String lotId;

  /// FK `LotVehicle.id` — the vehicle that performed the movement.
  /// `null` when the lot has no vehicle assigned.
  final String? lotVehicleId;

  final LotMovementKind kind;
  final DateTime occurredAt;

  /// FK `TeamMembers.id` (SET NULL on delete).
  final String? responsibleTeamMemberId;

  final String? notes;
  final DateTime createdAt;

  LotMovement copyWith({
    String? id,
    String? lotId,
    String? lotVehicleId,
    LotMovementKind? kind,
    DateTime? occurredAt,
    String? responsibleTeamMemberId,
    String? notes,
    DateTime? createdAt,
    bool clearVehicle = false,
    bool clearResponsible = false,
    bool clearNotes = false,
  }) {
    return LotMovement(
      id: id ?? this.id,
      lotId: lotId ?? this.lotId,
      lotVehicleId: clearVehicle
          ? null
          : (lotVehicleId ?? this.lotVehicleId),
      kind: kind ?? this.kind,
      occurredAt: occurredAt ?? this.occurredAt,
      responsibleTeamMemberId: clearResponsible
          ? null
          : (responsibleTeamMemberId ?? this.responsibleTeamMemberId),
      notes: clearNotes ? null : (notes ?? this.notes),
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is LotMovement &&
            other.id == id &&
            other.lotId == lotId &&
            other.lotVehicleId == lotVehicleId &&
            other.kind == kind &&
            other.occurredAt == occurredAt &&
            other.responsibleTeamMemberId == responsibleTeamMemberId &&
            other.notes == notes &&
            other.createdAt == createdAt;
  }

  @override
  int get hashCode => Object.hash(
        id,
        lotId,
        lotVehicleId,
        kind,
        occurredAt,
        responsibleTeamMemberId,
        notes,
        createdAt,
      );
}
