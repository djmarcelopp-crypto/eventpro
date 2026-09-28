/// Step of the logistics cycle (FASE 3F) tracked as an operational
/// [LotCheckpoint] on an [OperationalLot].
///
/// Pure Dart — no Flutter dependency. The cycle is linear forward-only:
///
/// separation → conference → loading → inTransit → delivery → checkpoint →
/// return → devolution → finalization
///
/// Only [checkpoint] may repeat (multiple operational checkpoints while the
/// material stays at the venue). [finalization] is terminal.
enum LotCheckpointType {
  /// Material was separated for the event.
  separation,

  /// Separated material was checked/conferred.
  conference,

  /// Material was loaded into the transport.
  loading,

  /// Material left the origin / is in transit.
  inTransit,

  /// Material arrived at the event venue.
  delivery,

  /// Operational checkpoint while the material stays at the venue.
  checkpoint,

  /// Material is returning from the event.
  returning,

  /// Return conference (devolution check) after the material returns.
  devolution,

  /// Logistics cycle is complete.
  finalization,
}

extension LotCheckpointTypeLabels on LotCheckpointType {
  String get label => switch (this) {
    LotCheckpointType.separation => 'Separação',
    LotCheckpointType.conference => 'Conferência',
    LotCheckpointType.loading => 'Carregamento',
    LotCheckpointType.inTransit => 'Em trânsito',
    LotCheckpointType.delivery => 'Entrega',
    LotCheckpointType.checkpoint => 'Checkpoint',
    LotCheckpointType.returning => 'Retorno',
    LotCheckpointType.devolution => 'Devolução',
    LotCheckpointType.finalization => 'Finalização',
  };

  static LotCheckpointType? fromNameOrNull(String? name) {
    if (name == null || name.isEmpty) {
      return null;
    }
    for (final value in LotCheckpointType.values) {
      if (value.name == name) {
        return value;
      }
    }
    return null;
  }
}
