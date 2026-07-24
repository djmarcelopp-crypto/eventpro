import '../play_response_builder/play_response_limitation.dart';

/// FEATURE-015 — limitation materialized exclusively from blueprint.limitations.
class PlayEvidenceLimitation {
  const PlayEvidenceLimitation({
    required this.id,
    required this.code,
    required this.message,
  });

  final String id;
  final String code;
  final String message;

  factory PlayEvidenceLimitation.fromResponse(PlayResponseLimitation source) =>
      PlayEvidenceLimitation(
        id: source.id,
        code: source.code,
        message: source.message,
      );

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'code': code,
    'messageLength': message.length,
    'inventsData': false,
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PlayEvidenceLimitation &&
          other.id == id &&
          other.code == code &&
          other.message == message;

  @override
  int get hashCode => Object.hash(id, code, message);
}
