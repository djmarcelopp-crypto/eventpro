import 'operational_lot_status.dart';

/// History/audit entry of an [OperationalLot] status change (FASE 3F).
///
/// Persisted automatically on every
/// `OperationalLotService.transition` — answers "o que aconteceu com este lote
/// e quando?" without fragile text-only solutions.
class LotStatusHistoryEntry {
  const LotStatusHistoryEntry({
    required this.id,
    required this.lotId,
    required this.fromStatus,
    required this.toStatus,
    required this.changedAt,
    required this.createdAt,
    this.responsibleTeamMemberId,
    this.observation,
  });

  final String id;
  final String lotId;
  final OperationalLotStatus fromStatus;
  final OperationalLotStatus toStatus;
  final DateTime changedAt;

  /// FK `TeamMembers.id` (SET NULL on delete).
  final String? responsibleTeamMemberId;

  final String? observation;
  final DateTime createdAt;

  LotStatusHistoryEntry copyWith({
    String? id,
    String? lotId,
    OperationalLotStatus? fromStatus,
    OperationalLotStatus? toStatus,
    DateTime? changedAt,
    String? responsibleTeamMemberId,
    String? observation,
    DateTime? createdAt,
    bool clearResponsible = false,
    bool clearObservation = false,
  }) {
    return LotStatusHistoryEntry(
      id: id ?? this.id,
      lotId: lotId ?? this.lotId,
      fromStatus: fromStatus ?? this.fromStatus,
      toStatus: toStatus ?? this.toStatus,
      changedAt: changedAt ?? this.changedAt,
      responsibleTeamMemberId: clearResponsible
          ? null
          : (responsibleTeamMemberId ?? this.responsibleTeamMemberId),
      observation: clearObservation ? null : (observation ?? this.observation),
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is LotStatusHistoryEntry &&
            other.id == id &&
            other.lotId == lotId &&
            other.fromStatus == fromStatus &&
            other.toStatus == toStatus &&
            other.changedAt == changedAt &&
            other.responsibleTeamMemberId == responsibleTeamMemberId &&
            other.observation == observation &&
            other.createdAt == createdAt;
  }

  @override
  int get hashCode => Object.hash(
    id,
    lotId,
    fromStatus,
    toStatus,
    changedAt,
    responsibleTeamMemberId,
    observation,
    createdAt,
  );
}
