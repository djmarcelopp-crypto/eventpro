/// INT-029 — operational workflow kinds (coordination only; never ERP write).
enum OperationalWorkflowType {
  registerClient,
  newEvent,
  closeEvent,
  quote,
  contract,
  sale,
  financial,
  equipment,
  agenda,
  custom,
}

extension OperationalWorkflowTypeLabel on OperationalWorkflowType {
  String get labelPt => switch (this) {
    OperationalWorkflowType.registerClient => 'Cadastro Cliente',
    OperationalWorkflowType.newEvent => 'Novo Evento',
    OperationalWorkflowType.closeEvent => 'Fechamento Evento',
    OperationalWorkflowType.quote => 'Orçamento',
    OperationalWorkflowType.contract => 'Contrato',
    OperationalWorkflowType.sale => 'Venda',
    OperationalWorkflowType.financial => 'Financeiro',
    OperationalWorkflowType.equipment => 'Equipamentos',
    OperationalWorkflowType.agenda => 'Agenda',
    OperationalWorkflowType.custom => 'Workflow Customizado',
  };
}
