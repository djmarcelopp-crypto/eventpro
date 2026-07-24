import 'context_entity.dart';
import 'context_reference.dart';
import 'context_resolution_status.dart';

/// FEATURE-011 — resolution result (never invents missing entities).
class ContextResolution {
  const ContextResolution({
    required this.status,
    this.reference,
    this.entity,
    this.enrichedPhrase,
    this.reason = '',
  });

  final ContextResolutionStatus status;
  final ContextReference? reference;
  final ContextEntity? entity;
  final String? enrichedPhrase;
  final String reason;

  bool get isResolved => status == ContextResolutionStatus.resolved;

  Map<String, Object?> toDeterministicMap() => {
    'status': status.labelPt,
    'hasEntity': entity != null,
    'enrichedLength': enrichedPhrase?.length ?? 0,
    'reason': reason,
    'invents': false,
  };
}
