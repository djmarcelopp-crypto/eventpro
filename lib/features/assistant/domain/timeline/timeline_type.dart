/// INT-030 — operational timeline entry kinds (append-only memory; never ERP write).
enum TimelineType {
  conversation,
  workflow,
  goal,
  plan,
  decision,
  draft,
  safeAction,
  system,
}

extension TimelineTypeLabel on TimelineType {
  String get labelPt => switch (this) {
    TimelineType.conversation => 'CONVERSATION',
    TimelineType.workflow => 'WORKFLOW',
    TimelineType.goal => 'GOAL',
    TimelineType.plan => 'PLAN',
    TimelineType.decision => 'DECISION',
    TimelineType.draft => 'DRAFT',
    TimelineType.safeAction => 'SAFE_ACTION',
    TimelineType.system => 'SYSTEM',
  };
}
