import 'play_ai_consent_engine.dart';
import 'play_ai_consent_input.dart';
import 'play_ai_consent_observation.dart';
import 'play_ai_consent_result.dart';
import 'play_ai_consent_types.dart';

/// FEATURE-022 — capability-gated facade (prepare only; no receipt store).
class LocalPlayAiConsentFacade {
  LocalPlayAiConsentFacade({
    required bool canPlayAiConsent,
    DateTime Function()? clock,
    LocalPlayAiConsentEngine? engine,
  }) : _enabled = canPlayAiConsent,
       _clock = clock ?? DateTime.now,
       _engine = engine ?? const LocalPlayAiConsentEngine();

  final bool _enabled;
  final DateTime Function() _clock;
  final LocalPlayAiConsentEngine _engine;

  int _aiDisclosuresPrepared = 0;
  int _aiDisclosurePrerequisiteFailures = 0;
  int _aiDestinationRequired = 0;
  int _aiDestinationIneligible = 0;
  int _aiConsentFallbacks = 0;

  // Interaction counters may be mirrored from controller; facade keeps
  // construction metrics. Viewed/grant/deny/revoke/invalidate live on
  // controller observation merge — facade exposes zeros for those unless
  // recorded via recordInteraction for unit tests.
  int _aiDisclosuresViewed = 0;
  int _aiConsentGranted = 0;
  int _aiConsentDenied = 0;
  int _aiConsentRevoked = 0;
  int _aiConsentInvalidated = 0;

  LocalPlayAiConsentEngine get engine => _engine;

  /// Exactly once per PLAY turn from the pipeline.
  PlayAiConsentResult prepareDisclosure(PlayAiConsentPrepareInput input) {
    final started = _clock().toUtc();
    if (!_enabled) {
      return PlayAiConsentResult(
        status: PlayAiConsentStatus.capabilityDisabled,
        observation: _obs(started),
      );
    }
    try {
      final out = _engine.prepare(input);
      switch (out.status) {
        case PlayAiConsentStatus.prerequisitesUnavailable:
          _aiDisclosurePrerequisiteFailures++;
        case PlayAiConsentStatus.packUnavailable:
          _aiDisclosurePrerequisiteFailures++;
        case PlayAiConsentStatus.destinationRequired:
          _aiDestinationRequired++;
        case PlayAiConsentStatus.destinationIneligible:
          _aiDestinationIneligible++;
          if (out.disclosure != null) _aiDisclosuresPrepared++;
        case PlayAiConsentStatus.disclosureReady:
          _aiDisclosuresPrepared++;
        default:
          break;
      }
      return PlayAiConsentResult(
        status: out.status,
        disclosure: out.disclosure,
        observation: _obs(started),
      );
    } catch (e) {
      _aiConsentFallbacks++;
      return PlayAiConsentResult(
        status: PlayAiConsentStatus.internalFallback,
        errorLabel: e.runtimeType.toString(),
        observation: _obs(started),
      );
    }
  }

  void recordViewed() => _aiDisclosuresViewed++;
  void recordGranted() => _aiConsentGranted++;
  void recordDenied() => _aiConsentDenied++;
  void recordRevoked() => _aiConsentRevoked++;
  void recordInvalidated() => _aiConsentInvalidated++;

  PlayAiConsentObservation snapshotObservation() => _obs(null);

  PlayAiConsentObservation _obs(DateTime? started) {
    final ms = started == null
        ? null
        : _clock().toUtc().difference(started).inMilliseconds;
    return PlayAiConsentObservation(
      aiDisclosuresPrepared: _aiDisclosuresPrepared,
      aiDisclosurePrerequisiteFailures: _aiDisclosurePrerequisiteFailures,
      aiDestinationRequired: _aiDestinationRequired,
      aiDestinationIneligible: _aiDestinationIneligible,
      aiConsentFallbacks: _aiConsentFallbacks,
      aiDisclosuresViewed: _aiDisclosuresViewed,
      aiConsentGranted: _aiConsentGranted,
      aiConsentDenied: _aiConsentDenied,
      aiConsentRevoked: _aiConsentRevoked,
      aiConsentInvalidated: _aiConsentInvalidated,
      durationMs: ms == null ? null : (ms < 0 ? 0 : ms),
    );
  }
}
