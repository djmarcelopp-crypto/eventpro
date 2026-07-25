import 'play_grounded_context_pack_engine.dart';
import 'play_grounded_context_pack_input.dart';
import 'play_grounded_context_pack_observation.dart';
import 'play_grounded_context_pack_result.dart';
import 'play_grounded_context_pack_status.dart';

/// FEATURE-021 — capability-gated facade (always callable once per turn).
class LocalPlayGroundedContextPackFacade {
  LocalPlayGroundedContextPackFacade({
    required bool canPlayGroundedContextPack,
    DateTime Function()? clock,
    LocalPlayGroundedContextPackEngine? engine,
  }) : _enabled = canPlayGroundedContextPack,
       _clock = clock ?? DateTime.now,
       _engine = engine ?? const LocalPlayGroundedContextPackEngine();

  final bool _enabled;
  final DateTime Function() _clock;
  final LocalPlayGroundedContextPackEngine _engine;

  int _packsBuilt = 0;
  int _entriesBuilt = 0;
  int _scalarsTotal = 0;
  int _truncatedEntries = 0;
  int _truncatedByBudget = 0;
  int _duplicatesCollapsed = 0;
  int _continuityRejected = 0;
  int _materialSanitizations = 0;
  int _sourcesIncluded = 0;
  int _sourcesExcludedByBudget = 0;
  int _integrityBlocked = 0;
  int _prerequisitesBlocked = 0;
  int _fallbacks = 0;

  PlayGroundedContextPackResult compose(PlayGroundedContextPackInput input) {
    final started = _clock().toUtc();
    if (!_enabled) {
      return PlayGroundedContextPackResult(
        status: PlayGroundedContextPackStatus.capabilityDisabled,
        observation: _obs(started),
      );
    }
    try {
      final out = _engine.compose(input);
      switch (out.status) {
        case PlayGroundedContextPackStatus.integrityBlocked:
          _integrityBlocked++;
        case PlayGroundedContextPackStatus.prerequisitesUnavailable:
          _prerequisitesBlocked++;
        case PlayGroundedContextPackStatus.ready:
        case PlayGroundedContextPackStatus.readyWithLimitations:
          _packsBuilt++;
          final pack = out.pack;
          if (pack != null) {
            _entriesBuilt += pack.entryCount;
            _scalarsTotal += pack.totalScalars;
            _sourcesIncluded += pack.sourceCount;
          }
        case PlayGroundedContextPackStatus.noContext:
          break;
        default:
          break;
      }
      _truncatedEntries += out.truncatedEntries;
      _truncatedByBudget += out.truncatedByBudget;
      _duplicatesCollapsed += out.duplicatesCollapsed;
      _continuityRejected += out.continuityRejected;
      _materialSanitizations += out.materialSanitizations;
      _sourcesExcludedByBudget += out.sourcesExcludedByBudget;

      return PlayGroundedContextPackResult(
        status: out.status,
        pack: out.pack,
        observation: _obs(started),
      );
    } catch (e) {
      _fallbacks++;
      return PlayGroundedContextPackResult(
        status: PlayGroundedContextPackStatus.internalFallback,
        errorLabel: e.runtimeType.toString(),
        observation: _obs(started),
      );
    }
  }

  PlayGroundedContextPackObservation snapshotObservation() => _obs(null);

  PlayGroundedContextPackObservation _obs(DateTime? started) {
    final ms = started == null
        ? null
        : _clock().toUtc().difference(started).inMilliseconds;
    return PlayGroundedContextPackObservation(
      packsBuilt: _packsBuilt,
      entriesBuilt: _entriesBuilt,
      scalarsTotal: _scalarsTotal,
      truncatedEntries: _truncatedEntries,
      truncatedByBudget: _truncatedByBudget,
      duplicatesCollapsed: _duplicatesCollapsed,
      continuityRejected: _continuityRejected,
      materialSanitizations: _materialSanitizations,
      sourcesIncluded: _sourcesIncluded,
      sourcesExcludedByBudget: _sourcesExcludedByBudget,
      integrityBlocked: _integrityBlocked,
      prerequisitesBlocked: _prerequisitesBlocked,
      fallbacks: _fallbacks,
      durationMs: ms == null ? null : (ms < 0 ? 0 : ms),
    );
  }
}
