import 'team_member_status.dart';

/// A person on the event company roster (Equipe & Escalas).
///
/// Immutable domain entity. Persistence, schedules, providers and UI are
/// intentionally out of scope for the domain foundation checkpoint.
///
/// [dailyRate] is stored in **cents** (integer), aligned with Financeiro /
/// Orçamentos monetary conventions.
class TeamMember {
  const TeamMember({
    required this.id,
    required this.name,
    required this.phone,
    required this.roleId,
    required this.dailyRate,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
    this.email,
    this.observations = '',
    this.photoReference,
    this.pix,
    this.pixHolderName,
    this.bank,
    this.agency,
    this.account,
    this.accountType,
    this.accountHolderType,
    this.professionalRating,
  });

  final String id;
  final String name;
  final String phone;

  /// Optional contact e-mail. `null` when not provided.
  final String? email;

  final String roleId;
  final String observations;

  /// Daily rate in cents. Must be greater than or equal to zero
  /// (validated by [TeamMemberValidator]).
  final int dailyRate;

  final TeamMemberStatus status;

  /// Committed photo reference (local documents path). `null` means the
  /// member has no photo — the UI falls back to initials.
  final String? photoReference;

  /// Optional payment information. Cadastral/operational only — never linked
  /// to the Financial module.
  final String? pix;

  /// Name of the PIX key holder. Optional — the registered member name may
  /// differ from the person who owns the PIX key.
  final String? pixHolderName;

  final String? bank;
  final String? agency;
  final String? account;
  final TeamMemberAccountType? accountType;

  /// Type of the account holder (individual / legal entity). Independent from
  /// [accountType] — a legal entity can hold a checking account.
  final TeamMemberAccountHolderType? accountHolderType;

  /// Professional rating from 1 to 5. `null` when not evaluated.
  final int? professionalRating;

  final DateTime createdAt;
  final DateTime updatedAt;

  bool get isActive => status == TeamMemberStatus.active;
  bool get isUnavailable => status == TeamMemberStatus.unavailable;
  bool get isInactive => status == TeamMemberStatus.inactive;

  bool get hasPaymentData =>
      pix != null ||
      pixHolderName != null ||
      bank != null ||
      agency != null ||
      account != null ||
      accountType != null ||
      accountHolderType != null;

  TeamMember copyWith({
    String? id,
    String? name,
    String? phone,
    String? email,
    String? roleId,
    String? observations,
    int? dailyRate,
    TeamMemberStatus? status,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? photoReference,
    String? pix,
    String? pixHolderName,
    String? bank,
    String? agency,
    String? account,
    TeamMemberAccountType? accountType,
    TeamMemberAccountHolderType? accountHolderType,
    int? professionalRating,
    bool clearEmail = false,
    bool clearPhotoReference = false,
    bool clearPaymentData = false,
    bool clearProfessionalRating = false,
  }) {
    return TeamMember(
      id: id ?? this.id,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      email: clearEmail ? null : (email ?? this.email),
      roleId: roleId ?? this.roleId,
      observations: observations ?? this.observations,
      dailyRate: dailyRate ?? this.dailyRate,
      status: status ?? this.status,
      photoReference: clearPhotoReference
          ? null
          : (photoReference ?? this.photoReference),
      pix: clearPaymentData ? null : (pix ?? this.pix),
      pixHolderName: clearPaymentData
          ? null
          : (pixHolderName ?? this.pixHolderName),
      bank: clearPaymentData ? null : (bank ?? this.bank),
      agency: clearPaymentData ? null : (agency ?? this.agency),
      account: clearPaymentData ? null : (account ?? this.account),
      accountType: clearPaymentData ? null : (accountType ?? this.accountType),
      accountHolderType: clearPaymentData
          ? null
          : (accountHolderType ?? this.accountHolderType),
      professionalRating: clearProfessionalRating
          ? null
          : (professionalRating ?? this.professionalRating),
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is TeamMember &&
            other.id == id &&
            other.name == name &&
            other.phone == phone &&
            other.email == email &&
            other.roleId == roleId &&
            other.observations == observations &&
            other.dailyRate == dailyRate &&
            other.status == status &&
            other.photoReference == photoReference &&
            other.pix == pix &&
            other.pixHolderName == pixHolderName &&
            other.bank == bank &&
            other.agency == agency &&
            other.account == account &&
            other.accountType == accountType &&
            other.accountHolderType == accountHolderType &&
            other.professionalRating == professionalRating &&
            other.createdAt == createdAt &&
            other.updatedAt == updatedAt;
  }

  @override
  int get hashCode => Object.hash(
        id,
        name,
        phone,
        email,
        roleId,
        observations,
        dailyRate,
        status,
        photoReference,
        pix,
        pixHolderName,
        bank,
        agency,
        account,
        accountType,
        accountHolderType,
        professionalRating,
        createdAt,
        updatedAt,
      );
}

/// Serialized account type for [TeamMember.payment] info.
enum TeamMemberAccountType {
  checking,
  savings,
}

extension TeamMemberAccountTypeLabels on TeamMemberAccountType {
  String get label => switch (this) {
        TeamMemberAccountType.checking => 'Corrente',
        TeamMemberAccountType.savings => 'Poupança',
      };

  static TeamMemberAccountType? fromNameOrNull(String? name) {
    if (name == null || name.isEmpty) {
      return null;
    }
    for (final value in TeamMemberAccountType.values) {
      if (value.name == name) {
        return value;
      }
    }
    return null;
  }
}

/// Serialized account holder type for [TeamMember.payment] info. Independent
/// from [TeamMemberAccountType].
enum TeamMemberAccountHolderType {
  individual,
  legal,
}

extension TeamMemberAccountHolderTypeLabels on TeamMemberAccountHolderType {
  String get label => switch (this) {
        TeamMemberAccountHolderType.individual => 'Pessoa Física',
        TeamMemberAccountHolderType.legal => 'Pessoa Jurídica',
      };

  static TeamMemberAccountHolderType? fromNameOrNull(String? name) {
    if (name == null || name.isEmpty) {
      return null;
    }
    for (final value in TeamMemberAccountHolderType.values) {
      if (value.name == name) {
        return value;
      }
    }
    return null;
  }
}

