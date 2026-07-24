import 'multimodal_engine.dart';
import 'multimodal_input.dart';
import 'multimodal_input_type.dart';
import 'multimodal_observability.dart';
import 'multimodal_provider.dart';

/// Coordinates engine, provider and observability (never mutates other domains).
class LocalMultimodalManager {
  LocalMultimodalManager({
    LocalMultimodalEngine? engine,
    MultimodalProvider? provider,
    MultimodalObservability? observability,
    DateTime Function()? clock,
  }) : _provider = provider ?? const LocalDeterministicMultimodalProvider(),
       _observability = observability ?? const NoopMultimodalObservability(),
       _clock = clock ?? DateTime.now {
    _engine =
        engine ?? LocalMultimodalEngine(provider: _provider, clock: clock);
  }

  late final LocalMultimodalEngine _engine;
  final MultimodalProvider _provider;
  final MultimodalObservability _observability;
  final DateTime Function() _clock;

  int _inputsReceived = 0;
  int _imageInputs = 0;
  int _audioInputs = 0;
  int _transcriptInputs = 0;
  int _analyses = 0;
  int _observations = 0;
  int _findings = 0;
  int _requirements = 0;
  int _risks = 0;
  int _unsupported = 0;
  int _confirmations = 0;
  int _failures = 0;

  LocalMultimodalEngine get engine => _engine;
  MultimodalProvider get provider => _provider;

  void trackInputs(List<MultimodalInput> inputs, {String? tool}) {
    final started = _clock().toUtc();
    for (final i in inputs) {
      _inputsReceived++;
      switch (i.type) {
        case MultimodalInputType.image:
        case MultimodalInputType.photo:
          _imageInputs++;
          break;
        case MultimodalInputType.audio:
          _audioInputs++;
          break;
        case MultimodalInputType.transcript:
          _transcriptInputs++;
          break;
        case MultimodalInputType.textAttachment:
        case MultimodalInputType.documentReference:
        case MultimodalInputType.unknown:
          break;
      }
    }
    _publish(started, tool);
  }

  void trackAnalysisResults({
    required int analyses,
    required int observations,
    required int findings,
    required int requirements,
    required int risks,
    required int unsupported,
    required int confirmations,
    required int failures,
    String? tool,
  }) {
    final started = _clock().toUtc();
    _analyses += analyses;
    _observations += observations;
    _findings += findings;
    _requirements += requirements;
    _risks += risks;
    _unsupported += unsupported;
    _confirmations += confirmations;
    _failures += failures;
    _publish(started, tool);
  }

  void _publish(DateTime started, String? tool) {
    final ended = _clock().toUtc();
    _observability.record(
      MultimodalObservabilityRecord(
        timestamp: ended,
        inputsReceived: _inputsReceived,
        imageInputs: _imageInputs,
        audioInputs: _audioInputs,
        transcriptInputs: _transcriptInputs,
        analysesGenerated: _analyses,
        observationsGenerated: _observations,
        findingsGenerated: _findings,
        requirementsGenerated: _requirements,
        risksGenerated: _risks,
        unsupportedInputs: _unsupported,
        confirmationsRequired: _confirmations,
        failures: _failures,
        durationMs: ended.difference(started).inMilliseconds,
        tool: tool,
      ),
    );
  }
}
