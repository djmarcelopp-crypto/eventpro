/// C4 — synthesis outcome kind (natural, evidence-based reply).
enum PlaySynthesisKind {
  /// A direct answer was produced from structured query results.
  answered,

  /// Queries returned zero records — natural empty-state reply.
  emptyResults,

  /// Evidence across modules conflicts — signaled, not arbitrated.
  conflict,

  /// C3 asked for clarification — a natural follow-up question is produced.
  clarification,

  /// No supported read could satisfy the intent (read-only scope).
  unsupported,

  /// Technical failure — safe reply, diagnostics stay internal.
  error;

  String get labelPt => switch (this) {
    PlaySynthesisKind.answered => 'Respondida',
    PlaySynthesisKind.emptyResults => 'Sem resultados',
    PlaySynthesisKind.conflict => 'Conflito',
    PlaySynthesisKind.clarification => 'Esclarecimento',
    PlaySynthesisKind.unsupported => 'Não suportado',
    PlaySynthesisKind.error => 'Erro',
  };
}
