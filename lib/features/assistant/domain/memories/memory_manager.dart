import 'memory_engine.dart';
import 'memory_entry.dart';
import 'memory_priority.dart';

/// In-memory registry helpers for operational memories.
class LocalMemoryManager {
  LocalMemoryManager({LocalMemoryEngine? engine})
    : _engine = engine ?? LocalMemoryEngine();

  final LocalMemoryEngine _engine;

  LocalMemoryEngine get engine => _engine;

  List<MemoryEntry> get all => _engine.entries.values.toList();

  int activeCount({DateTime? at}) =>
      _engine.findMemory(const MemoryQuery(), at: at).length;

  int criticalCount({DateTime? at}) => _engine
      .findMemory(
        const MemoryQuery(minPriority: MemoryPriority.critical),
        at: at,
      )
      .length;

  int expiredStillPresent({DateTime? at}) => _engine
      .findMemory(const MemoryQuery(includeExpired: true), at: at)
      .where((e) => e.isExpired(at))
      .length;
}
