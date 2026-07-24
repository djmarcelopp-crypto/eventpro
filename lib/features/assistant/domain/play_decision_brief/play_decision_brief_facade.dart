import 'play_decision_brief_coverage.dart';
import 'play_decision_brief_engine.dart';
import 'play_decision_brief_input.dart';
import 'play_decision_brief_model.dart';
import 'play_decision_brief_observation.dart';
import 'play_decision_brief_result.dart';
import 'play_decision_brief_section_kind.dart';
import 'play_decision_brief_status.dart';

/// FEATURE-016 — capability-gated facade (always callable once per turn).
class LocalPlayDecisionBriefFacade {
  LocalPlayDecisionBriefFacade({
    required bool canPlayDecisionBrief,
    DateTime Function()? clock,
    LocalPlayDecisionBriefEngine? engine,
  }) : _enabled = canPlayDecisionBrief,
       _clock = clock ?? DateTime.now,
       _engine = engine ?? const LocalPlayDecisionBriefEngine();

  final bool _enabled;
  final DateTime Function() _clock;
  final LocalPlayDecisionBriefEngine _engine;

  int _decisionBriefsBuilt = 0;
  int _decisionBriefSectionsBuilt = 0;
  int _decisionBriefItemsBuilt = 0;
  int _decisionBriefEvidenceRefsLinked = 0;
  int _decisionBriefDuplicatesCollapsed = 0;
  int _decisionBriefPartial = 0;
  int _decisionBriefFallbacks = 0;

  int get decisionBriefsBuilt => _decisionBriefsBuilt;
  int get decisionBriefSectionsBuilt => _decisionBriefSectionsBuilt;
  int get decisionBriefItemsBuilt => _decisionBriefItemsBuilt;
  int get decisionBriefEvidenceRefsLinked => _decisionBriefEvidenceRefsLinked;
  int get decisionBriefDuplicatesCollapsed => _decisionBriefDuplicatesCollapsed;
  int get decisionBriefPartial => _decisionBriefPartial;
  int get decisionBriefFallbacks => _decisionBriefFallbacks;

  /// Always invoked once per PLAY turn — decisions live here, not in pipeline gates.
  PlayDecisionBriefResult compose(PlayDecisionBriefInput input) {
    final started = _clock().toUtc();
    if (!_enabled) {
      return PlayDecisionBriefResult(
        status: PlayDecisionBriefStatus.capabilityDisabled,
        observation: _obs(started),
      );
    }
    if (!input.hasUsablePrerequisites) {
      return PlayDecisionBriefResult(
        status: PlayDecisionBriefStatus.prerequisitesUnavailable,
        observation: _obs(started),
      );
    }
    try {
      final brief = _engine.compose(
        messageId: input.messageId,
        blueprint: input.blueprint!,
        evidenceResult: input.evidenceResult!,
        correlationId: input.correlationId,
      );

      // itemCount == 0 → noBrief even when coverage summary is present.
      if (brief.itemCount == 0) {
        return PlayDecisionBriefResult(
          status: PlayDecisionBriefStatus.noBrief,
          brief: brief,
          observation: _obs(started),
        );
      }

      _decisionBriefsBuilt++;
      _decisionBriefSectionsBuilt += brief.sections.length;
      _decisionBriefItemsBuilt += brief.itemCount;
      _decisionBriefEvidenceRefsLinked += brief.evidenceRefCount;
      _decisionBriefDuplicatesCollapsed += brief.duplicateItemsCollapsed;

      final status = _statusFor(brief);
      if (status == PlayDecisionBriefStatus.partial) {
        _decisionBriefPartial++;
      }

      return PlayDecisionBriefResult(
        status: status,
        brief: brief,
        observation: _obs(started),
      );
    } catch (e) {
      _decisionBriefFallbacks++;
      return PlayDecisionBriefResult(
        status: PlayDecisionBriefStatus.internalFallback,
        errorLabel: e.runtimeType.toString(),
        observation: _obs(started),
      );
    }
  }

  PlayDecisionBriefStatus _statusFor(PlayDecisionBrief brief) {
    final hasLimitations = brief.sections.any(
      (s) =>
          s.kind == PlayDecisionBriefSectionKind.limitations &&
          s.items.isNotEmpty,
    );
    if (hasLimitations ||
        brief.overallCoverage == PlayDecisionBriefCoverage.partiallySupported ||
        brief.overallCoverage == PlayDecisionBriefCoverage.unsupported) {
      return PlayDecisionBriefStatus.partial;
    }
    return PlayDecisionBriefStatus.available;
  }

  PlayDecisionBriefObservation snapshotObservation() =>
      PlayDecisionBriefObservation(
        decisionBriefsBuilt: _decisionBriefsBuilt,
        decisionBriefSectionsBuilt: _decisionBriefSectionsBuilt,
        decisionBriefItemsBuilt: _decisionBriefItemsBuilt,
        decisionBriefEvidenceRefsLinked: _decisionBriefEvidenceRefsLinked,
        decisionBriefDuplicatesCollapsed: _decisionBriefDuplicatesCollapsed,
        decisionBriefPartial: _decisionBriefPartial,
        decisionBriefFallbacks: _decisionBriefFallbacks,
      );

  PlayDecisionBriefObservation _obs(DateTime started) {
    final ms = _clock().toUtc().difference(started).inMilliseconds;
    return PlayDecisionBriefObservation(
      decisionBriefsBuilt: _decisionBriefsBuilt,
      decisionBriefSectionsBuilt: _decisionBriefSectionsBuilt,
      decisionBriefItemsBuilt: _decisionBriefItemsBuilt,
      decisionBriefEvidenceRefsLinked: _decisionBriefEvidenceRefsLinked,
      decisionBriefDuplicatesCollapsed: _decisionBriefDuplicatesCollapsed,
      decisionBriefPartial: _decisionBriefPartial,
      decisionBriefFallbacks: _decisionBriefFallbacks,
      durationMs: ms < 0 ? 0 : ms,
    );
  }
}
