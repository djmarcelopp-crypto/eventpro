/// Logical ERP module the PLAY query port can read from.
enum PlayModule {
  client,
  agenda,
  quote,
  contract,
  catalog,
  equipment,
  team,
  operationalLot,
  vehicle,
  financialEntry,
  invoice;

  /// Read-stack module key (matches `AssistantReadModules` consts).
  String get readModule => name;

  String get labelPt => switch (this) {
    PlayModule.client => 'Clientes',
    PlayModule.agenda => 'Agenda',
    PlayModule.quote => 'Orçamentos',
    PlayModule.contract => 'Contratos',
    PlayModule.catalog => 'Catálogo',
    PlayModule.equipment => 'Estoque',
    PlayModule.team => 'Equipe',
    PlayModule.operationalLot => 'Operações',
    PlayModule.vehicle => 'Logística',
    PlayModule.financialEntry => 'Financeiro',
    PlayModule.invoice => 'Faturamento',
  };
}
