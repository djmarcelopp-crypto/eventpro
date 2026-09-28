import 'lot_checkpoint_status.dart';
import 'lot_checkpoint_type.dart';

/// Operational checkpoint of the logistics cycle (FASE 3F) recorded on an
/// [OperationalLot].
///
/// Complementary to the lot status — it does not create a new persistent lot
/// state; the logistics situation is derived from the registered checkpoints.
class LotCheckpoint {
  const LotCheckpoint({
    required this.id,
    required this.lotId,
    required this.type,
    required this.status,
    required this.occurredAt,
    required this.createdAt,
    this.responsibleTeamMemberId,
    this.observation,
    this.quantityChecked,
  });

  final String id;
  final String lotId;

  /// Step of the logistics cycle (see [LotCheckpointType]).
  final LotCheckpointType type;

  /// Completion status of this checkpoint.
  final LotCheckpointStatus status;

  final DateTime occurredAt;

  /// FK `TeamMembers.id` (SET NULL on delete).
  final String? responsibleTeamMemberId;

  final String? observation;

  /// Quantity checked at this checkpoint when applicable (conference steps).
  final int? quantityChecked;

  final DateTime createdAt;

  LotCheckpoint copyWith({
    String? id,
    String? lotId,
    LotCheckpointType? type,
    LotCheckpointStatus? status,
    DateTime? occurredAt,
    String? responsibleTeamMemberId,
    String? observation,
    int? quantityChecked,
    DateTime? createdAt,
    bool clearResponsible = false,
    bool clearObservation = false,
    bool clearQuantityChecked = false,
  }) {
    return LotCheckpoint(
      id: id ?? this.id,
      lotId: lotId ?? this.lotId,
      type: type ?? this.type,
      status: status ?? this.status,
      occurredAt: occurredAt ?? this.occurredAt,
      responsibleTeamMemberId: clearResponsible
          ? null
          : (responsibleTeamMemberId ?? this.responsibleTeamMemberId),
      observation: clearObservation ? null : (observation ?? this.observation),
      quantityChecked: clearQuantityChecked
          ? null
          : (quantityChecked ?? this.quantityChecked),
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is LotCheckpoint &&
            other.id == id &&
            other.lotId == lotId &&
            other.type == type &&
            other.status == status &&
            other.occurredAt == occurredAt &&
            other.responsibleTeamMemberId == responsibleTeamMemberId &&
            other.observation == observation &&
            other.quantityChecked == quantityChecked &&
            other.createdAt == createdAt;
  }

  @override
  int get hashCode => Object.hash(
    id,
    lotId,
    type,
    status,
    occurredAt,
    responsibleTeamMemberId,
    observation,
    quantityChecked,
    createdAt,
  );
}
