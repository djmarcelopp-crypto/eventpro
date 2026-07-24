/// CP-8 — operational session observation (never executes / never persists).
class SessionObservation {
  const SessionObservation({
    required this.timestamp,
    required this.sessionsOpened,
    required this.sessionsClosed,
    required this.activeSessions,
    required this.pausedSessions,
    required this.expiredSessions,
    this.durationMs,
    this.tool,
  });

  final DateTime timestamp;
  final int sessionsOpened;
  final int sessionsClosed;
  final int activeSessions;
  final int pausedSessions;
  final int expiredSessions;
  final int? durationMs;
  final String? tool;

  Map<String, Object?> toDeterministicMap() => {
    'sessionsOpened': sessionsOpened,
    'sessionsClosed': sessionsClosed,
    'activeSessions': activeSessions,
    'pausedSessions': pausedSessions,
    'expiredSessions': expiredSessions,
    'duration': durationMs,
    'tool': tool,
    'executes': false,
    'persists': false,
    'timestamp': timestamp.toUtc().toIso8601String(),
  };
}

abstract class SessionObserver {
  void record(SessionObservation observation);
}

class NoopSessionObserver implements SessionObserver {
  const NoopSessionObserver();

  @override
  void record(SessionObservation observation) {}
}

class CollectingSessionObserver implements SessionObserver {
  CollectingSessionObserver();

  final List<SessionObservation> records = [];

  @override
  void record(SessionObservation observation) {
    records.add(observation);
  }
}
