import '../play_decision_brief/play_decision_brief.dart';
import '../play_evidence_explorer/play_evidence_explorer.dart';
import '../play_evidence_link_coverage/play_evidence_link_coverage.dart';
import '../play_follow_up_continuity/play_follow_up_continuity.dart';
import '../play_guided_follow_ups/play_guided_follow_ups.dart';
import 'play_turn_artifact_kind.dart';
import 'play_turn_integrity_input.dart';
import 'play_turn_integrity_issue.dart';
import 'play_turn_integrity_issue_code.dart';
import 'play_turn_integrity_report.dart';

/// FEATURE-020 — deterministic structural integrity checks (pure Dart).
class LocalPlayTurnIntegrityEngine {
  const LocalPlayTurnIntegrityEngine();

  PlayTurnIntegrityReport compose(PlayTurnIntegrityInput input) {
    final byDedupe = <String, PlayTurnIntegrityIssue>{};

    void add(PlayTurnIntegrityIssue issue) {
      byDedupe.putIfAbsent(issue.dedupeKey, () => issue);
    }

    _checkEvidence(input, add);
    _checkLinkCoverage(input, add);
    _checkDecisionBrief(input, add);
    _checkGuidedFollowUps(input, add);
    _checkContinuation(input, add);
    _checkExactCross(input, add);

    return PlayTurnIntegrityReport(
      playMessageId: input.playMessageId,
      correlationId: input.correlationId,
      issues: byDedupe.values.toList(),
    );
  }

  void _checkEvidence(
    PlayTurnIntegrityInput input,
    void Function(PlayTurnIntegrityIssue) add,
  ) {
    final r = input.evidenceResult;
    if (r == null) return;
    final bundle = r.bundle;
    final kind = PlayTurnArtifactKind.evidence;

    if (bundle != null && bundle.messageId != input.playMessageId) {
      add(
        PlayTurnIntegrityIssue.related(
          code: PlayTurnIntegrityIssueCode.evidenceMessageMismatch,
          artifactKind: kind,
          relatedMaterial: 'msg|${bundle.messageId}',
        ),
      );
    }
    if (_bilateralConflict(input.correlationId, bundle?.correlationId)) {
      add(
        PlayTurnIntegrityIssue.related(
          code: PlayTurnIntegrityIssueCode.evidenceCorrelationMismatch,
          artifactKind: kind,
          relatedMaterial: 'corr|${bundle!.correlationId}',
        ),
      );
    }

    final coherent = _evidencePayloadCoherent(r.status, bundle);
    if (!coherent) {
      add(
        PlayTurnIntegrityIssue(
          code: PlayTurnIntegrityIssueCode.evidencePayloadMismatch,
          artifactKind: kind,
        ),
      );
    } else if (r.status == PlayEvidenceExplorerStatus.partial ||
        r.status == PlayEvidenceExplorerStatus.internalFallback) {
      add(
        PlayTurnIntegrityIssue(
          code: PlayTurnIntegrityIssueCode.evidenceUpstreamLimitation,
          artifactKind: kind,
        ),
      );
    }
  }

  bool _evidencePayloadCoherent(
    PlayEvidenceExplorerStatus status,
    PlayEvidenceBundle? bundle,
  ) {
    final present = bundle != null;
    final empty = bundle == null || bundle.empty;
    return switch (status) {
      PlayEvidenceExplorerStatus.available ||
      PlayEvidenceExplorerStatus.partial => present && !empty,
      PlayEvidenceExplorerStatus.noEvidence => empty,
      PlayEvidenceExplorerStatus.capabilityDisabled ||
      PlayEvidenceExplorerStatus.internalFallback => !present,
    };
  }

  void _checkLinkCoverage(
    PlayTurnIntegrityInput input,
    void Function(PlayTurnIntegrityIssue) add,
  ) {
    final r = input.linkCoverageResult;
    if (r == null) return;
    final coverage = r.coverage;
    final kind = PlayTurnArtifactKind.linkCoverage;

    if (coverage != null && coverage.messageId != input.playMessageId) {
      add(
        PlayTurnIntegrityIssue.related(
          code: PlayTurnIntegrityIssueCode.linkCoverageMessageMismatch,
          artifactKind: kind,
          relatedMaterial: 'msg|${coverage.messageId}',
        ),
      );
    }
    if (_bilateralConflict(input.correlationId, coverage?.correlationId)) {
      add(
        PlayTurnIntegrityIssue.related(
          code: PlayTurnIntegrityIssueCode.linkCoverageCorrelationMismatch,
          artifactKind: kind,
          relatedMaterial: 'corr|${coverage!.correlationId}',
        ),
      );
    }

    final coherent = _linkPayloadCoherent(r.status, coverage);
    if (!coherent) {
      add(
        PlayTurnIntegrityIssue(
          code: PlayTurnIntegrityIssueCode.linkCoveragePayloadMismatch,
          artifactKind: kind,
        ),
      );
    } else if (r.status == PlayEvidenceLinkCoverageStatus.partial ||
        r.status == PlayEvidenceLinkCoverageStatus.prerequisitesUnavailable ||
        r.status == PlayEvidenceLinkCoverageStatus.internalFallback) {
      add(
        PlayTurnIntegrityIssue(
          code: PlayTurnIntegrityIssueCode.linkCoverageUpstreamLimitation,
          artifactKind: kind,
        ),
      );
    }
  }

  bool _linkPayloadCoherent(
    PlayEvidenceLinkCoverageStatus status,
    PlayEvidenceLinkCoverage? coverage,
  ) {
    final present = coverage != null;
    final empty = coverage == null || coverage.empty;
    return switch (status) {
      PlayEvidenceLinkCoverageStatus.available ||
      PlayEvidenceLinkCoverageStatus.partial => present && !empty,
      PlayEvidenceLinkCoverageStatus.noReferences => empty,
      PlayEvidenceLinkCoverageStatus.capabilityDisabled ||
      PlayEvidenceLinkCoverageStatus.prerequisitesUnavailable ||
      PlayEvidenceLinkCoverageStatus.internalFallback => !present,
    };
  }

  void _checkDecisionBrief(
    PlayTurnIntegrityInput input,
    void Function(PlayTurnIntegrityIssue) add,
  ) {
    final r = input.decisionBriefResult;
    if (r == null) return;
    final brief = r.brief;
    final kind = PlayTurnArtifactKind.decisionBrief;

    if (brief != null && brief.messageId != input.playMessageId) {
      add(
        PlayTurnIntegrityIssue.related(
          code: PlayTurnIntegrityIssueCode.decisionBriefMessageMismatch,
          artifactKind: kind,
          relatedMaterial: 'msg|${brief.messageId}',
        ),
      );
    }
    if (_bilateralConflict(input.correlationId, brief?.correlationId)) {
      add(
        PlayTurnIntegrityIssue.related(
          code: PlayTurnIntegrityIssueCode.decisionBriefCorrelationMismatch,
          artifactKind: kind,
          relatedMaterial: 'corr|${brief!.correlationId}',
        ),
      );
    }

    final coherent = _briefPayloadCoherent(r.status, brief);
    if (!coherent) {
      add(
        PlayTurnIntegrityIssue(
          code: PlayTurnIntegrityIssueCode.decisionBriefPayloadMismatch,
          artifactKind: kind,
        ),
      );
    } else if (r.status == PlayDecisionBriefStatus.partial ||
        r.status == PlayDecisionBriefStatus.prerequisitesUnavailable ||
        r.status == PlayDecisionBriefStatus.internalFallback) {
      add(
        PlayTurnIntegrityIssue(
          code: PlayTurnIntegrityIssueCode.decisionBriefUpstreamLimitation,
          artifactKind: kind,
        ),
      );
    }
  }

  bool _briefPayloadCoherent(
    PlayDecisionBriefStatus status,
    PlayDecisionBrief? brief,
  ) {
    final present = brief != null;
    final empty = brief == null || brief.itemCount == 0;
    return switch (status) {
      PlayDecisionBriefStatus.available ||
      PlayDecisionBriefStatus.partial => present && !empty,
      PlayDecisionBriefStatus.noBrief => empty,
      PlayDecisionBriefStatus.capabilityDisabled ||
      PlayDecisionBriefStatus.prerequisitesUnavailable ||
      PlayDecisionBriefStatus.internalFallback => !present,
    };
  }

  void _checkGuidedFollowUps(
    PlayTurnIntegrityInput input,
    void Function(PlayTurnIntegrityIssue) add,
  ) {
    final r = input.guidedFollowUpsResult;
    if (r == null) return;
    final set = r.followUps;
    final kind = PlayTurnArtifactKind.guidedFollowUps;

    if (set != null && set.messageId != input.playMessageId) {
      add(
        PlayTurnIntegrityIssue.related(
          code: PlayTurnIntegrityIssueCode.guidedFollowUpsMessageMismatch,
          artifactKind: kind,
          relatedMaterial: 'msg|${set.messageId}',
        ),
      );
    }
    if (_bilateralConflict(input.correlationId, set?.correlationId)) {
      add(
        PlayTurnIntegrityIssue.related(
          code: PlayTurnIntegrityIssueCode.guidedFollowUpsCorrelationMismatch,
          artifactKind: kind,
          relatedMaterial: 'corr|${set!.correlationId}',
        ),
      );
    }

    final coherent = _guidedPayloadCoherent(r.status, set);
    if (!coherent) {
      add(
        PlayTurnIntegrityIssue(
          code: PlayTurnIntegrityIssueCode.guidedFollowUpsPayloadMismatch,
          artifactKind: kind,
        ),
      );
    } else if (r.status == PlayGuidedFollowUpsStatus.prerequisitesUnavailable ||
        r.status == PlayGuidedFollowUpsStatus.internalFallback) {
      add(
        PlayTurnIntegrityIssue(
          code: PlayTurnIntegrityIssueCode.guidedFollowUpsUpstreamLimitation,
          artifactKind: kind,
        ),
      );
    }
  }

  bool _guidedPayloadCoherent(
    PlayGuidedFollowUpsStatus status,
    PlayGuidedFollowUpsSet? set,
  ) {
    final present = set != null;
    final empty = set == null || set.items.isEmpty;
    return switch (status) {
      PlayGuidedFollowUpsStatus.available => present && !empty,
      PlayGuidedFollowUpsStatus.noFollowUps => empty,
      PlayGuidedFollowUpsStatus.capabilityDisabled ||
      PlayGuidedFollowUpsStatus.prerequisitesUnavailable ||
      PlayGuidedFollowUpsStatus.internalFallback => !present,
    };
  }

  void _checkContinuation(
    PlayTurnIntegrityInput input,
    void Function(PlayTurnIntegrityIssue) add,
  ) {
    final r = input.continuationResult;
    if (r == null) return;
    final c = r.continuation;
    final kind = PlayTurnArtifactKind.continuation;

    if (r.status == PlayFollowUpContinuationStatus.attached) {
      if (c == null) {
        add(
          PlayTurnIntegrityIssue(
            code: PlayTurnIntegrityIssueCode.continuationPayloadMismatch,
            artifactKind: kind,
          ),
        );
        return;
      }
      if (c.playMessageId != input.playMessageId) {
        add(
          PlayTurnIntegrityIssue.related(
            code: PlayTurnIntegrityIssueCode.continuationPlayMessageMismatch,
            artifactKind: kind,
            relatedMaterial: 'play|${c.playMessageId}',
          ),
        );
      }
      final userId = input.userMessageId;
      if (userId == null || c.userMessageId != userId) {
        add(
          PlayTurnIntegrityIssue.related(
            code: PlayTurnIntegrityIssueCode.continuationUserMessageMismatch,
            artifactKind: kind,
            relatedMaterial: 'user|${c.userMessageId}',
          ),
        );
      }
      if (c.correlationId != input.correlationId) {
        // Bilateral by definition for attached (both non-null).
        add(
          PlayTurnIntegrityIssue.related(
            code: PlayTurnIntegrityIssueCode.continuationCorrelationMismatch,
            artifactKind: kind,
            relatedMaterial: 'corr|${c.correlationId}',
          ),
        );
      }
      // attached + present is coherent for payload (identity issues separate).
      return;
    }

    // Non-attached: continuation must be absent.
    if (c != null) {
      add(
        PlayTurnIntegrityIssue(
          code: PlayTurnIntegrityIssueCode.continuationPayloadMismatch,
          artifactKind: kind,
        ),
      );
    } else if (r.status == PlayFollowUpContinuationStatus.staleAnchor ||
        r.status == PlayFollowUpContinuationStatus.mismatchedAnchor ||
        r.status == PlayFollowUpContinuationStatus.internalFallback) {
      add(
        PlayTurnIntegrityIssue(
          code: PlayTurnIntegrityIssueCode.continuationUpstreamLimitation,
          artifactKind: kind,
        ),
      );
    }
  }

  void _checkExactCross(
    PlayTurnIntegrityInput input,
    void Function(PlayTurnIntegrityIssue) add,
  ) {
    final link = input.linkCoverageResult?.coverage;
    if (link == null) return;

    final readable = _evidenceReadableForExact(input);
    final itemIds = readable
        ? {for (final i in input.evidenceResult!.bundle!.allItems) i.id}
        : const <String>{};

    for (final assoc in link.associations) {
      if (assoc.associationKind !=
          PlayEvidenceLinkAssociationKind.exactEvidenceMatch) {
        continue;
      }
      final sourceKeyMaterial = assoc.sourceLink.id;
      for (final evidenceItemId in assoc.evidenceItemIds) {
        if (!readable || !itemIds.contains(evidenceItemId)) {
          add(
            PlayTurnIntegrityIssue.related(
              code: PlayTurnIntegrityIssueCode.orphanExactEvidenceLink,
              artifactKind: PlayTurnArtifactKind.linkCoverage,
              relatedMaterial: 'orphan|$sourceKeyMaterial|$evidenceItemId',
            ),
          );
        }
      }
    }
  }

  bool _evidenceReadableForExact(PlayTurnIntegrityInput input) {
    final r = input.evidenceResult;
    if (r == null) return false;
    if (r.status != PlayEvidenceExplorerStatus.available &&
        r.status != PlayEvidenceExplorerStatus.partial) {
      return false;
    }
    final b = r.bundle;
    if (b == null || b.empty) return false;
    if (b.messageId != input.playMessageId) return false;
    if (_bilateralConflict(input.correlationId, b.correlationId)) return false;
    return true;
  }

  bool _bilateralConflict(String inputCorr, String? artifactCorr) {
    if (artifactCorr == null) return false;
    return artifactCorr != inputCorr;
  }
}
