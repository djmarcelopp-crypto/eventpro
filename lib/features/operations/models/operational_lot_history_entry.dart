/// Kind of an aggregated operational history event.
enum OperationalLotHistoryEventKind {
  /// A lot status change (persisted in `lot_status_history`).
  statusChange,

  /// A lot movement (departure/arrival/return — `lot_movements`).
  movement,

  /// A logistics checkpoint (`lot_checkpoints`).
  checkpoint,
}

/// Aggregated view of "o que aconteceu com este lote e quando?" (FASE 3F).
///
/// Combines status changes, movements and checkpoints into a single
/// time-ordered event list, built deterministically from the persistence
/// layer — no free text history.
class OperationalLotHistoryEntry {
  const OperationalLotHistoryEntry({
    required this.kind,
    required this.occurredAt,
    required this.description,
    this.responsibleTeamMemberId,
    this.observation,
    this.sourceId,
  });

  final OperationalLotHistoryEventKind kind;
  final DateTime occurredAt;

  /// Deterministic human-readable description (labels only, no free text).
  final String description;

  final String? responsibleTeamMemberId;
  final String? observation;

  /// Id of the source row (`lot_status_history.id`, `lot_movements.id` or
  /// `lot_checkpoints.id`).
  final String? sourceId;
}
