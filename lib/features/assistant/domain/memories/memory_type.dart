/// INT-032 — operational memory kinds (short/medium-term; never ERP write).
enum MemoryType {
  client,
  event,
  goal,
  plan,
  decision,
  draft,
  safeAction,
  note,
  system,
}

extension MemoryTypeLabel on MemoryType {
  String get labelPt => switch (this) {
    MemoryType.client => 'CLIENT',
    MemoryType.event => 'EVENT',
    MemoryType.goal => 'GOAL',
    MemoryType.plan => 'PLAN',
    MemoryType.decision => 'DECISION',
    MemoryType.draft => 'DRAFT',
    MemoryType.safeAction => 'SAFE_ACTION',
    MemoryType.note => 'NOTE',
    MemoryType.system => 'SYSTEM',
  };
}
