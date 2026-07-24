import 'commercial_opportunity_type.dart';

/// FEATURE-001 CP-05 — commercial opportunity (suggest only; never sells/executes).
class CommercialOpportunity {
  const CommercialOpportunity({
    required this.opportunityId,
    required this.type,
    required this.confidence,
    required this.justification,
    required this.estimatedImpact,
    required this.recommendation,
  });

  final String opportunityId;
  final CommercialOpportunityType type;
  final double confidence;
  final String justification;
  final String estimatedImpact;
  final String recommendation;

  Map<String, Object?> toDeterministicMap() => {
    'opportunityId': opportunityId,
    'type': type.labelPt,
    'confidence': confidence,
    'justification': justification,
    'estimatedImpact': estimatedImpact,
    'recommendation': recommendation,
    'executes': false,
    'createsQuote': false,
    'createsContract': false,
  };
}
