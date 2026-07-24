import 'play_follow_up_anchor.dart';
import 'play_follow_up_continuation_status.dart';
import 'play_follow_up_continuity_stable_digest.dart';

/// FEATURE-018 — typed continuity attached to a successful send (immutable).
class PlayFollowUpContinuation {
  factory PlayFollowUpContinuation({
    required PlayFollowUpAnchor anchor,
    required String userMessageId,
    required String playMessageId,
    required String correlationId,
    required PlayFollowUpContinuationStatus status,
  }) {
    if (userMessageId.isEmpty ||
        playMessageId.isEmpty ||
        correlationId.isEmpty) {
      throw ArgumentError('user/play/correlation ids must be non-empty');
    }
    if (userMessageId == playMessageId) {
      throw ArgumentError('userMessageId and playMessageId must differ');
    }
    final material =
        '${anchor.id}|$userMessageId|$playMessageId|$correlationId';
    return PlayFollowUpContinuation._(
      id: 'pfc|${playFollowUpContinuityStableDigest(material)}',
      anchor: anchor,
      userMessageId: userMessageId,
      playMessageId: playMessageId,
      correlationId: correlationId,
      status: status,
    );
  }

  const PlayFollowUpContinuation._({
    required this.id,
    required this.anchor,
    required this.userMessageId,
    required this.playMessageId,
    required this.correlationId,
    required this.status,
  });

  final String id;
  final PlayFollowUpAnchor anchor;
  final String userMessageId;
  final String playMessageId;
  final String correlationId;
  final PlayFollowUpContinuationStatus status;

  static const altersIntent = false;
  static const altersPlan = false;
  static const altersReply = false;
  static const executes = false;
  static const persists = false;

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'anchor': anchor.toDeterministicMap(),
    'userMessageId': userMessageId,
    'playMessageId': playMessageId,
    'correlationId': correlationId,
    'status': status.labelPt,
    'altersIntent': altersIntent,
    'altersPlan': altersPlan,
    'altersReply': altersReply,
    'executes': executes,
    'persists': persists,
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PlayFollowUpContinuation &&
          other.id == id &&
          other.anchor == anchor &&
          other.userMessageId == userMessageId &&
          other.playMessageId == playMessageId &&
          other.correlationId == correlationId &&
          other.status == status;

  @override
  int get hashCode => Object.hash(
    id,
    anchor,
    userMessageId,
    playMessageId,
    correlationId,
    status,
  );
}
