/// FEATURE-004 — proposal risk kinds (local heuristics only).
enum ProposalRiskType {
  insufficientPower,
  shortSetup,
  incompleteInformation,
  tightSchedule,
  unknownVenue,
  missingTeam,
  missingEquipment,
}

extension ProposalRiskTypeLabel on ProposalRiskType {
  String get labelPt => switch (this) {
    ProposalRiskType.insufficientPower => 'INSUFFICIENT_POWER',
    ProposalRiskType.shortSetup => 'SHORT_SETUP',
    ProposalRiskType.incompleteInformation => 'INCOMPLETE_INFORMATION',
    ProposalRiskType.tightSchedule => 'TIGHT_SCHEDULE',
    ProposalRiskType.unknownVenue => 'UNKNOWN_VENUE',
    ProposalRiskType.missingTeam => 'MISSING_TEAM',
    ProposalRiskType.missingEquipment => 'MISSING_EQUIPMENT',
  };

  String get titlePt => switch (this) {
    ProposalRiskType.insufficientPower => 'Energia insuficiente',
    ProposalRiskType.shortSetup => 'Montagem curta',
    ProposalRiskType.incompleteInformation => 'Informação incompleta',
    ProposalRiskType.tightSchedule => 'Cronograma apertado',
    ProposalRiskType.unknownVenue => 'Local desconhecido',
    ProposalRiskType.missingTeam => 'Equipe indefinida',
    ProposalRiskType.missingEquipment => 'Equipamentos indefinidos',
  };
}
