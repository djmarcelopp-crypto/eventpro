import 'memory_entry.dart';
import 'memory_priority.dart';
import 'memory_summary.dart';
import 'memory_type.dart';

/// Request to register a [MemoryEntry].
class MemoryRegisterRequest {
  const MemoryRegisterRequest({
    required this.type,
    required this.summary,
    this.priority = MemoryPriority.normal,
    this.correlationId,
    this.workflowId,
    this.sessionId,
    this.payload = const {},
    this.ttl,
    this.memoryId,
  });

  final MemoryType type;
  final String summary;
  final MemoryPriority priority;
  final String? correlationId;
  final String? workflowId;
  final String? sessionId;
  final Map<String, Object?> payload;
  final Duration? ttl;
  final String? memoryId;
}

/// Query for [LocalMemoryEngine.findMemory].
class MemoryQuery {
  const MemoryQuery({
    this.memoryId,
    this.correlationId,
    this.workflowId,
    this.sessionId,
    this.type,
    this.minPriority,
    this.includeExpired = false,
  });

  final String? memoryId;
  final String? correlationId;
  final String? workflowId;
  final String? sessionId;
  final MemoryType? type;
  final MemoryPriority? minPriority;
  final bool includeExpired;
}

/// CP-2 — in-memory operational memory engine (never executes / never persists).
abstract class MemoryEngine {
  MemoryEntry? registerMemory(
    MemoryRegisterRequest request, {
    bool capabilityEnabled = false,
    DateTime? at,
  });

  List<MemoryEntry> findMemory(MemoryQuery query, {DateTime? at});

  MemoryEntry? removeMemory(String memoryId);

  int clearExpired({DateTime? at});

  MemorySummary summarize({String? workflowId, DateTime? at});
}

class LocalMemoryEngine implements MemoryEngine {
  LocalMemoryEngine({DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;
  final Map<String, MemoryEntry> _entries = {};
  int _seq = 0;

  Map<String, MemoryEntry> get entries => Map.unmodifiable(_entries);

  @override
  MemoryEntry? registerMemory(
    MemoryRegisterRequest request, {
    bool capabilityEnabled = false,
    DateTime? at,
  }) {
    if (!capabilityEnabled) return null;
    final now = (at ?? _clock()).toUtc();
    _seq++;
    final id = request.memoryId ?? 'opmem-$_seq-${now.millisecondsSinceEpoch}';
    final entry = MemoryEntry(
      memoryId: id,
      correlationId: request.correlationId,
      workflowId: request.workflowId,
      sessionId: request.sessionId,
      type: request.type,
      priority: request.priority,
      summary: request.summary,
      payload: Map.unmodifiable(request.payload),
      createdAt: now,
      updatedAt: now,
      expiresAt: request.ttl == null ? null : now.add(request.ttl!),
    );
    _entries[id] = entry;
    return entry;
  }

  @override
  List<MemoryEntry> findMemory(MemoryQuery query, {DateTime? at}) {
    final now = (at ?? _clock()).toUtc();
    return _entries.values
        .where((e) {
          if (query.memoryId != null && e.memoryId != query.memoryId) {
            return false;
          }
          if (query.correlationId != null &&
              e.correlationId != query.correlationId) {
            return false;
          }
          if (query.workflowId != null && e.workflowId != query.workflowId) {
            return false;
          }
          if (query.sessionId != null && e.sessionId != query.sessionId) {
            return false;
          }
          if (query.type != null && e.type != query.type) return false;
          if (query.minPriority != null &&
              e.priority.rank < query.minPriority!.rank) {
            return false;
          }
          if (!query.includeExpired && e.isExpired(now)) return false;
          return true;
        })
        .toList(growable: false);
  }

  @override
  MemoryEntry? removeMemory(String memoryId) {
    return _entries.remove(memoryId);
  }

  @override
  int clearExpired({DateTime? at}) {
    final now = (at ?? _clock()).toUtc();
    final expiredIds = _entries.values
        .where((e) => e.isExpired(now))
        .map((e) => e.memoryId)
        .toList();
    for (final id in expiredIds) {
      _entries.remove(id);
    }
    return expiredIds.length;
  }

  @override
  MemorySummary summarize({String? workflowId, DateTime? at}) {
    final now = (at ?? _clock()).toUtc();
    final all = _entries.values.toList();
    final active = all.where((e) => !e.isExpired(now)).toList();
    final expired = all.where((e) => e.isExpired(now)).length;
    final high = active
        .where(
          (e) =>
              e.priority == MemoryPriority.high ||
              e.priority == MemoryPriority.critical,
        )
        .length;
    final related = workflowId == null
        ? 0
        : active.where((e) => e.workflowId == workflowId).length;
    DateTime? last;
    for (final e in active) {
      if (last == null || e.updatedAt.isAfter(last)) last = e.updatedAt;
    }
    return MemorySummary(
      activeCount: active.length,
      highPriorityCount: high,
      expiredCount: expired,
      workflowRelatedCount: related,
      lastUpdatedLabel: last?.toUtc().toIso8601String() ?? 'Nenhuma',
      workflowId: workflowId,
    );
  }

  void clearAll() => _entries.clear();
}
