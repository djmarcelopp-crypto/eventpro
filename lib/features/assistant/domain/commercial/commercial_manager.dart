import 'commercial_engine.dart';
import 'commercial_snapshot.dart';

/// In-memory registry helpers for commercial copilot.
class LocalCommercialManager {
  LocalCommercialManager({LocalCommercialEngine? engine})
    : _engine = engine ?? LocalCommercialEngine();

  final LocalCommercialEngine _engine;

  LocalCommercialEngine get engine => _engine;

  List<CommercialSnapshot> get all => _engine.snapshots.values.toList();

  int snapshotCount() => _engine.snapshots.length;

  CommercialSnapshot? latest() {
    CommercialSnapshot? best;
    for (final s in _engine.snapshots.values) {
      if (best == null || s.generatedAt.isAfter(best.generatedAt)) {
        best = s;
      }
    }
    return best;
  }
}
