import '../play_response_builder/play_response_stable_digest.dart';

/// FEATURE-017 — digest namespace over the approved FEATURE-014 helper.
String playGuidedFollowUpStableDigest(String material, {int hexLength = 16}) =>
    playResponseStableDigest(
      'playGuidedFollowUp|$material',
      hexLength: hexLength,
    );
