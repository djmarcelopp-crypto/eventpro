import 'assistant_session.dart';
import 'session_engine.dart';
import 'session_state.dart';

/// Tracks open operational sessions (in-memory registry).
class LocalSessionManager {
  LocalSessionManager({LocalSessionEngine? engine})
    : _engine = engine ?? LocalSessionEngine();

  final LocalSessionEngine _engine;

  LocalSessionEngine get engine => _engine;

  AssistantSession? get active {
    for (final s in _engine.sessions.values) {
      if (s.state == SessionState.active ||
          s.state == SessionState.waitingConfirmation ||
          s.state == SessionState.paused) {
        return s;
      }
    }
    return null;
  }

  List<AssistantSession> get all => _engine.sessions.values.toList();

  int get activeCount => _engine.sessions.values
      .where(
        (s) =>
            s.state == SessionState.active ||
            s.state == SessionState.waitingConfirmation,
      )
      .length;

  int get pausedCount => _engine.sessions.values
      .where((s) => s.state == SessionState.paused)
      .length;

  int get expiredCount => _engine.sessions.values
      .where((s) => s.state == SessionState.expired)
      .length;

  int get closedCount => _engine.sessions.values
      .where(
        (s) =>
            s.state == SessionState.completed ||
            s.state == SessionState.cancelled ||
            s.state == SessionState.expired,
      )
      .length;
}
