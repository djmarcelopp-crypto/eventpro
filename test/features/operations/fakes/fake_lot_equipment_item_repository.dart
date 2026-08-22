import 'package:eventpro/features/operations/data/repositories/lot_equipment_item_repository.dart';
import 'package:eventpro/features/operations/models/lot_equipment_item.dart';

class FakeLotEquipmentItemRepository implements LotEquipmentItemRepository {
  FakeLotEquipmentItemRepository({List<LotEquipmentItem>? initialItems})
    : _items = List<LotEquipmentItem>.from(initialItems ?? const []);

  final List<LotEquipmentItem> _items;
  var shouldFailOnNextOperation = false;

  @override
  Future<List<LotEquipmentItem>> listByLotId(String lotId) async {
    final matches = _items.where((item) => item.lotId == lotId).toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return List<LotEquipmentItem>.unmodifiable(matches);
  }

  @override
  Future<LotEquipmentItem?> findById(String id) async {
    for (final item in _items) {
      if (item.id == id) {
        return item;
      }
    }
    return null;
  }

  @override
  Future<void> insert(LotEquipmentItem item) async {
    _failIfRequested();
    _items.add(item);
  }

  @override
  Future<void> update(LotEquipmentItem item) async {
    _failIfRequested();
    final index = _items.indexWhere((current) => current.id == item.id);
    if (index == -1) {
      throw StateError(
        'LotEquipmentItem not found for update: ${item.id}',
      );
    }
    _items[index] = item;
  }

  @override
  Future<void> delete(String id) async {
    _failIfRequested();
    final lengthBefore = _items.length;
    _items.removeWhere((item) => item.id == id);
    if (_items.length == lengthBefore) {
      throw StateError('LotEquipmentItem not found for delete: $id');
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
