import 'package:eventpro/features/contracts/data/repositories/contract_clause_library_repository.dart';
import 'package:eventpro/features/contracts/models/contract_clause_library_item.dart';

class FakeContractClauseLibraryRepository
    implements ContractClauseLibraryRepository {
  FakeContractClauseLibraryRepository({
    List<ContractClauseLibraryItem>? initialItems,
  }) : _items = List<ContractClauseLibraryItem>.from(initialItems ?? const []);

  final List<ContractClauseLibraryItem> _items;
  var shouldFailOnNextOperation = false;

  @override
  Future<List<ContractClauseLibraryItem>> listAll() async {
    _failIfRequested();
    final sorted = List<ContractClauseLibraryItem>.from(_items)
      ..sort((a, b) => a.position.compareTo(b.position));
    return List<ContractClauseLibraryItem>.unmodifiable(sorted);
  }

  @override
  Future<List<ContractClauseLibraryItem>> listActive() async {
    _failIfRequested();
    final active = _items.where((item) => item.active).toList()
      ..sort((a, b) => a.position.compareTo(b.position));
    return List<ContractClauseLibraryItem>.unmodifiable(active);
  }

  @override
  Future<ContractClauseLibraryItem?> findById(String id) async {
    _failIfRequested();
    for (final item in _items) {
      if (item.id == id) return item;
    }
    return null;
  }

  @override
  Future<int> nextPosition() async {
    _failIfRequested();
    if (_items.isEmpty) return 0;
    var maxPosition = _items.first.position;
    for (final item in _items) {
      if (item.position > maxPosition) maxPosition = item.position;
    }
    return maxPosition + 1;
  }

  @override
  Future<void> insert(ContractClauseLibraryItem item) async {
    _failIfRequested();
    _items.add(item);
  }

  @override
  Future<void> update(ContractClauseLibraryItem item) async {
    _failIfRequested();
    final index = _items.indexWhere((current) => current.id == item.id);
    if (index == -1) {
      throw StateError('Library item not found for update: ${item.id}');
    }
    _items[index] = item;
  }

  @override
  Future<void> delete(String id) async {
    _failIfRequested();
    final lengthBefore = _items.length;
    _items.removeWhere((item) => item.id == id);
    if (_items.length == lengthBefore) {
      throw StateError('Library item not found for delete: $id');
    }
  }

  void _failIfRequested() {
    if (!shouldFailOnNextOperation) return;
    shouldFailOnNextOperation = false;
    throw StateError('Simulated repository failure');
  }
}
