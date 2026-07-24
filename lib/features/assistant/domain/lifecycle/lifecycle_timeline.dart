import 'event_lifecycle_status.dart';
import 'event_phase.dart';
import 'event_phase_kind.dart';

/// FEATURE-005 — vertical timeline of major phases.
class LifecycleTimelineItem {
  const LifecycleTimelineItem({
    required this.kind,
    required this.title,
    required this.status,
    required this.isCurrent,
  });

  final EventPhaseKind kind;
  final String title;
  final EventLifecycleStatus status;
  final bool isCurrent;

  Map<String, Object?> toDeterministicMap() => {
    'kind': kind.labelPt,
    'title': title,
    'status': status.labelPt,
    'isCurrent': isCurrent,
  };
}

class LifecycleTimeline {
  const LifecycleTimeline({required this.items, required this.currentKind});

  final List<LifecycleTimelineItem> items;
  final EventPhaseKind currentKind;

  Map<String, Object?> toDeterministicMap() => {
    'items': items.map((i) => i.toDeterministicMap()).toList(),
    'currentKind': currentKind.labelPt,
  };
}

/// Compact display phases for the vertical UI timeline.
const lifecycleTimelineKinds = <EventPhaseKind>[
  EventPhaseKind.lead,
  EventPhaseKind.discovery,
  EventPhaseKind.proposal,
  EventPhaseKind.planning,
  EventPhaseKind.setup,
  EventPhaseKind.liveEvent,
  EventPhaseKind.closed,
];

LifecycleTimeline buildLifecycleTimeline({
  required EventPhaseKind current,
  required List<EventPhase> phases,
}) {
  EventLifecycleStatus statusFor(EventPhaseKind kind) {
    final match = phases.where((p) => p.kind == kind);
    if (match.isNotEmpty) return match.first.status;
    final order = EventPhaseKind.values.indexOf(kind);
    final cur = EventPhaseKind.values.indexOf(current);
    if (order < cur) return EventLifecycleStatus.completed;
    if (order == cur) return EventLifecycleStatus.inProgress;
    return EventLifecycleStatus.notStarted;
  }

  return LifecycleTimeline(
    currentKind: current,
    items: [
      for (final k in lifecycleTimelineKinds)
        LifecycleTimelineItem(
          kind: k,
          title: k.titlePt,
          status: statusFor(k),
          isCurrent:
              k == current ||
              (current == EventPhaseKind.qualification &&
                  k == EventPhaseKind.lead) ||
              (current == EventPhaseKind.negotiation &&
                  k == EventPhaseKind.proposal) ||
              (current == EventPhaseKind.contract &&
                  k == EventPhaseKind.proposal) ||
              (current == EventPhaseKind.preSetup &&
                  k == EventPhaseKind.setup) ||
              (current == EventPhaseKind.teardown &&
                  k == EventPhaseKind.liveEvent) ||
              (current == EventPhaseKind.postEvent &&
                  k == EventPhaseKind.closed),
        ),
    ],
  );
}
