import '../play_response_builder/play_response_stable_digest.dart';

/// FEATURE-018 — digest namespace over the approved FEATURE-014 helper.
String playFollowUpContinuityStableDigest(
  String material, {
  int hexLength = 16,
}) => playResponseStableDigest(
  'playFollowUpContinuity|$material',
  hexLength: hexLength,
);
