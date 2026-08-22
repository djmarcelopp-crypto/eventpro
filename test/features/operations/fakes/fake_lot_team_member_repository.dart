import 'package:eventpro/features/operations/data/repositories/lot_team_member_repository.dart';
import 'package:eventpro/features/operations/models/lot_team_member.dart';

class FakeLotTeamMemberRepository implements LotTeamMemberRepository {
  FakeLotTeamMemberRepository({List<LotTeamMember>? initialItems})
    : _items = List<LotTeamMember>.from(initialItems ?? const []);

  final List<LotTeamMember> _items;
  var shouldFailOnNextOperation = false;

  @override
  Future<List<LotTeamMember>> listByLotId(String lotId) async {
    final matches = _items.where((item) => item.lotId == lotId).toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return List<LotTeamMember>.unmodifiable(matches);
  }

  @override
  Future<LotTeamMember?> findById(String id) async {
    for (final item in _items) {
      if (item.id == id) {
        return item;
      }
    }
    return null;
  }

  @override
  Future<void> insert(LotTeamMember item) async {
    _failIfRequested();
    _items.add(item);
  }

  @override
  Future<void> delete(String id) async {
    _failIfRequested();
    final lengthBefore = _items.length;
    _items.removeWhere((item) => item.id == id);
    if (_items.length == lengthBefore) {
      throw StateError('LotTeamMember not found for delete: $id');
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
