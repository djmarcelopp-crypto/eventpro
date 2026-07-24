/// FEATURE-005 — event lifecycle phase kinds.
enum EventPhaseKind {
  lead,
  qualification,
  discovery,
  proposal,
  negotiation,
  contract,
  planning,
  preSetup,
  setup,
  liveEvent,
  teardown,
  postEvent,
  closed,
}

extension EventPhaseKindLabel on EventPhaseKind {
  String get labelPt => switch (this) {
    EventPhaseKind.lead => 'LEAD',
    EventPhaseKind.qualification => 'QUALIFICATION',
    EventPhaseKind.discovery => 'DISCOVERY',
    EventPhaseKind.proposal => 'PROPOSAL',
    EventPhaseKind.negotiation => 'NEGOTIATION',
    EventPhaseKind.contract => 'CONTRACT',
    EventPhaseKind.planning => 'PLANNING',
    EventPhaseKind.preSetup => 'PRE_SETUP',
    EventPhaseKind.setup => 'SETUP',
    EventPhaseKind.liveEvent => 'LIVE_EVENT',
    EventPhaseKind.teardown => 'TEARDOWN',
    EventPhaseKind.postEvent => 'POST_EVENT',
    EventPhaseKind.closed => 'CLOSED',
  };

  String get titlePt => switch (this) {
    EventPhaseKind.lead => 'Lead',
    EventPhaseKind.qualification => 'Qualificação',
    EventPhaseKind.discovery => 'Descoberta',
    EventPhaseKind.proposal => 'Proposta',
    EventPhaseKind.negotiation => 'Negociação',
    EventPhaseKind.contract => 'Contrato',
    EventPhaseKind.planning => 'Planejamento',
    EventPhaseKind.preSetup => 'Pré-montagem',
    EventPhaseKind.setup => 'Montagem',
    EventPhaseKind.liveEvent => 'Evento',
    EventPhaseKind.teardown => 'Desmontagem',
    EventPhaseKind.postEvent => 'Pós-evento',
    EventPhaseKind.closed => 'Encerramento',
  };

  String get descriptionPt => switch (this) {
    EventPhaseKind.lead => 'Primeiro contato e registro do interesse.',
    EventPhaseKind.qualification => 'Validar encaixe comercial e viabilidade.',
    EventPhaseKind.discovery => 'Levantar requisitos e contexto do evento.',
    EventPhaseKind.proposal => 'Organizar informações para montar a proposta.',
    EventPhaseKind.negotiation => 'Ajustes comerciais antes do fechamento.',
    EventPhaseKind.contract =>
      'Formalização contratual (somente acompanhamento).',
    EventPhaseKind.planning => 'Planejamento operacional do evento.',
    EventPhaseKind.preSetup => 'Preparativos imediatos antes da montagem.',
    EventPhaseKind.setup => 'Montagem no local.',
    EventPhaseKind.liveEvent => 'Evento em execução.',
    EventPhaseKind.teardown => 'Desmontagem e retirada.',
    EventPhaseKind.postEvent => 'Encargos e fechamento operacional.',
    EventPhaseKind.closed => 'Ciclo encerrado.',
  };

  EventPhaseKind? get nextPhase {
    final i = EventPhaseKind.values.indexOf(this);
    if (i < 0 || i >= EventPhaseKind.values.length - 1) return null;
    return EventPhaseKind.values[i + 1];
  }
}
