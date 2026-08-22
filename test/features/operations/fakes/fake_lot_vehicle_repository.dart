import 'package:eventpro/features/operations/data/repositories/lot_vehicle_repository.dart';
import 'package:eventpro/features/operations/models/lot_vehicle.dart';

class FakeLotVehicleRepository implements LotVehicleRepository {
  FakeLotVehicleRepository({List<LotVehicle>? initialItems})
    : _items = List<LotVehicle>.from(initialItems ?? const []);

  final List<LotVehicle> _items;
  var shouldFailOnNextOperation = false;

  @override
  Future<List<LotVehicle>> listByLotId(String lotId) async {
    final matches = _items.where((item) => item.lotId == lotId).toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return List<LotVehicle>.unmodifiable(matches);
  }

  @override
  Future<LotVehicle?> findById(String id) async {
    for (final item in _items) {
      if (item.id == id) {
        return item;
      }
    }
    return null;
  }

  @override
  Future<void> insert(LotVehicle item) async {
    _failIfRequested();
    _items.add(item);
  }

  @override
  Future<void> update(LotVehicle item) async {
    _failIfRequested();
    final index = _items.indexWhere((current) => current.id == item.id);
    if (index == -1) {
      throw StateError('LotVehicle not found for update: ${item.id}');
    }
    _items[index] = item;
  }

  @override
  Future<void> delete(String id) async {
    _failIfRequested();
    final lengthBefore = _items.length;
    _items.removeWhere((item) => item.id == id);
    if (_items.length == lengthBefore) {
      throw StateError('LotVehicle not found for delete: $id');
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
