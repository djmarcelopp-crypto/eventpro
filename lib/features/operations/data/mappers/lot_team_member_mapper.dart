import 'package:drift/drift.dart';
import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/core/database/converters/timestamp_converter.dart';
import 'package:eventpro/features/operations/models/lot_team_member.dart';

abstract class LotTeamMemberMapper {
  static LotTeamMember toDomain(LotTeamMemberRow row) {
    return LotTeamMember(
      id: row.id,
      lotId: row.lotId,
      teamMemberId: row.teamMemberId,
      roleId: row.roleId,
      name: row.name,
      roleName: row.roleName,
      dailyRate: row.dailyRate,
      professionalRating: row.professionalRating,
      isResponsible: row.isResponsible,
      createdAt: TimestampConverter.fromUtcMillis(row.createdAt),
    );
  }

  static LotTeamMembersCompanion toInsertCompanion(LotTeamMember member) {
    return LotTeamMembersCompanion.insert(
      id: member.id,
      lotId: member.lotId,
      teamMemberId: member.teamMemberId,
      roleId: member.roleId,
      name: member.name,
      roleName: member.roleName,
      dailyRate: member.dailyRate,
      professionalRating: Value(member.professionalRating),
      isResponsible: Value(member.isResponsible),
      createdAt: TimestampConverter.toUtcMillis(member.createdAt),
    );
  }
}
