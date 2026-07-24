import 'plan_status.dart';

/// CP-5 — single organized step (never executes).
class PlanStep {
  const PlanStep({
    required this.id,
    required this.title,
    required this.description,
    required this.expectedResult,
    this.dependencyIds = const [],
    this.requiresConfirmation = true,
    this.status = PlanStatus.waiting,
    this.blockedReason,
  });

  final String id;
  final String title;
  final String description;
  final List<String> dependencyIds;
  final String expectedResult;
  final bool requiresConfirmation;
  final PlanStatus status;
  final String? blockedReason;

  PlanStep copyWith({
    PlanStatus? status,
    String? blockedReason,
    bool clearBlockedReason = false,
  }) {
    return PlanStep(
      id: id,
      title: title,
      description: description,
      dependencyIds: dependencyIds,
      expectedResult: expectedResult,
      requiresConfirmation: requiresConfirmation,
      status: status ?? this.status,
      blockedReason: clearBlockedReason
          ? null
          : (blockedReason ?? this.blockedReason),
    );
  }

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'title': title,
    'description': description,
    'dependencyIds': dependencyIds,
    'expectedResult': expectedResult,
    'requiresConfirmation': requiresConfirmation,
    'status': status.labelPt,
    'blockedReason': blockedReason,
    'executes': false,
  };
}
