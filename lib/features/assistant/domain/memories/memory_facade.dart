import '../context/conversation_context.dart';
import '../session/sessions.dart';
import '../timeline/timeline_entry.dart';
import '../timeline/timeline_type.dart';
import 'memory_engine.dart';
import 'memory_entry.dart';
import 'memory_manager.dart';
import 'memory_observation.dart';
import 'memory_priority.dart';
import 'memory_summary.dart';
import 'memory_type.dart';

/// Pipeline handoff with consolidated operational memories.
class OperationalMemoryHandoff {
  const OperationalMemoryHandoff({
    required this.sessionHandoff,
    required this.memories,
  });

  final OperationalSessionHandoff sessionHandoff;
  final List<MemoryEntry> memories;

  Map<String, Object?> toDeterministicMap() => {
    'sessionId': sessionHandoff.session.sessionId,
    'workflowId': sessionHandoff.session.workflowId,
    'memories': memories.length,
    'executes': false,
    'persists': false,
    'replacesTimeline': false,
    'replacesContext': false,
    'distinctFrom': 'assistant.memory',
  };
}

/// CP-10 — Conversation → Session → Context → Memory → Workflow → Timeline → …
///
/// Consults Timeline/Context without mutating them. Never executes.
class LocalMemoryFacade {
  LocalMemoryFacade({
    LocalMemoryEngine? engine,
    LocalMemoryManager? manager,
    LocalSessionFacade? sessionFacade,
    MemoryObserver? observer,
    DateTime Function()? clock,
    this.canOperationalMemory = false,
  }) : _engine = engine ?? LocalMemoryEngine(clock: clock),
       _observer = observer ?? const NoopMemoryObserver(),
       _clock = clock ?? DateTime.now {
    _manager = manager ?? LocalMemoryManager(engine: _engine);
    _sessions =
        sessionFacade ??
        LocalSessionFacade(clock: clock, canOperationalSessions: true);
  }

  final bool canOperationalMemory;
  final LocalMemoryEngine _engine;
  late final LocalMemoryManager _manager;
  late final LocalSessionFacade _sessions;
  final MemoryObserver _observer;
  final DateTime Function() _clock;

  int _registered = 0;
  int _expired = 0;
  int _removed = 0;

  LocalMemoryEngine get engine => _engine;
  LocalMemoryManager get manager => _manager;

  /// Runs session pipeline then consolidates memories from context/timeline.
  OperationalMemoryHandoff runPipeline({
    required String sourceText,
    Map<String, Object?> proposedFields = const {},
    String? sessionId,
    String? tool,
  }) {
    final started = _clock().toUtc();
    final sessionHandoff = _sessions.runPipeline(
      sourceText: sourceText,
      proposedFields: proposedFields,
      sessionId: sessionId,
      tool: tool ?? 'assistant.operationalMemory',
    );

    final memories = <MemoryEntry>[];
    if (canOperationalMemory) {
      memories.addAll(_consolidateFromSession(sessionHandoff, at: started));
    }

    _observe(started, tool ?? 'assistant.operationalMemory');
    return OperationalMemoryHandoff(
      sessionHandoff: sessionHandoff,
      memories: List.unmodifiable(memories),
    );
  }

  /// Consults timeline + context (read-only) and registers consolidated entries.
  List<MemoryEntry> _consolidateFromSession(
    OperationalSessionHandoff handoff, {
    required DateTime at,
  }) {
    final session = handoff.session;
    final timeline = handoff.timelineHandoff.entries;
    final context =
        handoff.snapshot?.context ??
        handoff
            .timelineHandoff
            .workflowHandoff
            .safeActionHandoff
            .decisionHandoff
            .context;

    final registered = <MemoryEntry>[];

    void add({
      required MemoryType type,
      required String summary,
      MemoryPriority priority = MemoryPriority.normal,
      Map<String, Object?> payload = const {},
      Duration? ttl,
    }) {
      final entry = _engine.registerMemory(
        MemoryRegisterRequest(
          type: type,
          summary: summary,
          priority: priority,
          correlationId: session.correlationId,
          workflowId: session.workflowId,
          sessionId: session.sessionId,
          payload: payload,
          ttl: ttl,
        ),
        capabilityEnabled: true,
        at: at,
      );
      if (entry != null) {
        _registered++;
        registered.add(entry);
      }
    }

    // Consult context (never mutate).
    _consultContext(context, add);

    // Consult timeline (never mutate).
    _consultTimeline(timeline, add);

    if (session.activeGoal != null) {
      add(
        type: MemoryType.goal,
        summary: 'Goal ativo: ${session.activeGoal!.type.name}',
        priority: MemoryPriority.high,
        payload: {'goalId': session.activeGoal!.id},
      );
    }
    if (session.activePlan != null) {
      add(
        type: MemoryType.plan,
        summary: 'Plan ativo: ${session.activePlan!.planId}',
        priority: MemoryPriority.normal,
        payload: {'planId': session.activePlan!.planId},
      );
    }
    if (session.activeDraftId != null) {
      add(
        type: MemoryType.draft,
        summary: 'Draft ativo: ${session.activeDraftId}',
        priority: MemoryPriority.high,
        payload: {'draftId': session.activeDraftId},
      );
    }
    if (session.pendingSafeActions.isNotEmpty) {
      add(
        type: MemoryType.safeAction,
        summary: 'Safe actions pendentes: ${session.pendingSafeActions.length}',
        priority: MemoryPriority.critical,
        payload: {
          'actionIds': session.pendingSafeActions
              .map((a) => a.actionId)
              .toList(),
        },
      );
    }

    return registered;
  }

  void _consultContext(
    ConversationContext? context,
    void Function({
      required MemoryType type,
      required String summary,
      MemoryPriority priority,
      Map<String, Object?> payload,
      Duration? ttl,
    })
    add,
  ) {
    if (context == null) return;
    add(
      type: MemoryType.note,
      summary: 'Context session ${context.sessionId}',
      priority: MemoryPriority.low,
      payload: {
        'status': context.status.name,
        'pendingItems': context.pendingItems.length,
        'consultOnly': true,
      },
    );
  }

  void _consultTimeline(
    List<TimelineEntry> timeline,
    void Function({
      required MemoryType type,
      required String summary,
      MemoryPriority priority,
      Map<String, Object?> payload,
      Duration? ttl,
    })
    add,
  ) {
    if (timeline.isEmpty) return;
    final decisions = timeline
        .where((e) => e.type == TimelineType.decision)
        .length;
    add(
      type: MemoryType.system,
      summary: 'Timeline consultada: ${timeline.length} eventos',
      priority: MemoryPriority.normal,
      payload: {
        'timelineEntries': timeline.length,
        'decisionEvents': decisions,
        'consultOnly': true,
      },
    );
  }

  MemoryEntry? registerMemory(MemoryRegisterRequest request, {String? tool}) {
    final started = _clock().toUtc();
    final entry = _engine.registerMemory(
      request,
      capabilityEnabled: canOperationalMemory,
      at: started,
    );
    if (entry != null) _registered++;
    _observe(started, tool ?? 'assistant.operationalMemory');
    return entry;
  }

  List<MemoryEntry> findMemory(MemoryQuery query, {String? tool}) {
    final started = _clock().toUtc();
    final list = _engine.findMemory(query, at: started);
    _observe(started, tool ?? 'assistant.findMemory');
    return list;
  }

  MemorySummary memorySummary({String? workflowId, String? tool}) {
    final started = _clock().toUtc();
    final summary = _engine.summarize(workflowId: workflowId, at: started);
    _observe(started, tool ?? 'assistant.memorySummary');
    return summary;
  }

  MemoryEntry? clearMemory(String memoryId, {String? tool}) {
    final started = _clock().toUtc();
    final removed = _engine.removeMemory(memoryId);
    if (removed != null) _removed++;
    _observe(started, tool ?? 'assistant.clearMemory');
    return removed;
  }

  int clearExpired({String? tool}) {
    final started = _clock().toUtc();
    final count = _engine.clearExpired(at: started);
    _expired += count;
    _observe(started, tool ?? 'assistant.clearMemory');
    return count;
  }

  Map<String, Object?> memoryStatus({String? tool}) {
    final started = _clock().toUtc();
    final summary = _engine.summarize(at: started);
    _observe(started, tool ?? 'assistant.memoryStatus');
    return {
      'enabled': canOperationalMemory,
      'active': summary.activeCount,
      'highPriority': summary.highPriorityCount,
      'expired': summary.expiredCount,
      'executes': false,
      'persists': false,
      'replacesTimeline': false,
      'replacesContext': false,
      'distinctFrom': 'assistant.memory',
    };
  }

  Map<String, Object?> statusMap() => {
    'enabled': canOperationalMemory,
    'executes': false,
    'persists': false,
    'replacesTimeline': false,
    'replacesContext': false,
    'distinctFrom': 'assistant.memory',
    'usesExternalAi': false,
  };

  void _observe(DateTime started, String tool) {
    final ended = _clock().toUtc();
    final active = _manager.activeCount(at: ended);
    final critical = _manager.criticalCount(at: ended);
    _observer.record(
      MemoryObservation(
        timestamp: ended,
        registered: _registered,
        expired: _expired,
        removed: _removed,
        active: active,
        critical: critical,
        durationMs: ended.difference(started).inMilliseconds,
        tool: tool,
      ),
    );
  }
}
