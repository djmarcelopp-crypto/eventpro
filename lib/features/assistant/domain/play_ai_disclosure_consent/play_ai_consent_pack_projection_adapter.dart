import '../play_grounded_context_pack/play_grounded_context_budget.dart';
import '../play_grounded_context_pack/play_grounded_context_pack_result.dart';
import '../play_grounded_context_pack/play_grounded_context_pack_status.dart';
import '../play_grounded_context_pack/play_grounded_context_policy.dart';
import '../play_grounded_context_pack/play_grounded_context_types.dart';
import 'play_ai_consent_pack_projection.dart';
import 'play_ai_consent_types.dart';

/// FEATURE-022 — sole adapter allowed to import FEATURE-021 pack models.
///
/// Reads only enums, flags, counts and opaque ids — never entry content.
class PlayAiConsentPackProjectionAdapter {
  const PlayAiConsentPackProjectionAdapter();

  /// Returns null when result cannot yield a structural projection.
  PlayAiConsentPackProjection? project(
    PlayGroundedContextPackResult result, {
    required String playMessageId,
    String? correlationId,
  }) {
    final pack = result.pack;
    if (pack == null) return null;

    final kindHist = <PlayAiConsentProjectedEntryKind, int>{};
    final supportHist = <PlayAiConsentProjectedSupport, int>{};
    var hasLimitations = false;
    var hasTruncated = false;
    for (final e in pack.entries) {
      // Structural fields only — never read entry content.
      final kind = _mapEntryKind(e.kind);
      final support = _mapSupport(e.support);
      kindHist[kind] = (kindHist[kind] ?? 0) + 1;
      supportHist[support] = (supportHist[support] ?? 0) + 1;
      if (kind == PlayAiConsentProjectedEntryKind.limitation) {
        hasLimitations = true;
      }
      if (e.truncated) hasTruncated = true;
    }

    return PlayAiConsentPackProjection(
      playMessageId: pack.playMessageId,
      correlationId: pack.correlationId,
      packId: pack.id,
      integrityReportKey: pack.integrityReportKey,
      projectedPackStatus: _mapStatus(result.status),
      policyVersion: PlayGroundedContextPolicy.policyVersion,
      budgetVersion: PlayGroundedContextBudget.budgetVersion,
      entryCount: pack.entryCount,
      sourceCount: pack.sourceCount,
      totalScalars: pack.totalScalars,
      truncatedEntries: pack.truncatedEntries,
      truncatedByBudget: pack.truncatedByBudget,
      materialSanitizations: pack.materialSanitizations,
      duplicatesCollapsed: pack.duplicatesCollapsed,
      continuityRejected: pack.continuityRejected,
      sourcesExcludedByBudget: pack.sourcesExcludedByBudget,
      entryKindHistogram: kindHist,
      supportHistogram: supportHist,
      hasSources: pack.sourceCount > 0,
      hasTruncatedEntries: hasTruncated || pack.truncatedEntries > 0,
      hasLimitations: hasLimitations,
    );
  }

  static PlayAiConsentProjectedPackStatus _mapStatus(
    PlayGroundedContextPackStatus status,
  ) {
    switch (status) {
      case PlayGroundedContextPackStatus.ready:
        return PlayAiConsentProjectedPackStatus.ready;
      case PlayGroundedContextPackStatus.readyWithLimitations:
        return PlayAiConsentProjectedPackStatus.readyWithLimitations;
      default:
        return PlayAiConsentProjectedPackStatus.unavailable;
    }
  }

  static PlayAiConsentProjectedEntryKind _mapEntryKind(
    PlayGroundedContextEntryKind kind,
  ) => switch (kind) {
    PlayGroundedContextEntryKind.limitation =>
      PlayAiConsentProjectedEntryKind.limitation,
    PlayGroundedContextEntryKind.continuity =>
      PlayAiConsentProjectedEntryKind.continuity,
    PlayGroundedContextEntryKind.responseFact =>
      PlayAiConsentProjectedEntryKind.responseFact,
    PlayGroundedContextEntryKind.evidenceFact =>
      PlayAiConsentProjectedEntryKind.evidenceFact,
    PlayGroundedContextEntryKind.correlation =>
      PlayAiConsentProjectedEntryKind.correlation,
    PlayGroundedContextEntryKind.decision =>
      PlayAiConsentProjectedEntryKind.decision,
  };

  static PlayAiConsentProjectedSupport _mapSupport(
    PlayGroundedContextSupport support,
  ) => switch (support) {
    PlayGroundedContextSupport.supported =>
      PlayAiConsentProjectedSupport.supported,
    PlayGroundedContextSupport.partiallySupported =>
      PlayAiConsentProjectedSupport.partiallySupported,
    PlayGroundedContextSupport.structuralOnly =>
      PlayAiConsentProjectedSupport.structuralOnly,
  };

  static bool isUsableStatus(PlayGroundedContextPackStatus status) =>
      status == PlayGroundedContextPackStatus.ready ||
      status == PlayGroundedContextPackStatus.readyWithLimitations;
}
