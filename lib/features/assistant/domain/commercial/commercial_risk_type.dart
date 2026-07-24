/// FEATURE-001 CP-04 — commercial risk kinds.
enum CommercialRiskType {
  locationUndefined,
  scheduleMissing,
  contractPending,
  paymentPending,
  equipmentIncomplete,
  resourceShortage,
  deadlineRisk,
  unknownRequirements,
}

extension CommercialRiskTypeLabel on CommercialRiskType {
  String get labelPt => switch (this) {
    CommercialRiskType.locationUndefined => 'LOCATION_UNDEFINED',
    CommercialRiskType.scheduleMissing => 'SCHEDULE_MISSING',
    CommercialRiskType.contractPending => 'CONTRACT_PENDING',
    CommercialRiskType.paymentPending => 'PAYMENT_PENDING',
    CommercialRiskType.equipmentIncomplete => 'EQUIPMENT_INCOMPLETE',
    CommercialRiskType.resourceShortage => 'RESOURCE_SHORTAGE',
    CommercialRiskType.deadlineRisk => 'DEADLINE_RISK',
    CommercialRiskType.unknownRequirements => 'UNKNOWN_REQUIREMENTS',
  };
}
