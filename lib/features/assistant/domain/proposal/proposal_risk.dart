import 'proposal_risk_type.dart';

/// FEATURE-004 — proposal risk with explicit reason.
class ProposalRisk {
  const ProposalRisk({
    required this.id,
    required this.type,
    required this.reason,
    this.severity = 'ATTENTION',
  });

  final String id;
  final ProposalRiskType type;
  final String reason;
  final String severity;

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'type': type.labelPt,
    'reason': reason,
    'severity': severity,
  };
}
