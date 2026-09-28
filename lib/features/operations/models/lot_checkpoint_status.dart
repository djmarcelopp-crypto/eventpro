/// Completion status of a registered operational [LotCheckpoint].
///
/// Pure Dart — no Flutter dependency.
enum LotCheckpointStatus {
  /// The step is registered but not yet completed.
  pending,

  /// The step was concluded.
  completed,
}

extension LotCheckpointStatusLabels on LotCheckpointStatus {
  String get label => switch (this) {
    LotCheckpointStatus.pending => 'Pendente',
    LotCheckpointStatus.completed => 'Concluído',
  };

  static LotCheckpointStatus? fromNameOrNull(String? name) {
    if (name == null || name.isEmpty) {
      return null;
    }
    for (final value in LotCheckpointStatus.values) {
      if (value.name == name) {
        return value;
      }
    }
    return null;
  }
}
