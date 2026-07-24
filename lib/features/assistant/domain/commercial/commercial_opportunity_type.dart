/// FEATURE-001 CP-05 — commercial opportunity kinds (suggest only; never sell).
enum CommercialOpportunityType {
  ledPanel,
  premiumLighting,
  generator,
  streaming,
  drone,
  specialEffects,
  roofStructure,
  backupPower,
  recording,
  livestream,
}

extension CommercialOpportunityTypeLabel on CommercialOpportunityType {
  String get labelPt => switch (this) {
    CommercialOpportunityType.ledPanel => 'LED_PANEL',
    CommercialOpportunityType.premiumLighting => 'PREMIUM_LIGHTING',
    CommercialOpportunityType.generator => 'GENERATOR',
    CommercialOpportunityType.streaming => 'STREAMING',
    CommercialOpportunityType.drone => 'DRONE',
    CommercialOpportunityType.specialEffects => 'SPECIAL_EFFECTS',
    CommercialOpportunityType.roofStructure => 'ROOF_STRUCTURE',
    CommercialOpportunityType.backupPower => 'BACKUP_POWER',
    CommercialOpportunityType.recording => 'RECORDING',
    CommercialOpportunityType.livestream => 'LIVESTREAM',
  };
}
