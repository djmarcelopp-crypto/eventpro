import 'play_consented_request_engine.dart';
import 'play_consented_request_input.dart';
import 'play_consented_request_observation.dart';
import 'play_consented_request_result.dart';
import 'play_consented_request_types.dart';

/// FEATURE-023 — capability-gated facade (stateless; no lease store).
class LocalPlayConsentedRequestFacade {
  LocalPlayConsentedRequestFacade({
    required bool canPlayConsentedRequestEnvelope,
    DateTime Function()? clock,
    LocalPlayConsentedRequestEngine? engine,
  }) : _enabled = canPlayConsentedRequestEnvelope,
       _clock = clock ?? DateTime.now,
       _engine = engine ?? const LocalPlayConsentedRequestEngine();

  final bool _enabled;
  final DateTime Function() _clock;
  final LocalPlayConsentedRequestEngine _engine;

  int _consentedRequestsPrepared = 0;
  int _authorizationLeasesIssued = 0;
  int _requestSegmentsPrepared = 0;
  int _requestScalarsPrepared = 0;
  int _requestPreparationPrerequisiteFailures = 0;
  int _requestConsentRequired = 0;
  int _requestDestinationIneligible = 0;
  int _requestPreparationReused = 0;
  int _requestPreparationFallbacks = 0;
  int _requestPreparationsInvalidated = 0;
  int _requestPreparationsConsumed = 0;
  int _requestPreparationRequested = 0;

  LocalPlayConsentedRequestEngine get engine => _engine;

  bool get isEnabled => _enabled;

  /// Real [preparationInvalidated] result with empty payload.
  PlayConsentedRequestResult markInvalidated() {
    _requestPreparationsInvalidated++;
    return PlayConsentedRequestResult(
      status: PlayConsentedRequestStatus.preparationInvalidated,
      observation: snapshotObservation(),
    );
  }

  /// FEATURE-024 — preparation consumed without invalidation metrics.
  PlayConsentedRequestResult markPreparationConsumed() {
    _requestPreparationsConsumed++;
    return PlayConsentedRequestResult(
      status: PlayConsentedRequestStatus.preparationConsumed,
      observation: snapshotObservation(),
    );
  }

  /// Preview observation as if one consumption were committed (no mutate).
  PlayConsentedRequestObservation previewPreparationConsumedObservation() {
    final base = snapshotObservation();
    return PlayConsentedRequestObservation(
      consentedRequestsPrepared: base.consentedRequestsPrepared,
      authorizationLeasesIssued: base.authorizationLeasesIssued,
      requestSegmentsPrepared: base.requestSegmentsPrepared,
      requestScalarsPrepared: base.requestScalarsPrepared,
      requestPreparationPrerequisiteFailures:
          base.requestPreparationPrerequisiteFailures,
      requestConsentRequired: base.requestConsentRequired,
      requestDestinationIneligible: base.requestDestinationIneligible,
      requestPreparationReused: base.requestPreparationReused,
      requestPreparationFallbacks: base.requestPreparationFallbacks,
      requestPreparationsInvalidated: base.requestPreparationsInvalidated,
      requestPreparationsConsumed: base.requestPreparationsConsumed + 1,
      requestPreparationRequested: base.requestPreparationRequested,
      durationMs: base.durationMs,
    );
  }

  /// Metrics-only bump (when Result candidate was pre-built immutably).
  void notePreparationConsumed() {
    _requestPreparationsConsumed++;
  }

  /// Adapter/input failure outside engine — cumulative fallback, no throw.
  PlayConsentedRequestResult captureFallback(Object error) {
    _requestPreparationFallbacks++;
    return PlayConsentedRequestResult(
      status: PlayConsentedRequestStatus.internalFallback,
      errorLabel: error.runtimeType.toString(),
      observation: snapshotObservation(),
    );
  }

  PlayConsentedRequestObservation snapshotObservation() => _obs(null);

  PlayConsentedRequestResult prepare(PlayConsentedRequestInput input) {
    final started = _clock().toUtc();
    if (!_enabled) {
      return PlayConsentedRequestResult(
        status: PlayConsentedRequestStatus.capabilityDisabled,
        observation: _obs(started),
      );
    }
    _requestPreparationRequested++;
    try {
      final out = _engine.prepare(input);
      switch (out.status) {
        case PlayConsentedRequestStatus.prerequisitesUnavailable:
          _requestPreparationPrerequisiteFailures++;
        case PlayConsentedRequestStatus.consentRequired:
          _requestConsentRequired++;
        case PlayConsentedRequestStatus.destinationIneligible:
          _requestDestinationIneligible++;
        case PlayConsentedRequestStatus.alreadyPrepared:
          _requestPreparationReused++;
        case PlayConsentedRequestStatus.prepared:
          _consentedRequestsPrepared++;
          _authorizationLeasesIssued++;
          final env = out.envelope!;
          _requestSegmentsPrepared += env.segments.length;
          _requestScalarsPrepared += env.totalScalarCount;
        default:
          break;
      }
      return PlayConsentedRequestResult(
        status: out.status,
        lease: out.lease,
        envelope: out.envelope,
        observation: _obs(started),
      );
    } catch (e) {
      _requestPreparationFallbacks++;
      return PlayConsentedRequestResult(
        status: PlayConsentedRequestStatus.internalFallback,
        errorLabel: e.runtimeType.toString(),
        observation: _obs(started),
      );
    }
  }

  PlayConsentedRequestObservation _obs(DateTime? started) {
    final ms = started == null
        ? null
        : _clock().toUtc().difference(started).inMilliseconds;
    return PlayConsentedRequestObservation(
      consentedRequestsPrepared: _consentedRequestsPrepared,
      authorizationLeasesIssued: _authorizationLeasesIssued,
      requestSegmentsPrepared: _requestSegmentsPrepared,
      requestScalarsPrepared: _requestScalarsPrepared,
      requestPreparationPrerequisiteFailures:
          _requestPreparationPrerequisiteFailures,
      requestConsentRequired: _requestConsentRequired,
      requestDestinationIneligible: _requestDestinationIneligible,
      requestPreparationReused: _requestPreparationReused,
      requestPreparationFallbacks: _requestPreparationFallbacks,
      requestPreparationsInvalidated: _requestPreparationsInvalidated,
      requestPreparationsConsumed: _requestPreparationsConsumed,
      requestPreparationRequested: _requestPreparationRequested,
      durationMs: ms == null ? null : (ms < 0 ? 0 : ms),
    );
  }
}
