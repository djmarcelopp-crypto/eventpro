import '../play_grounded_context_pack/play_grounded_context_budget.dart';
import '../play_grounded_context_pack/play_grounded_context_pack_result.dart';
import '../play_grounded_context_pack/play_grounded_context_pack_status.dart';
import '../play_grounded_context_pack/play_grounded_context_policy.dart';
import '../play_grounded_context_pack/play_grounded_context_types.dart';
import 'play_consented_request_pack_projection.dart';
import 'play_consented_request_types.dart';

/// FEATURE-023 — sole adapter allowed to import FEATURE-021 pack models.
class PlayConsentedRequestPackProjectionAdapter {
  const PlayConsentedRequestPackProjectionAdapter();

  PlayConsentedRequestPackProjection? project(
    PlayGroundedContextPackResult result, {
    required String playMessageId,
    String? correlationId,
  }) {
    final pack = result.pack;
    if (pack == null) return null;

    final entries = <PlayConsentedRequestProjectedEntry>[];
    for (final e in pack.entries) {
      entries.add(
        PlayConsentedRequestProjectedEntry(
          kind: _mapKind(e.kind),
          support: _mapSupport(e.support),
          text: e.text,
          truncated: e.truncated,
          opaqueSourceKeys: e.opaqueSourceKeys,
          opaqueEvidenceKeys: e.opaqueEvidenceKeys,
        ),
      );
    }

    return PlayConsentedRequestPackProjection(
      playMessageId: pack.playMessageId,
      correlationId: pack.correlationId,
      packId: pack.id,
      integrityReportKey: pack.integrityReportKey,
      projectedPackStatus: _mapStatus(result.status),
      policyVersion: PlayGroundedContextPolicy.policyVersion,
      budgetVersion: PlayGroundedContextBudget.budgetVersion,
      entries: entries,
    );
  }

  static PlayConsentedRequestProjectedPackStatus _mapStatus(
    PlayGroundedContextPackStatus status,
  ) {
    switch (status) {
      case PlayGroundedContextPackStatus.ready:
        return PlayConsentedRequestProjectedPackStatus.ready;
      case PlayGroundedContextPackStatus.readyWithLimitations:
        return PlayConsentedRequestProjectedPackStatus.readyWithLimitations;
      default:
        return PlayConsentedRequestProjectedPackStatus.unavailable;
    }
  }

  static PlayConsentedRequestProjectedEntryKind _mapKind(
    PlayGroundedContextEntryKind kind,
  ) => switch (kind) {
    PlayGroundedContextEntryKind.limitation =>
      PlayConsentedRequestProjectedEntryKind.limitation,
    PlayGroundedContextEntryKind.continuity =>
      PlayConsentedRequestProjectedEntryKind.continuity,
    PlayGroundedContextEntryKind.responseFact =>
      PlayConsentedRequestProjectedEntryKind.responseFact,
    PlayGroundedContextEntryKind.evidenceFact =>
      PlayConsentedRequestProjectedEntryKind.evidenceFact,
    PlayGroundedContextEntryKind.correlation =>
      PlayConsentedRequestProjectedEntryKind.correlation,
    PlayGroundedContextEntryKind.decision =>
      PlayConsentedRequestProjectedEntryKind.decision,
  };

  static PlayConsentedRequestProjectedSupport _mapSupport(
    PlayGroundedContextSupport support,
  ) => switch (support) {
    PlayGroundedContextSupport.supported =>
      PlayConsentedRequestProjectedSupport.supported,
    PlayGroundedContextSupport.partiallySupported =>
      PlayConsentedRequestProjectedSupport.partiallySupported,
    PlayGroundedContextSupport.structuralOnly =>
      PlayConsentedRequestProjectedSupport.structuralOnly,
  };
}
