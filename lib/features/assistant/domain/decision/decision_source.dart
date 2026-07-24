/// Origin of a decision evidence item (never invented).
enum DecisionSourceKind { conversation, context, goal, plan, draft, capability }

extension DecisionSourceKindLabel on DecisionSourceKind {
  String get labelPt => switch (this) {
    DecisionSourceKind.conversation => 'Conversation',
    DecisionSourceKind.context => 'Context',
    DecisionSourceKind.goal => 'Goal',
    DecisionSourceKind.plan => 'ExecutionPlan',
    DecisionSourceKind.draft => 'Draft',
    DecisionSourceKind.capability => 'Capability',
  };
}

/// Evidence reliability band (derived from source completeness).
enum DecisionEvidenceReliability { low, medium, high }

extension DecisionEvidenceReliabilityLabel on DecisionEvidenceReliability {
  String get labelPt => switch (this) {
    DecisionEvidenceReliability.low => 'LOW',
    DecisionEvidenceReliability.medium => 'MEDIUM',
    DecisionEvidenceReliability.high => 'HIGH',
  };
}

/// Evidence type classification.
enum DecisionEvidenceType { fact, reference, status, field, step, capability }
