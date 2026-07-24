import '../play_response_builder/play_response_stable_digest.dart';

/// FEATURE-016 — digest namespace over the approved FEATURE-014 helper.
String playDecisionBriefStableDigest(String material, {int hexLength = 16}) =>
    playResponseStableDigest(
      'playDecisionBrief|$material',
      hexLength: hexLength,
    );

String normalizeDecisionBriefContent(String raw) =>
    raw.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
