/// INT-025 — execution planning goal kinds.
enum GoalType {
  registerClient,
  createEvent,
  createContract,
  createProduct,
  registerEquipment,
  scheduleVisit,
  registerOpportunity,
  unknown,
}

extension GoalTypeLabel on GoalType {
  String get labelPt => switch (this) {
    GoalType.registerClient => 'Cadastrar Cliente',
    GoalType.createEvent => 'Criar Evento',
    GoalType.createContract => 'Criar Contrato',
    GoalType.createProduct => 'Criar Produto',
    GoalType.registerEquipment => 'Cadastrar Equipamento',
    GoalType.scheduleVisit => 'Agendar Visita',
    GoalType.registerOpportunity => 'Registrar Oportunidade',
    GoalType.unknown => 'Objetivo não identificado',
  };
}
