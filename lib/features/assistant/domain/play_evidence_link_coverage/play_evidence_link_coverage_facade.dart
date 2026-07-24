import 'play_evidence_link_coverage_engine.dart';
import 'play_evidence_link_coverage_input.dart';
import 'play_evidence_link_coverage_observation.dart';
import 'play_evidence_link_coverage_result.dart';
import 'play_evidence_link_coverage_status.dart';

/// FEATURE-019 — capability-gated facade (always callable once per turn).
class LocalPlayEvidenceLinkCoverageFacade {
  LocalPlayEvidenceLinkCoverageFacade({
    required bool canPlayEvidenceLinkCoverage,
    DateTime Function()? clock,
    LocalPlayEvidenceLinkCoverageEngine? engine,
  }) : _enabled = canPlayEvidenceLinkCoverage,
       _clock = clock ?? DateTime.now,
       _engine = engine ?? const LocalPlayEvidenceLinkCoverageEngine();

  final bool _enabled;
  final DateTime Function() _clock;
  final LocalPlayEvidenceLinkCoverageEngine _engine;

  int _linkCoverageBundlesBuilt = 0;
  int _toolReferencesSeen = 0;
  int _toolReferencesAccepted = 0;
  int _toolReferencesRejected = 0;
  int _duplicateLinksCollapsed = 0;
  int _exactEvidenceAssociations = 0;
  int _consultedSourceLinks = 0;
  int _linkCoverageEmpty = 0;
  int _linkCoverageFallbacks = 0;

  int get linkCoverageBundlesBuilt => _linkCoverageBundlesBuilt;
  int get toolReferencesSeen => _toolReferencesSeen;
  int get toolReferencesAccepted => _toolReferencesAccepted;
  int get toolReferencesRejected => _toolReferencesRejected;
  int get duplicateLinksCollapsed => _duplicateLinksCollapsed;
  int get exactEvidenceAssociations => _exactEvidenceAssociations;
  int get consultedSourceLinks => _consultedSourceLinks;
  int get linkCoverageEmpty => _linkCoverageEmpty;
  int get linkCoverageFallbacks => _linkCoverageFallbacks;

  /// Always invoked once per PLAY turn that reaches the stage.
  PlayEvidenceLinkCoverageResult compose(PlayEvidenceLinkCoverageInput input) {
    final started = _clock().toUtc();
    if (!_enabled) {
      return PlayEvidenceLinkCoverageResult(
        status: PlayEvidenceLinkCoverageStatus.capabilityDisabled,
        observation: _obs(started),
      );
    }
    if (input.hasHardPrerequisitesConflict) {
      return PlayEvidenceLinkCoverageResult(
        status: PlayEvidenceLinkCoverageStatus.prerequisitesUnavailable,
        observation: _obs(started),
      );
    }
    try {
      final out = _engine.compose(input);
      _toolReferencesSeen += out.toolReferencesSeen;
      _toolReferencesAccepted += out.toolReferencesAccepted;
      _toolReferencesRejected += out.toolReferencesRejected;
      _duplicateLinksCollapsed += out.duplicateLinksCollapsed;

      if (out.toolReferencesAccepted == 0) {
        _linkCoverageEmpty++;
        return PlayEvidenceLinkCoverageResult(
          status: PlayEvidenceLinkCoverageStatus.noReferences,
          coverage: out.coverage.empty ? out.coverage : null,
          observation: _obs(started),
        );
      }

      _linkCoverageBundlesBuilt++;
      _exactEvidenceAssociations += out.coverage.exactCount;
      _consultedSourceLinks += out.coverage.consultedCount;

      // Status available/partial considers rejected BEFORE dedupe.
      final status = out.toolReferencesRejected == 0
          ? PlayEvidenceLinkCoverageStatus.available
          : PlayEvidenceLinkCoverageStatus.partial;

      return PlayEvidenceLinkCoverageResult(
        status: status,
        coverage: out.coverage,
        observation: _obs(started),
      );
    } catch (e) {
      _linkCoverageFallbacks++;
      return PlayEvidenceLinkCoverageResult(
        status: PlayEvidenceLinkCoverageStatus.internalFallback,
        errorLabel: e.runtimeType.toString(),
        observation: _obs(started),
      );
    }
  }

  PlayEvidenceLinkCoverageObservation snapshotObservation() =>
      PlayEvidenceLinkCoverageObservation(
        linkCoverageBundlesBuilt: _linkCoverageBundlesBuilt,
        toolReferencesSeen: _toolReferencesSeen,
        toolReferencesAccepted: _toolReferencesAccepted,
        toolReferencesRejected: _toolReferencesRejected,
        duplicateLinksCollapsed: _duplicateLinksCollapsed,
        exactEvidenceAssociations: _exactEvidenceAssociations,
        consultedSourceLinks: _consultedSourceLinks,
        linkCoverageEmpty: _linkCoverageEmpty,
        linkCoverageFallbacks: _linkCoverageFallbacks,
      );

  PlayEvidenceLinkCoverageObservation _obs(DateTime started) {
    final ms = _clock().toUtc().difference(started).inMilliseconds;
    return PlayEvidenceLinkCoverageObservation(
      linkCoverageBundlesBuilt: _linkCoverageBundlesBuilt,
      toolReferencesSeen: _toolReferencesSeen,
      toolReferencesAccepted: _toolReferencesAccepted,
      toolReferencesRejected: _toolReferencesRejected,
      duplicateLinksCollapsed: _duplicateLinksCollapsed,
      exactEvidenceAssociations: _exactEvidenceAssociations,
      consultedSourceLinks: _consultedSourceLinks,
      linkCoverageEmpty: _linkCoverageEmpty,
      linkCoverageFallbacks: _linkCoverageFallbacks,
      durationMs: ms < 0 ? 0 : ms,
    );
  }
}
