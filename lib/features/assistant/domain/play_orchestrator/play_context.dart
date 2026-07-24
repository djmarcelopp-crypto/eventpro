/// FEATURE-010 — merged read-only context for Response Builder.
class PlayContext {
  const PlayContext({
    this.summaries = const [],
    this.priorities = const [],
    this.risks = const [],
    this.conflicts = const [],
    this.readinessLabels = const [],
    this.agendaNotes = const [],
    this.insights = const [],
    this.modulesConsulted = const [],
  });

  final List<String> summaries;
  final List<String> priorities;
  final List<String> risks;
  final List<String> conflicts;
  final List<String> readinessLabels;
  final List<String> agendaNotes;
  final List<String> insights;
  final List<String> modulesConsulted;

  Map<String, Object?> toDeterministicMap() => {
    'summaries': summaries.length,
    'priorities': priorities.length,
    'risks': risks.length,
    'conflicts': conflicts.length,
    'readinessLabels': readinessLabels.length,
    'agendaNotes': agendaNotes.length,
    'insights': insights.length,
    'modulesConsulted': modulesConsulted,
    'altersErp': false,
    'persists': false,
  };
}
