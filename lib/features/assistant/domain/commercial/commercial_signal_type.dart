/// FEATURE-001 CP-03 — commercial signal kinds.
enum CommercialSignalType {
  clientNew,
  clientRecurrent,
  eventUrgent,
  eventVip,
  followupRequired,
  missingInformation,
  approvalPending,
  manyChanges,
  deadlineShort,
}

extension CommercialSignalTypeLabel on CommercialSignalType {
  String get labelPt => switch (this) {
    CommercialSignalType.clientNew => 'CLIENT_NEW',
    CommercialSignalType.clientRecurrent => 'CLIENT_RECURRENT',
    CommercialSignalType.eventUrgent => 'EVENT_URGENT',
    CommercialSignalType.eventVip => 'EVENT_VIP',
    CommercialSignalType.followupRequired => 'FOLLOWUP_REQUIRED',
    CommercialSignalType.missingInformation => 'MISSING_INFORMATION',
    CommercialSignalType.approvalPending => 'APPROVAL_PENDING',
    CommercialSignalType.manyChanges => 'MANY_CHANGES',
    CommercialSignalType.deadlineShort => 'DEADLINE_SHORT',
  };
}
