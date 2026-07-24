/// CP-6 — which operational domains contributed to an insight (read-only).
enum InsightSourceKind {
  context,
  session,
  memory,
  workflow,
  timeline,
  recommendation,
}

extension InsightSourceKindLabel on InsightSourceKind {
  String get labelPt => switch (this) {
    InsightSourceKind.context => 'CONTEXT',
    InsightSourceKind.session => 'SESSION',
    InsightSourceKind.memory => 'MEMORY',
    InsightSourceKind.workflow => 'WORKFLOW',
    InsightSourceKind.timeline => 'TIMELINE',
    InsightSourceKind.recommendation => 'RECOMMENDATION',
  };
}

class InsightSource {
  const InsightSource({required this.kind, this.referenceIds = const []});

  final InsightSourceKind kind;
  final List<String> referenceIds;

  Map<String, Object?> toDeterministicMap() => {
    'kind': kind.labelPt,
    'referenceIds': referenceIds,
    'executes': false,
  };
}
