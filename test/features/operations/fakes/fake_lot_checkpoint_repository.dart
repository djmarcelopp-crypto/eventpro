import 'package:eventpro/features/operations/data/repositories/lot_checkpoint_repository.dart';
import 'package:eventpro/features/operations/models/lot_checkpoint.dart';

class FakeLotCheckpointRepository implements LotCheckpointRepository {
  FakeLotCheckpointRepository({List<LotCheckpoint>? initialItems})
    : _items = List<LotCheckpoint>.from(initialItems ?? const []);

  final List<LotCheckpoint> _items;
  var shouldFailOnNextOperation = false;

  @override
  Future<List<LotCheckpoint>> listByLotId(String lotId) async {
    final matches = _items.where((item) => item.lotId == lotId).toList()
      ..sort((a, b) {
        final byOccurredAt = a.occurredAt.compareTo(b.occurredAt);
        if (byOccurredAt != 0) {
          return byOccurredAt;
        }
        return a.createdAt.compareTo(b.createdAt);
      });
    return List<LotCheckpoint>.unmodifiable(matches);
  }

  @override
  Future<LotCheckpoint?> findById(String id) async {
    for (final item in _items) {
      if (item.id == id) {
        return item;
      }
    }
    return null;
  }

  @override
  Future<void> insert(LotCheckpoint item) async {
    _failIfRequested();
    _items.add(item);
  }

  @override
  Future<void> delete(String id) async {
    _failIfRequested();
    final lengthBefore = _items.length;
    _items.removeWhere((item) => item.id == id);
    if (_items.length == lengthBefore) {
      throw StateError('LotCheckpoint not found for delete: $id');
    }
  }

  void _failIfRequested() {
    if (!shouldFailOnNextOperation) {
      return;
    }
    shouldFailOnNextOperation = false;
    throw StateError('Simulated repository failure');
  }
}
