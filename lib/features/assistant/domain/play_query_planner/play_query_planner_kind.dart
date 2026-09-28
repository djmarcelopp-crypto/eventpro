/// Outcome kind of a PLAY query plan (AI Orchestrator C3).
///
/// The planner is deterministic and read-only: it either produces a concrete
/// read plan, asks for clarification (never invents), or reports that the
/// input does not map to a supported module query.
enum PlayQueryPlannerKind {
  /// Plan ready to be executed through the module query port (C2).
  query,

  /// Not enough information to build a trustworthy plan — no queries are
  /// executed and the available context is preserved for the next stage.
  needsClarification,

  /// Input does not map to any supported module read (or is a write intent
  /// outside the read-only scope of this checkpoint).
  unsupported;

  String get labelPt => switch (this) {
    PlayQueryPlannerKind.query => 'Consulta',
    PlayQueryPlannerKind.needsClarification => 'Precisa esclarecimento',
    PlayQueryPlannerKind.unsupported => 'Não planejado',
  };
}
