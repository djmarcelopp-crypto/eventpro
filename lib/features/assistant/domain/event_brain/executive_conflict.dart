/// FEATURE-009 — cross-module conflict (observe only; never resolves).
class ExecutiveConflict {
  const ExecutiveConflict({
    required this.id,
    required this.title,
    required this.reason,
    required this.leftOrigin,
    required this.rightOrigin,
    required this.leftClaim,
    required this.rightClaim,
  });

  final String id;
  final String title;
  final String reason;
  final String leftOrigin;
  final String rightOrigin;
  final String leftClaim;
  final String rightClaim;

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'title': title,
    'reason': reason,
    'leftOrigin': leftOrigin,
    'rightOrigin': rightOrigin,
    'leftClaim': leftClaim,
    'rightClaim': rightClaim,
    'resolves': false,
  };
}
