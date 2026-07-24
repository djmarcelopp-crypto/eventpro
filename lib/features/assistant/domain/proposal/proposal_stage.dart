/// FEATURE-004 — proposal lifecycle stages (organize only; never sends).
enum ProposalStage {
  newLead,
  discovery,
  requirements,
  pricing,
  review,
  readyForProposal,
  proposalSent,
  waitingClient,
  closed,
}

extension ProposalStageLabel on ProposalStage {
  String get labelPt => switch (this) {
    ProposalStage.newLead => 'NEW_LEAD',
    ProposalStage.discovery => 'DISCOVERY',
    ProposalStage.requirements => 'REQUIREMENTS',
    ProposalStage.pricing => 'PRICING',
    ProposalStage.review => 'REVIEW',
    ProposalStage.readyForProposal => 'READY_FOR_PROPOSAL',
    ProposalStage.proposalSent => 'PROPOSAL_SENT',
    ProposalStage.waitingClient => 'WAITING_CLIENT',
    ProposalStage.closed => 'CLOSED',
  };
}
