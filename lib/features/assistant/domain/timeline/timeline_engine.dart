import 'timeline_entry.dart';
import 'timeline_event.dart';
import 'timeline_summary.dart';
import 'timeline_type.dart';

/// Input for [LocalTimelineEngine.append].
class TimelineEngineAppendInput {
  const TimelineEngineAppendInput({
    required this.event,
    this.capabilityEnabled = false,
  });

  final TimelineEvent event;
  final bool capabilityEnabled;
}

/// CP-2 — append-only operational timeline (in-memory; never executes).
abstract class TimelineEngine {
  TimelineEntry? append(TimelineEngineAppendInput input, {DateTime? at});

  List<TimelineEntry> entries({String? correlationId});

  TimelineSummary summarize({String? correlationId});
}

class LocalTimelineEngine implements TimelineEngine {
  LocalTimelineEngine({DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;
  final List<TimelineEntry> _entries = [];
  int _seq = 0;

  @override
  TimelineEntry? append(TimelineEngineAppendInput input, {DateTime? at}) {
    if (!input.capabilityEnabled) return null;
    final timestamp = (at ?? _clock()).toUtc();
    _seq++;
    final entry = input.event.toEntry(
      id: 'tl-$_seq-${timestamp.millisecondsSinceEpoch}',
      timestamp: timestamp,
    );
    _entries.add(entry);
    return entry;
  }

  @override
  List<TimelineEntry> entries({String? correlationId}) {
    if (correlationId == null || correlationId.isEmpty) {
      return List.unmodifiable(_entries);
    }
    return List.unmodifiable(
      _entries.where((e) => e.correlationId == correlationId),
    );
  }

  @override
  TimelineSummary summarize({String? correlationId}) {
    final scoped = entries(correlationId: correlationId);
    if (scoped.isEmpty) {
      return TimelineSummary(
        lastActivity: 'Nenhuma',
        stepCount: 0,
        pendingItems: const [],
        lastDecision: 'Nenhuma',
        lastConfirmation: 'Nenhuma',
        correlationId: correlationId,
        entryCount: 0,
      );
    }

    final last = scoped.last;
    final stepCount = scoped
        .where(
          (e) =>
              e.type == TimelineType.goal ||
              e.type == TimelineType.plan ||
              e.type == TimelineType.decision ||
              e.type == TimelineType.draft ||
              e.type == TimelineType.safeAction,
        )
        .length;

    final pending = scoped
        .where(
          (e) =>
              e.type == TimelineType.draft || e.type == TimelineType.safeAction,
        )
        .map((e) => e.summary)
        .toList();

    String lastDecision = 'Nenhuma';
    for (var i = scoped.length - 1; i >= 0; i--) {
      if (scoped[i].type == TimelineType.decision) {
        lastDecision = scoped[i].summary;
        break;
      }
    }

    String lastConfirmation = 'Nenhuma';
    for (var i = scoped.length - 1; i >= 0; i--) {
      if (scoped[i].type == TimelineType.safeAction) {
        lastConfirmation = scoped[i].summary;
        break;
      }
    }

    return TimelineSummary(
      lastActivity: last.summary,
      stepCount: stepCount,
      pendingItems: pending,
      lastDecision: lastDecision,
      lastConfirmation: lastConfirmation,
      correlationId: correlationId ?? last.correlationId,
      entryCount: scoped.length,
    );
  }

  void clear() {
    _entries.clear();
    _seq = 0;
  }
}
