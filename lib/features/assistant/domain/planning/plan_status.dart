/// CP-6 — plan / step lifecycle (never implies ERP mutation).
enum PlanStatus { waiting, ready, blocked, completed }

extension PlanStatusLabel on PlanStatus {
  String get labelPt => switch (this) {
    PlanStatus.waiting => 'WAITING',
    PlanStatus.ready => 'READY',
    PlanStatus.blocked => 'BLOCKED',
    PlanStatus.completed => 'COMPLETED',
  };
}

/// Input channel for goal interpretation (voice/media reserved).
enum PlanningInputChannel { conversation, chat }

extension PlanningInputChannelLabel on PlanningInputChannel {
  String get labelPt => switch (this) {
    PlanningInputChannel.conversation => 'Conversation',
    PlanningInputChannel.chat => 'Chat',
  };
}
