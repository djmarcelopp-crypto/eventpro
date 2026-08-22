import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/features/operations/data/mappers/lot_team_member_mapper.dart';
import 'package:eventpro/features/operations/data/repositories/lot_team_member_repository.dart';
import 'package:eventpro/features/operations/models/lot_team_member.dart';

/// Drift-backed persistence for [LotTeamMember]. No business rules.
class DriftLotTeamMemberRepository implements LotTeamMemberRepository {
  DriftLotTeamMemberRepository(this._database);

  final AppDatabase _database;

  @override
  Future<List<LotTeamMember>> listByLotId(String lotId) async {
    final rows = await _database.lotTeamMembersDao.getAllByLotId(lotId);
    return rows.map(LotTeamMemberMapper.toDomain).toList(growable: false);
  }

  @override
  Future<LotTeamMember?> findById(String id) async {
    final row = await _database.lotTeamMembersDao.getById(id);
    if (row == null) {
      return null;
    }
    return LotTeamMemberMapper.toDomain(row);
  }

  @override
  Future<void> insert(LotTeamMember member) async {
    await _database.lotTeamMembersDao.insertRow(
      LotTeamMemberMapper.toInsertCompanion(member),
    );
  }

  @override
  Future<void> delete(String id) async {
    final deleted = await _database.lotTeamMembersDao.deleteById(id);
    if (!deleted) {
      throw StateError('LotTeamMember not found for delete: $id');
    }
  }
}
