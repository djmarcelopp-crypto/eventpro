import '../play_evidence_explorer/play_evidence_explorer_result.dart';
import '../play_evidence_explorer/play_evidence_explorer_status.dart';
import '../tools/assistant_tool.dart';

/// FEATURE-019 — typed input (references list only; never full tool result).
class PlayEvidenceLinkCoverageInput {
  factory PlayEvidenceLinkCoverageInput({
    required String messageId,
    required List<AssistantToolReference> references,
    String? correlationId,
    PlayEvidenceExplorerResult? evidenceResult,
  }) {
    if (messageId.trim().isEmpty) {
      throw ArgumentError.value(messageId, 'messageId', 'must be non-empty');
    }
    return PlayEvidenceLinkCoverageInput._(
      messageId: messageId,
      correlationId: correlationId,
      references: List.unmodifiable(
        List<AssistantToolReference>.of(references),
      ),
      evidenceResult: evidenceResult,
    );
  }

  const PlayEvidenceLinkCoverageInput._({
    required this.messageId,
    required this.references,
    this.correlationId,
    this.evidenceResult,
  });

  final String messageId;
  final String? correlationId;
  final List<AssistantToolReference> references;
  final PlayEvidenceExplorerResult? evidenceResult;

  /// available/partial with null bundle → hard failure.
  bool get hasMissingBundleOnReadableEvidence {
    final r = evidenceResult;
    if (r == null) return false;
    return (r.status == PlayEvidenceExplorerStatus.available ||
            r.status == PlayEvidenceExplorerStatus.partial) &&
        r.bundle == null;
  }

  /// Any present bundle with divergent messageId → hard failure.
  bool get hasMessageIdConflict {
    final b = evidenceResult?.bundle;
    return b != null && b.messageId != messageId;
  }

  /// Bilateral correlationId conflict → hard failure.
  bool get hasCorrelationIdConflict {
    final inputCorr = correlationId;
    if (inputCorr == null) return false;
    final bundleCorr = evidenceResult?.bundle?.correlationId;
    return bundleCorr != null && bundleCorr != inputCorr;
  }

  bool get hasHardPrerequisitesConflict =>
      hasMissingBundleOnReadableEvidence ||
      hasMessageIdConflict ||
      hasCorrelationIdConflict;

  /// Exact match only when 015 is available/partial with an aligned bundle.
  bool get allowsExactEvidenceMatch {
    if (hasHardPrerequisitesConflict) return false;
    final r = evidenceResult;
    if (r == null) return false;
    if (r.status != PlayEvidenceExplorerStatus.available &&
        r.status != PlayEvidenceExplorerStatus.partial) {
      return false;
    }
    final b = r.bundle;
    return b != null && b.messageId == messageId;
  }

  Map<String, Object?> toDeterministicMap() => {
    'messageId': messageId,
    'hasCorrelationId': correlationId != null,
    'referenceCount': references.length,
    'hasEvidenceResult': evidenceResult != null,
    'allowsExactEvidenceMatch': allowsExactEvidenceMatch,
    'hasHardPrerequisitesConflict': hasHardPrerequisitesConflict,
  };
}
