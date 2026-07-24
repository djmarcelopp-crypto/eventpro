import 'context_history.dart';
import 'context_memory_engine.dart';
import 'context_observation.dart';
import 'context_resolution.dart';
import 'context_resolution_status.dart';
import 'conversation_context.dart';

/// FEATURE-011 — handoff consumed by the PLAY pipeline (read-only).
class ContextMemoryHandoff {
  const ContextMemoryHandoff({
    required this.conversation,
    required this.resolution,
    required this.enrichedSourceText,
    required this.enrichedFields,
    required this.contextCreated,
    required this.contextResolved,
    required this.contextExpired,
    required this.contextCleared,
    required this.observation,
  });

  final ConversationContext conversation;
  final ContextResolution resolution;
  final String enrichedSourceText;
  final Map<String, Object?> enrichedFields;
  final bool contextCreated;
  final bool contextResolved;
  final bool contextExpired;
  final bool contextCleared;
  final ContextObservation observation;

  Map<String, Object?> toDeterministicMap() => {
    'resolution': resolution.toDeterministicMap(),
    'enrichedLength': enrichedSourceText.length,
    'fieldCount': enrichedFields.length,
    'contextCreated': contextCreated,
    'contextResolved': contextResolved,
    'contextExpired': contextExpired,
    'contextCleared': contextCleared,
    'persists': false,
    'altersErp': false,
    'executesActions': false,
  };
}

/// FEATURE-011 — capability-gated facade over the session memory engine.
class LocalContextMemoryFacade {
  LocalContextMemoryFacade({
    this.canContextMemory = false,
    DateTime Function()? clock,
    LocalContextMemoryEngine? engine,
    ContextMemoryObserver? observer,
    String? sessionId,
  }) : _clock = clock ?? DateTime.now,
       _engine = engine ?? LocalContextMemoryEngine(clock: clock),
       _observer = observer ?? const NoopContextMemoryObserver(),
       _sessionId = sessionId ?? 'play-ctx-session';

  final bool canContextMemory;
  final DateTime Function() _clock;
  final LocalContextMemoryEngine _engine;
  final ContextMemoryObserver _observer;
  final String _sessionId;

  int _contextCreated = 0;
  int _contextResolved = 0;
  int _contextExpired = 0;
  int _contextCleared = 0;

  int get contextCreated => _contextCreated;
  int get contextResolved => _contextResolved;
  int get contextExpired => _contextExpired;
  int get contextCleared => _contextCleared;

  ConversationContext get conversation => _engine.snapshot();

  ContextMemoryHandoff? processTurn({
    required String sourceText,
    required Map<String, Object?> proposedFields,
    String? intentTypeName,
    String? tool,
  }) {
    if (!canContextMemory) return null;
    final started = _clock().toUtc();
    var created = false;
    var expired = false;
    var cleared = false;

    if (_engine.looksLikeSubjectChange(sourceText)) {
      if (_engine.expire(reason: 'subject_change')) {
        expired = true;
        _contextExpired++;
      }
      // Start a fresh session after explicit subject change.
      if (_engine.ensureSession(
        '$_sessionId-${started.millisecondsSinceEpoch}',
      )) {
        created = true;
        _contextCreated++;
      }
    } else if (_engine.ensureSession(_sessionId)) {
      created = true;
      _contextCreated++;
    }

    _engine.observeTurn(
      sourceText: sourceText,
      proposedFields: proposedFields,
      intentTypeName: intentTypeName,
    );

    final resolution = _engine.resolve(sourceText);
    var resolved = false;
    var enrichedText = sourceText;
    final enrichedFields = Map<String, Object?>.from(proposedFields);

    if (resolution.status == ContextResolutionStatus.resolved &&
        resolution.enrichedPhrase != null) {
      resolved = true;
      _contextResolved++;
      enrichedText = resolution.enrichedPhrase!;
      final entity = resolution.entity;
      if (entity != null) {
        switch (entity.kind.name) {
          case 'team':
            enrichedFields['team'] = entity.label;
            if (entity.relatedEventLabel != null) {
              enrichedFields['event'] = entity.relatedEventLabel;
            }
            break;
          case 'event':
            enrichedFields['event'] = entity.label;
            break;
          case 'client':
            enrichedFields['client'] = entity.label;
            break;
          case 'proposal':
            enrichedFields['proposal'] = entity.label;
            break;
        }
      }
    }

    final observation = ContextObservation(
      timestamp: _clock().toUtc(),
      contextCreated: _contextCreated,
      contextResolved: _contextResolved,
      contextExpired: _contextExpired,
      contextCleared: _contextCleared,
      durationMs: _clock().toUtc().difference(started).inMilliseconds,
      tool: tool,
    );
    _observer.record(observation);

    return ContextMemoryHandoff(
      conversation: _engine.snapshot(),
      resolution: resolution,
      enrichedSourceText: enrichedText,
      enrichedFields: enrichedFields,
      contextCreated: created,
      contextResolved: resolved,
      contextExpired: expired,
      contextCleared: cleared,
      observation: observation,
    );
  }

  void recordModules(List<String> moduleIds) {
    if (!canContextMemory) return;
    _engine.recordModules(moduleIds);
  }

  /// Manual reset (UI clear / new conversation).
  ContextObservation clearSession({String? tool}) {
    final did = _engine.clear();
    if (did) {
      _contextCleared++;
    }
    final observation = ContextObservation(
      timestamp: _clock().toUtc(),
      contextCreated: _contextCreated,
      contextResolved: _contextResolved,
      contextExpired: _contextExpired,
      contextCleared: _contextCleared,
      tool: tool,
    );
    _observer.record(observation);
    return observation;
  }

  ContextHistory get history => _engine.history;
}
