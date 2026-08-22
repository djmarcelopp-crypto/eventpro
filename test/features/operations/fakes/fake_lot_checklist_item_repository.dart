import 'package:eventpro/features/operations/data/repositories/lot_checklist_item_repository.dart';
import 'package:eventpro/features/operations/models/lot_checklist_item.dart';

class FakeLotChecklistItemRepository implements LotChecklistItemRepository {
  FakeLotChecklistItemRepository({List<LotChecklistItem>? initialItems})
    : _items = List<LotChecklistItem>.from(initialItems ?? const []);

  final List<LotChecklistItem> _items;
  var shouldFailOnNextOperation = false;

  @override
  Future<List<LotChecklistItem>> listByLotId(String lotId) async {
    final matches = _items.where((item) => item.lotId == lotId).toList()
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    return List<LotChecklistItem>.unmodifiable(matches);
  }

  @override
  Future<LotChecklistItem?> findById(String id) async {
    for (final item in _items) {
      if (item.id == id) {
        return item;
      }
    }
    return null;
  }

  @override
  Future<void> insert(LotChecklistItem item) async {
    _failIfRequested();
    _items.add(item);
  }

  @override
  Future<void> update(LotChecklistItem item) async {
    _failIfRequested();
    final index = _items.indexWhere((current) => current.id == item.id);
    if (index == -1) {
      throw StateError(
        'LotChecklistItem not found for update: ${item.id}',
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
      throw StateError('LotChecklistItem not found for delete: $id');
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
