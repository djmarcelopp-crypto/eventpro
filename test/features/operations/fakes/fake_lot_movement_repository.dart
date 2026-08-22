import 'package:eventpro/features/operations/data/repositories/lot_movement_repository.dart';
import 'package:eventpro/features/operations/models/lot_movement.dart';

class FakeLotMovementRepository implements LotMovementRepository {
  FakeLotMovementRepository({List<LotMovement>? initialItems})
    : _items = List<LotMovement>.from(initialItems ?? const []);

  final List<LotMovement> _items;
  var shouldFailOnNextOperation = false;

  @override
  Future<List<LotMovement>> listByLotId(String lotId) async {
    final matches = _items.where((item) => item.lotId == lotId).toList()
      ..sort((a, b) => a.occurredAt.compareTo(b.occurredAt));
    return List<LotMovement>.unmodifiable(matches);
  }

  @override
  Future<LotMovement?> findById(String id) async {
    for (final item in _items) {
      if (item.id == id) {
        return item;
      }
    }
    return null;
  }

  @override
  Future<void> insert(LotMovement item) async {
    _failIfRequested();
    _items.add(item);
  }

  @override
  Future<void> delete(String id) async {
    _failIfRequested();
    final lengthBefore = _items.length;
    _items.removeWhere((item) => item.id == id);
    if (_items.length == lengthBefore) {
      throw StateError('LotMovement not found for delete: $id');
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
