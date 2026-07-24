import 'play_response_blueprint.dart';
import 'play_response_builder_engine.dart';
import 'play_response_composition_input.dart';
import 'play_response_composition_result.dart';
import 'play_response_composition_status.dart';
import 'play_response_observation.dart';

/// FEATURE-014 — handoff to PLAY presentation / debug (no replyText).
class PlayResponseBuilderHandoff {
  const PlayResponseBuilderHandoff({
    required this.result,
    required this.observation,
  });

  final PlayResponseCompositionResult result;
  final PlayResponseObservation observation;

  PlayResponseBlueprint? get blueprint => result.blueprint;

  Map<String, Object?> toDeterministicMap() => {
    'result': result.toDeterministicMap(),
    'observation': observation.toDeterministicMap(),
    'createsFact': false,
    'createsAction': false,
    'createsSuggestion': false,
    'altersErp': false,
    'firesSafeAction': false,
  };
}

/// FEATURE-014 — capability-gated facade (read-only composition).
class LocalPlayResponseBuilderFacade {
  LocalPlayResponseBuilderFacade({
    this.canPlayResponseBuilder = false,
    DateTime Function()? clock,
    LocalPlayResponseBuilderEngine? engine,
    PlayResponseBuilderObserver? observer,
  }) : _clock = clock ?? DateTime.now,
       _engine = engine ?? const LocalPlayResponseBuilderEngine(),
       _observer = observer ?? const NoopPlayResponseBuilderObserver();

  final bool canPlayResponseBuilder;
  final DateTime Function() _clock;
  final LocalPlayResponseBuilderEngine _engine;
  final PlayResponseBuilderObserver _observer;

  int _responsesComposed = 0;
  int _sectionsComposed = 0;
  int _itemsComposed = 0;
  int _evidenceRefsLinked = 0;
  int _duplicateItemsCollapsed = 0;
  int _limitedResponses = 0;
  int _emptyBlueprints = 0;
  int _compositionFallbacks = 0;
  int _composeCalls = 0;

  int get responsesComposed => _responsesComposed;
  int get sectionsComposed => _sectionsComposed;
  int get itemsComposed => _itemsComposed;
  int get evidenceRefsLinked => _evidenceRefsLinked;
  int get duplicateItemsCollapsed => _duplicateItemsCollapsed;
  int get limitedResponses => _limitedResponses;
  int get emptyBlueprints => _emptyBlueprints;
  int get compositionFallbacks => _compositionFallbacks;
  int get composeCalls => _composeCalls;

  /// Exactly one logical composition entry for a PLAY turn (caller enforces).
  PlayResponseBuilderHandoff compose(PlayResponseCompositionInput input) {
    _composeCalls++;
    final started = _clock().toUtc();

    if (!canPlayResponseBuilder) {
      final observation = _observe(
        started: started,
        status: PlayResponseCompositionStatus.capabilityDisabled,
      );
      return PlayResponseBuilderHandoff(
        result: const PlayResponseCompositionResult(
          status: PlayResponseCompositionStatus.capabilityDisabled,
        ),
        observation: observation,
      );
    }

    try {
      final result = _engine.compose(input);
      final bp = result.blueprint;
      if (result.status == PlayResponseCompositionStatus.composed ||
          result.status == PlayResponseCompositionStatus.insufficientContext) {
        _responsesComposed++;
        if (bp != null) {
          _sectionsComposed += bp.sections.length;
          _itemsComposed += bp.itemCount;
          _evidenceRefsLinked += bp.evidenceRefCount;
          if (bp.empty) _emptyBlueprints++;
          if (bp.limitations.isNotEmpty) _limitedResponses++;
        }
        _duplicateItemsCollapsed += result.duplicateItemsCollapsed;
      }
      final observation = _observe(started: started, status: result.status);
      return PlayResponseBuilderHandoff(
        result: result,
        observation: observation,
      );
    } catch (e) {
      _compositionFallbacks++;
      final observation = _observe(
        started: started,
        status: PlayResponseCompositionStatus.internalFallback,
      );
      return PlayResponseBuilderHandoff(
        result: PlayResponseCompositionResult(
          status: PlayResponseCompositionStatus.internalFallback,
          errorLabel: 'composition_failed',
        ),
        observation: observation,
      );
    }
  }

  PlayResponseObservation _observe({
    required DateTime started,
    required PlayResponseCompositionStatus status,
  }) {
    final observation = PlayResponseObservation(
      timestamp: _clock().toUtc(),
      responsesComposed: _responsesComposed,
      sectionsComposed: _sectionsComposed,
      itemsComposed: _itemsComposed,
      evidenceRefsLinked: _evidenceRefsLinked,
      duplicateItemsCollapsed: _duplicateItemsCollapsed,
      limitedResponses: _limitedResponses,
      emptyBlueprints: _emptyBlueprints,
      compositionFallbacks: _compositionFallbacks,
      durationMs: _clock().toUtc().difference(started).inMilliseconds,
      statusLabel: status.labelPt,
    );
    _observer.record(observation);
    return observation;
  }
}
