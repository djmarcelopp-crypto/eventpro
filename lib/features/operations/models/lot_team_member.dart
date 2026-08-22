/// Team member line within an [OperationalLot].
///
/// References the existing [TeamMember]/[TeamRole] records (no roster
/// duplication) and snapshots the operational-relevant fields at lot
/// creation time so the lot remains an accurate photograph even if the
/// roster changes later.
class LotTeamMember {
  const LotTeamMember({
    required this.id,
    required this.lotId,
    required this.teamMemberId,
    required this.roleId,
    required this.name,
    required this.roleName,
    required this.dailyRate,
    required this.createdAt,
    this.professionalRating,
    this.isResponsible = false,
  });

  final String id;
  final String lotId;

  /// FK `TeamMembers.id` (RESTRICT on delete) — the roster remains the source
  /// of truth for the member.
  final String teamMemberId;

  /// FK `TeamRoles.id` (RESTRICT on delete).
  final String roleId;

  /// Name snapshot at lot creation time.
  final String name;

  /// Role name snapshot at lot creation time.
  final String roleName;

  /// Daily rate snapshot in cents at lot creation time.
  final int dailyRate;

  /// Professional rating snapshot (1–5) at lot creation time; `null` when the
  /// member was not evaluated then.
  final int? professionalRating;

  /// Marks the member responsible for the operation (display in the lot).
  final bool isResponsible;

  final DateTime createdAt;

  LotTeamMember copyWith({
    String? id,
    String? lotId,
    String? teamMemberId,
    String? roleId,
    String? name,
    String? roleName,
    int? dailyRate,
    int? professionalRating,
    bool? isResponsible,
    DateTime? createdAt,
    bool clearProfessionalRating = false,
  }) {
    return LotTeamMember(
      id: id ?? this.id,
      lotId: lotId ?? this.lotId,
      teamMemberId: teamMemberId ?? this.teamMemberId,
      roleId: roleId ?? this.roleId,
      name: name ?? this.name,
      roleName: roleName ?? this.roleName,
      dailyRate: dailyRate ?? this.dailyRate,
      professionalRating: clearProfessionalRating
          ? null
          : (professionalRating ?? this.professionalRating),
      isResponsible: isResponsible ?? this.isResponsible,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is LotTeamMember &&
            other.id == id &&
            other.lotId == lotId &&
            other.teamMemberId == teamMemberId &&
            other.roleId == roleId &&
            other.name == name &&
            other.roleName == roleName &&
            other.dailyRate == dailyRate &&
            other.professionalRating == professionalRating &&
            other.isResponsible == isResponsible &&
            other.createdAt == createdAt;
  }

  @override
  int get hashCode => Object.hash(
        id,
        lotId,
        teamMemberId,
        roleId,
        name,
        roleName,
        dailyRate,
        professionalRating,
        isResponsible,
        createdAt,
      );
}
