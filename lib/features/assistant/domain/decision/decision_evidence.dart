import 'decision_source.dart';

/// CP-4 — single evidence item (only from available artifacts).
class DecisionEvidence {
  const DecisionEvidence({
    required this.id,
    required this.source,
    required this.description,
    required this.type,
    required this.reliability,
    this.field,
    this.value,
  });

  final String id;
  final DecisionSourceKind source;
  final String description;
  final DecisionEvidenceType type;
  final DecisionEvidenceReliability reliability;
  final String? field;
  final Object? value;

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'source': source.labelPt,
    'description': description,
    'type': type.name,
    'reliability': reliability.labelPt,
    'field': field,
    'value': value?.toString(),
    'invented': false,
  };
}
