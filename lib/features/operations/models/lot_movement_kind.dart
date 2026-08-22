/// Kind of an operational movement recorded on a [LotMovement].
///
/// Pure Dart — no Flutter dependency.
enum LotMovementKind {
  /// Material saiu do local de origem (data/hora/responsável/veículo).
  departure,

  /// Material chegou ao local do evento (checkpoint de chegada).
  ///
  /// Complementar ao status do lote — não cria estado novo; o evento
  /// permanece em `inOperation` durante a operação.
  arrival,

  /// Material retornou do evento (data/hora/responsável/veículo).
  returning,
}

extension LotMovementKindLabels on LotMovementKind {
  String get label => switch (this) {
        LotMovementKind.departure => 'Saída',
        LotMovementKind.arrival => 'Chegada',
        LotMovementKind.returning => 'Retorno',
      };

  static LotMovementKind? fromNameOrNull(String? name) {
    if (name == null || name.isEmpty) {
      return null;
    }
    for (final value in LotMovementKind.values) {
      if (value.name == name) {
        return value;
      }
    }
    return null;
  }
}
