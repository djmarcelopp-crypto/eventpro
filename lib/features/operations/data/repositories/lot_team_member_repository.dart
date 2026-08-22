import 'package:eventpro/features/operations/models/lot_team_member.dart';

/// Domain contract for persisting [LotTeamMember] link rows.
abstract class LotTeamMemberRepository {
  /// Members for a given lot, ordered by [LotTeamMember.createdAt].
  Future<List<LotTeamMember>> listByLotId(String lotId);

  Future<LotTeamMember?> findById(String id);

  Future<void> insert(LotTeamMember member);

  Future<void> delete(String id);
}
