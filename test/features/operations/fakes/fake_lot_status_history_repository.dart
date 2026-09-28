import 'package:eventpro/features/operations/data/repositories/lot_status_history_repository.dart';
import 'package:eventpro/features/operations/models/lot_status_history_entry.dart';

class FakeLotStatusHistoryRepository implements LotStatusHistoryRepository {
  FakeLotStatusHistoryRepository({List<LotStatusHistoryEntry>? initialItems})
    : _items = List<LotStatusHistoryEntry>.from(initialItems ?? const []);

  final List<LotStatusHistoryEntry> _items;
  var shouldFailOnNextOperation = false;

  @override
  Future<List<LotStatusHistoryEntry>> listByLotId(String lotId) async {
    final matches = _items.where((item) => item.lotId == lotId).toList()
      ..sort((a, b) {
        final byChangedAt = a.changedAt.compareTo(b.changedAt);
        if (byChangedAt != 0) {
          return byChangedAt;
        }
        return a.createdAt.compareTo(b.createdAt);
      });
    return List<LotStatusHistoryEntry>.unmodifiable(matches);
  }

  @override
  Future<LotStatusHistoryEntry?> findById(String id) async {
    for (final item in _items) {
      if (item.id == id) {
        return item;
      }
    }
    return null;
  }

  @override
  Future<void> insert(LotStatusHistoryEntry item) async {
    _failIfRequested();
    _items.add(item);
  }

  void _failIfRequested() {
    if (!shouldFailOnNextOperation) {
      return;
    }
    shouldFailOnNextOperation = false;
    throw StateError('Simulated repository failure');
  }
}
