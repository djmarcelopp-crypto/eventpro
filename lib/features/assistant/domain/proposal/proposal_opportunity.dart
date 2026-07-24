import 'proposal_opportunity_type.dart';

/// FEATURE-004 — commercial opportunity suggestion (never sells / never quotes).
class ProposalOpportunity {
  const ProposalOpportunity({
    required this.id,
    required this.type,
    required this.justification,
    this.confidence = 0.5,
  });

  final String id;
  final ProposalOpportunityType type;
  final String justification;
  final double confidence;

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'type': type.labelPt,
    'justification': justification,
    'confidence': confidence,
    'createsQuote': false,
    'altersErp': false,
  };
}
