/// FEATURE-014 — explicit limitation when context is partial or missing.
class PlayResponseLimitation {
  const PlayResponseLimitation({
    required this.id,
    required this.code,
    required this.message,
  });

  final String id;
  final String code;
  final String message;

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'code': code,
    'messageLength': message.length,
    'inventsData': false,
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PlayResponseLimitation &&
          other.id == id &&
          other.code == code &&
          other.message == message;

  @override
  int get hashCode => Object.hash(id, code, message);
}
