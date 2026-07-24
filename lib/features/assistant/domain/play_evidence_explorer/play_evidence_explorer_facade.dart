import 'play_evidence_explorer_engine.dart';
import 'play_evidence_explorer_input.dart';
import 'play_evidence_explorer_observation.dart';
import 'play_evidence_explorer_result.dart';
import 'play_evidence_explorer_status.dart';

/// FEATURE-015 — capability-gated facade (always callable once per turn).
class LocalPlayEvidenceExplorerFacade {
  LocalPlayEvidenceExplorerFacade({
    required bool canPlayEvidenceExplorer,
    DateTime Function()? clock,
    LocalPlayEvidenceExplorerEngine? engine,
  }) : _enabled = canPlayEvidenceExplorer,
       _clock = clock ?? DateTime.now,
       _engine = engine ?? const LocalPlayEvidenceExplorerEngine();

  final bool _enabled;
  final DateTime Function() _clock;
  final LocalPlayEvidenceExplorerEngine _engine;

  int _evidenceBundlesBuilt = 0;
  int _evidenceGroupsBuilt = 0;
  int _evidenceItemsBuilt = 0;
  int _duplicateEvidenceCollapsed = 0;
  int _linkIntentsEmitted = 0;
  int _unavailableSources = 0;
  int _evidenceFallbacks = 0;

  int get evidenceBundlesBuilt => _evidenceBundlesBuilt;
  int get evidenceGroupsBuilt => _evidenceGroupsBuilt;
  int get evidenceItemsBuilt => _evidenceItemsBuilt;
  int get duplicateEvidenceCollapsed => _duplicateEvidenceCollapsed;
  int get linkIntentsEmitted => _linkIntentsEmitted;
  int get unavailableSources => _unavailableSources;
  int get evidenceFallbacks => _evidenceFallbacks;

  /// Always invoked once per PLAY turn — decisions live here, not in pipeline gates.
  PlayEvidenceExplorerResult explore(PlayEvidenceExplorerInput input) {
    final started = _clock().toUtc();
    if (!_enabled) {
      return PlayEvidenceExplorerResult(
        status: PlayEvidenceExplorerStatus.capabilityDisabled,
        observation: _obs(started),
      );
    }
    if (!input.hasUsableBlueprint) {
      return PlayEvidenceExplorerResult(
        status: PlayEvidenceExplorerStatus.noEvidence,
        observation: _obs(started),
      );
    }
    try {
      final bundle = _engine.explore(
        blueprint: input.blueprint!,
        messageId: input.messageId,
        correlationId: input.correlationId,
      );
      if (bundle.empty) {
        return PlayEvidenceExplorerResult(
          status: PlayEvidenceExplorerStatus.noEvidence,
          bundle: bundle,
          observation: _obs(started),
        );
      }
      _evidenceBundlesBuilt++;
      _evidenceGroupsBuilt += bundle.groups.length;
      _evidenceItemsBuilt += bundle.itemCount;
      _duplicateEvidenceCollapsed += bundle.duplicateEvidenceCollapsed;
      _linkIntentsEmitted += bundle.linkIntentCount;
      _unavailableSources += bundle.unavailableSourceCount;

      final status = bundle.unavailableSourceCount > 0
          ? PlayEvidenceExplorerStatus.partial
          : PlayEvidenceExplorerStatus.available;
      return PlayEvidenceExplorerResult(
        status: status,
        bundle: bundle,
        observation: _obs(started),
      );
    } catch (e) {
      _evidenceFallbacks++;
      return PlayEvidenceExplorerResult(
        status: PlayEvidenceExplorerStatus.internalFallback,
        errorLabel: e.runtimeType.toString(),
        observation: _obs(started),
      );
    }
  }

  PlayEvidenceExplorerObservation snapshotObservation() =>
      PlayEvidenceExplorerObservation(
        evidenceBundlesBuilt: _evidenceBundlesBuilt,
        evidenceGroupsBuilt: _evidenceGroupsBuilt,
        evidenceItemsBuilt: _evidenceItemsBuilt,
        duplicateEvidenceCollapsed: _duplicateEvidenceCollapsed,
        linkIntentsEmitted: _linkIntentsEmitted,
        unavailableSources: _unavailableSources,
        evidenceFallbacks: _evidenceFallbacks,
      );

  PlayEvidenceExplorerObservation _obs(DateTime started) {
    final ms = _clock().toUtc().difference(started).inMilliseconds;
    return PlayEvidenceExplorerObservation(
      evidenceBundlesBuilt: _evidenceBundlesBuilt,
      evidenceGroupsBuilt: _evidenceGroupsBuilt,
      evidenceItemsBuilt: _evidenceItemsBuilt,
      duplicateEvidenceCollapsed: _duplicateEvidenceCollapsed,
      linkIntentsEmitted: _linkIntentsEmitted,
      unavailableSources: _unavailableSources,
      evidenceFallbacks: _evidenceFallbacks,
      durationMs: ms < 0 ? 0 : ms,
    );
  }
}
