/// FEATURE-004 — checklist item confirmation state (never invents facts).
enum ProposalChecklistStatus { confirmed, unconfirmed, unknown }

extension ProposalChecklistStatusLabel on ProposalChecklistStatus {
  String get labelPt => switch (this) {
    ProposalChecklistStatus.confirmed => 'CONFIRMED',
    ProposalChecklistStatus.unconfirmed => 'UNCONFIRMED',
    ProposalChecklistStatus.unknown => 'UNKNOWN',
  };
}
