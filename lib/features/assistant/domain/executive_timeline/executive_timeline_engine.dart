import '../daily_operations/daily_operations.dart';
import '../event_brain/event_brain.dart';
import '../event_preparation/event_preparation.dart';
import '../lifecycle/lifecycle.dart';
import 'executive_timeline_model.dart';
import 'timeline_entry.dart';
import 'timeline_entry_status.dart';
import 'timeline_event.dart';
import 'timeline_moment.dart';
import 'timeline_priority.dart';
import 'timeline_section.dart';
import 'timeline_source.dart';

/// FEATURE-012 — input handoff of already-known module snapshots.
class ExecutiveTimelineBuildInput {
  const ExecutiveTimelineBuildInput({
    this.lifecycle,
    this.preparation,
    this.daily,
    this.brain,
    this.agendaLabels = const [],
    this.proposedFields = const {},
  });

  final LifecycleSnapshot? lifecycle;
  final PreparationSnapshot? preparation;
  final DailyOperationSnapshot? daily;
  final EventBrainSnapshot? brain;
  final List<String> agendaLabels;
  final Map<String, Object?> proposedFields;
}

/// FEATURE-012 — aggregates existing module facts into a chronological timeline.
class LocalExecutiveTimelineEngine {
  LocalExecutiveTimelineEngine({DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;
  int _seq = 0;

  ExecutiveTimeline build(ExecutiveTimelineBuildInput input) {
    _seq++;
    final now = _clock().toUtc();
    final raw = <TimelineEntry>[];

    _fromLifecycle(input.lifecycle, raw);
    _fromPreparation(input.preparation, raw);
    _fromDaily(input.daily, raw);
    _fromBrain(input.brain, raw);
    _fromAgenda(input, raw);

    final merged = _dedupe(raw);
    final sorted = _sort(merged);
    final sections = _section(sorted);
    final sources = <TimelineSource>{for (final e in sorted) e.source}.toList()
      ..sort((a, b) => a.sortRank.compareTo(b.sortRank));

    return ExecutiveTimeline(
      id: 'etl-$_seq-${now.millisecondsSinceEpoch}',
      generatedAt: now,
      entries: sorted,
      sections: sections,
      sourcesUsed: sources,
      empty: sorted.isEmpty,
    );
  }

  void _fromLifecycle(LifecycleSnapshot? snap, List<TimelineEntry> out) {
    if (snap == null) return;
    final base = snap.generatedAt.toUtc();
    out.add(
      TimelineEntry(
        id: 'lc-phase',
        title: 'Fase: ${snap.lifecycle.currentPhase.labelPt}',
        description: snap.summary.headline,
        source: TimelineSource.lifecycle,
        moment: TimelineMoment(at: base),
        status: TimelineEntryStatus.info,
        priority: TimelinePriority.medium,
        event: TimelineEvent(
          id: 'lc-phase-evt',
          label: snap.lifecycle.currentPhase.labelPt,
          source: TimelineSource.lifecycle,
        ),
      ),
    );
    for (var i = 0; i < snap.milestones.length; i++) {
      final m = snap.milestones[i];
      out.add(
        TimelineEntry(
          id: 'lc-ms-${m.id}',
          title: m.title,
          description: 'Milestone · ${m.status.labelPt}',
          source: TimelineSource.lifecycle,
          moment: TimelineMoment(at: base.add(Duration(minutes: i + 1))),
          status: m.status == EventLifecycleStatus.completed
              ? TimelineEntryStatus.done
              : TimelineEntryStatus.open,
          priority: TimelinePriority.medium,
        ),
      );
    }
    if (snap.nextAction.label.isNotEmpty) {
      out.add(
        TimelineEntry(
          id: 'lc-next',
          title: snap.nextAction.label,
          description: snap.nextAction.reason,
          source: TimelineSource.lifecycle,
          moment: TimelineMoment(at: base.add(const Duration(minutes: 30))),
          status: TimelineEntryStatus.open,
          priority: TimelinePriority.high,
        ),
      );
    }
    for (var i = 0; i < snap.blockers.length; i++) {
      final b = snap.blockers[i];
      out.add(
        TimelineEntry(
          id: 'lc-blk-$i',
          title: b.title,
          description: b.reason,
          source: TimelineSource.lifecycle,
          moment: TimelineMoment(at: base.add(Duration(minutes: 40 + i))),
          status: TimelineEntryStatus.attention,
          priority: TimelinePriority.critical,
        ),
      );
    }
  }

  void _fromPreparation(PreparationSnapshot? snap, List<TimelineEntry> out) {
    if (snap == null) return;
    final base = snap.generatedAt.toUtc();
    out.add(
      TimelineEntry(
        id: 'prep-ready',
        title: 'Prontidão ${snap.readiness.scorePercent}%',
        description: snap.summary.text,
        source: TimelineSource.preparation,
        moment: TimelineMoment(at: base),
        status: snap.readiness.scorePercent >= 80
            ? TimelineEntryStatus.done
            : TimelineEntryStatus.attention,
        priority: snap.readiness.scorePercent < 50
            ? TimelinePriority.high
            : TimelinePriority.medium,
      ),
    );
    for (var i = 0; i < snap.issues.length; i++) {
      final issue = snap.issues[i];
      out.add(
        TimelineEntry(
          id: 'prep-issue-$i',
          title: issue.title,
          description: issue.reason,
          source: TimelineSource.preparation,
          moment: TimelineMoment(at: base.add(Duration(minutes: i + 1))),
          status: TimelineEntryStatus.attention,
          priority: TimelinePriority.high,
        ),
      );
    }
  }

  void _fromDaily(DailyOperationSnapshot? snap, List<TimelineEntry> out) {
    if (snap == null) return;
    final day = DateTime.utc(snap.date.year, snap.date.month, snap.date.day);
    for (var i = 0; i < snap.eventsToday.length; i++) {
      final e = snap.eventsToday[i];
      out.add(
        TimelineEntry(
          id: 'daily-evt-${e.id}',
          title: e.title,
          description: e.whenLabel ?? e.statusLabel ?? 'Evento do dia',
          source: TimelineSource.daily,
          moment: TimelineMoment(at: day.add(Duration(hours: 8 + i))),
          status: e.needsAttention
              ? TimelineEntryStatus.attention
              : TimelineEntryStatus.open,
          priority: e.hasCriticalRisk
              ? TimelinePriority.critical
              : TimelinePriority.medium,
          event: TimelineEvent(
            id: e.id,
            label: e.title,
            source: TimelineSource.daily,
          ),
        ),
      );
    }
    for (var i = 0; i < snap.alerts.length; i++) {
      final a = snap.alerts[i];
      final critical = a.severity.toUpperCase().contains('CRIT');
      out.add(
        TimelineEntry(
          id: 'daily-alert-${a.id}',
          title: a.title,
          description: a.reason,
          source: TimelineSource.daily,
          moment: TimelineMoment(at: day.add(Duration(hours: 9, minutes: i))),
          status: TimelineEntryStatus.attention,
          priority: critical
              ? TimelinePriority.critical
              : TimelinePriority.high,
        ),
      );
    }
    for (var i = 0; i < snap.nextSteps.length; i++) {
      final s = snap.nextSteps[i];
      out.add(
        TimelineEntry(
          id: 'daily-step-$i',
          title: s.label,
          description: s.reason,
          source: TimelineSource.daily,
          moment: TimelineMoment(at: day.add(Duration(hours: 10, minutes: i))),
          status: TimelineEntryStatus.open,
          priority: TimelinePriority.medium,
        ),
      );
    }
  }

  void _fromBrain(EventBrainSnapshot? snap, List<TimelineEntry> out) {
    if (snap == null) return;
    final base = snap.generatedAt.toUtc();
    if (snap.summary.text.isNotEmpty) {
      out.add(
        TimelineEntry(
          id: 'brain-summary',
          title: 'Resumo executivo',
          description: snap.summary.text,
          source: TimelineSource.brain,
          moment: TimelineMoment(at: base),
          status: TimelineEntryStatus.info,
          priority: TimelinePriority.medium,
        ),
      );
    }
    for (var i = 0; i < snap.priorities.length; i++) {
      final p = snap.priorities[i];
      out.add(
        TimelineEntry(
          id: 'brain-pri-$i',
          title: p.title,
          description: p.justification,
          source: TimelineSource.brain,
          moment: TimelineMoment(at: base.add(Duration(minutes: i + 1))),
          status: TimelineEntryStatus.open,
          priority: _fromImpact(p.impact),
        ),
      );
    }
    for (var i = 0; i < snap.risks.length; i++) {
      final r = snap.risks[i];
      out.add(
        TimelineEntry(
          id: 'brain-risk-$i',
          title: r.title,
          description: '${r.category}: ${r.reason}',
          source: TimelineSource.brain,
          moment: TimelineMoment(at: base.add(Duration(minutes: 20 + i))),
          status: TimelineEntryStatus.attention,
          priority: _fromImpact(r.impact),
        ),
      );
    }
    for (var i = 0; i < snap.conflicts.length; i++) {
      final c = snap.conflicts[i];
      out.add(
        TimelineEntry(
          id: 'brain-conf-$i',
          title: c.title,
          description: c.reason,
          source: TimelineSource.brain,
          moment: TimelineMoment(at: base.add(Duration(minutes: 40 + i))),
          status: TimelineEntryStatus.attention,
          priority: TimelinePriority.high,
        ),
      );
    }
  }

  void _fromAgenda(ExecutiveTimelineBuildInput input, List<TimelineEntry> out) {
    final labels = <String>[...input.agendaLabels];
    final raw = input.proposedFields['eventsToday'];
    if (raw is List) {
      for (final item in raw) {
        if (item is String && item.trim().isNotEmpty) {
          labels.add(item.trim());
        }
      }
    }
    final agendaField = input.proposedFields['agenda'];
    if (agendaField is String && agendaField.trim().isNotEmpty) {
      labels.add(agendaField.trim());
    }
    if (labels.isEmpty) return;
    final base = _clock().toUtc();
    final day = DateTime.utc(base.year, base.month, base.day);
    final seenLabels = <String>{};
    var i = 0;
    for (final label in labels) {
      if (!seenLabels.add(label)) continue;
      out.add(
        TimelineEntry(
          id: 'agenda-$i-${label.hashCode}',
          title: label,
          description: 'Item de agenda conhecido',
          source: TimelineSource.agenda,
          moment: TimelineMoment(at: day.add(Duration(hours: 7 + i))),
          status: TimelineEntryStatus.info,
          priority: TimelinePriority.info,
          event: TimelineEvent(
            id: 'agenda-evt-$i',
            label: label,
            source: TimelineSource.agenda,
          ),
        ),
      );
      i++;
    }
  }

  TimelinePriority _fromImpact(ExecutiveImpact impact) => switch (impact) {
    ExecutiveImpact.critical => TimelinePriority.critical,
    ExecutiveImpact.high => TimelinePriority.high,
    ExecutiveImpact.medium => TimelinePriority.medium,
    ExecutiveImpact.low => TimelinePriority.low,
  };

  List<TimelineEntry> _dedupe(List<TimelineEntry> entries) {
    final seen = <String>{};
    final out = <TimelineEntry>[];
    for (final e in entries) {
      if (seen.add(e.dedupeKey)) out.add(e);
    }
    return out;
  }

  /// Sort: date → time → priority → source → id (deterministic).
  List<TimelineEntry> _sort(List<TimelineEntry> entries) {
    final copy = List<TimelineEntry>.of(entries);
    copy.sort((a, b) {
      final d = a.moment.dateKey.compareTo(b.moment.dateKey);
      if (d != 0) return d;
      final t = a.moment.timeKey.compareTo(b.moment.timeKey);
      if (t != 0) return t;
      final p = a.priority.sortRank.compareTo(b.priority.sortRank);
      if (p != 0) return p;
      final s = a.source.sortRank.compareTo(b.source.sortRank);
      if (s != 0) return s;
      return a.id.compareTo(b.id);
    });
    return copy;
  }

  List<TimelineSection> _section(List<TimelineEntry> sorted) {
    if (sorted.isEmpty) return const [];
    final byDate = <String, List<TimelineEntry>>{};
    for (final e in sorted) {
      byDate.putIfAbsent(e.moment.dateKey, () => []).add(e);
    }
    final keys = byDate.keys.toList()..sort();
    return [
      for (final key in keys)
        TimelineSection(
          id: 'sec-$key',
          label: key,
          moment: TimelineMoment(at: byDate[key]!.first.moment.at),
          entries: byDate[key]!,
        ),
    ];
  }
}
