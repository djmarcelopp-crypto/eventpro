/// FEATURE-008 — preparation categories checked by the Ready Check.
enum PreparationCategory {
  venue,
  power,
  team,
  equipment,
  schedule,
  client,
  documentation,
  logistics,
  communication,
}

extension PreparationCategoryLabel on PreparationCategory {
  String get labelPt => switch (this) {
    PreparationCategory.venue => 'Local',
    PreparationCategory.power => 'Energia',
    PreparationCategory.team => 'Equipe',
    PreparationCategory.equipment => 'Equipamentos',
    PreparationCategory.schedule => 'Cronograma',
    PreparationCategory.client => 'Cliente',
    PreparationCategory.documentation => 'Documentação',
    PreparationCategory.logistics => 'Logística',
    PreparationCategory.communication => 'Comunicação',
  };

  String get id => name;
}
