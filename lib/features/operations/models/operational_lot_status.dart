/// Operational state of an [OperationalLot] (LOTE OPERACIONAL).
///
/// Pure Dart — no Flutter dependency. UI labels live in this extension;
/// colors (if needed later) belong in presentation, not in the domain.
enum OperationalLotStatus {
  /// Lote criado a partir do orçamento; nada foi executado ainda.
  planned,

  /// Equipe separando/conferindo o material do evento.
  preparing,

  /// Separado e conferido; liberado para saída.
  ready,

  /// Material saiu e o evento está em andamento (saída registrada por
  /// [LotMovementKind.departure]).
  inOperation,

  /// Material voltando do evento; aguardando conferência de retorno.
  returning,

  /// Conferência de retorno em andamento; divergências podem ser registradas.
  review,

  /// Lote encerrado; somente leitura.
  finalized,

  /// Lote cancelado (permitido apenas em [planned]/[preparing]).
  cancelled,
}

extension OperationalLotStatusLabels on OperationalLotStatus {
  String get label => switch (this) {
        OperationalLotStatus.planned => 'Planejado',
        OperationalLotStatus.preparing => 'Em preparação',
        OperationalLotStatus.ready => 'Pronto',
        OperationalLotStatus.inOperation => 'Em operação',
        OperationalLotStatus.returning => 'Em retorno',
        OperationalLotStatus.review => 'Conferência de retorno',
        OperationalLotStatus.finalized => 'Finalizado',
        OperationalLotStatus.cancelled => 'Cancelado',
      };

  static OperationalLotStatus? fromNameOrNull(String? name) {
    if (name == null || name.isEmpty) {
      return null;
    }
    for (final value in OperationalLotStatus.values) {
      if (value.name == name) {
        return value;
      }
    }
    return null;
  }
}
