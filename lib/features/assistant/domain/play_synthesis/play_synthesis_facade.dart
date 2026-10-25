import 'play_synthesis.dart';

/// C4 — handoff from synthesis to presentation: the structured response plus
/// its rendered natural text and an internal observation.
class PlaySynthesisHandoff {
  const PlaySynthesisHandoff({
    required this.response,
    required this.replyText,
    required this.observation,
  });

  final PlaySynthesisResponse response;
  final String replyText;
  final PlaySynthesisObservation observation;

  Map<String, Object?> toDeterministicMap() => {
    'response': response.toDeterministicMap(),
    'replyTextLength': replyText.length,
    'observation': observation.toDeterministicMap(),
    'createsFact': false,
    'createsAction': false,
    'altersErp': false,
  };
}

/// C4 — capability-gated facade for the local synthesis (read-only).
class LocalPlaySynthesisFacade {
  LocalPlaySynthesisFacade({
    this.canPlaySynthesis = false,
    DateTime Function()? clock,
    PlaySynthesisEngine? engine,
    PlaySynthesisRenderer? renderer,
    PlaySynthesisObserver? observer,
  }) : _clock = clock ?? DateTime.now,
       _engine = engine ?? const LocalPlaySynthesisEngine(),
       _renderer = renderer ?? const LocalPlaySynthesisTextRenderer(),
       _observer = observer ?? const NoopPlaySynthesisObserver();

  final bool canPlaySynthesis;
  final DateTime Function() _clock;
  final PlaySynthesisEngine _engine;
  final PlaySynthesisRenderer _renderer;
  final PlaySynthesisObserver _observer;

  int _responsesSynthesized = 0;
  int _sectionsSynthesized = 0;
  int _itemsSynthesized = 0;
  int _alertsRaised = 0;
  int _recommendationsRaised = 0;
  int _synthesisFallbacks = 0;
  int _synthesisCalls = 0;

  int get responsesSynthesized => _responsesSynthesized;
  int get sectionsSynthesized => _sectionsSynthesized;
  int get itemsSynthesized => _itemsSynthesized;
  int get alertsRaised => _alertsRaised;
  int get recommendationsRaised => _recommendationsRaised;
  int get synthesisFallbacks => _synthesisFallbacks;
  int get synthesisCalls => _synthesisCalls;

  /// Exactly one logical synthesis entry for a PLAY turn (caller enforces).
  PlaySynthesisHandoff synthesize(PlaySynthesisInput input) {
    _synthesisCalls++;
    final started = _clock().toUtc();

    if (!canPlaySynthesis) {
      final observation = _observe(
        started: started,
        statusLabel: PlaySynthesisKind.unsupported.labelPt,
      );
      return PlaySynthesisHandoff(
        response: const PlaySynthesisResponse(
          kind: PlaySynthesisKind.unsupported,
          summary:
              'Ainda não consigo executar essa solicitação. Posso consultar dados do OPPER PRO para você.',
        ),
        replyText:
            'Ainda não consigo executar essa solicitação. Posso consultar dados do OPPER PRO para você.',
        observation: observation,
      );
    }

    try {
      final response = _engine.synthesize(input);
      final replyText = _renderer.render(response);
      _responsesSynthesized++;
      _sectionsSynthesized += response.sections.length;
      _itemsSynthesized += response.sections.fold(
        response.items.length,
        (n, s) => n + s.items.length,
      );
      _alertsRaised += response.alerts.length;
      _recommendationsRaised += response.recommendations.length;
      final observation = _observe(
        started: started,
        statusLabel: response.kind.labelPt,
      );
      return PlaySynthesisHandoff(
        response: response,
        replyText: replyText,
        observation: observation,
      );
    } catch (_) {
      _synthesisFallbacks++;
      final observation = _observe(
        started: started,
        statusLabel: PlaySynthesisKind.error.labelPt,
      );
      const safeText =
          'Tive um problema ao consultar essa informação. Tente novamente.';
      return PlaySynthesisHandoff(
        response: const PlaySynthesisResponse(
          kind: PlaySynthesisKind.error,
          summary: safeText,
        ),
        replyText: safeText,
        observation: observation,
      );
    }
  }

  PlaySynthesisObservation _observe({
    required DateTime started,
    required String statusLabel,
  }) {
    final observation = PlaySynthesisObservation(
      timestamp: _clock().toUtc(),
      durationMs: _clock().toUtc().difference(started).inMilliseconds,
      statusLabel: statusLabel,
      responsesSynthesized: _responsesSynthesized,
      sectionsSynthesized: _sectionsSynthesized,
      itemsSynthesized: _itemsSynthesized,
      alertsRaised: _alertsRaised,
      recommendationsRaised: _recommendationsRaised,
      synthesisFallbacks: _synthesisFallbacks,
    );
    _observer.record(observation);
    return observation;
  }
}
