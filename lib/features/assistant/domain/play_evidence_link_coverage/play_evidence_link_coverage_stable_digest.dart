import '../play_response_builder/play_response_stable_digest.dart';

/// FEATURE-019 — digest namespace over the approved FEATURE-014 helper.
String playEvidenceLinkCoverageStableDigest(
  String material, {
  int hexLength = 16,
}) => playResponseStableDigest(
  'playEvidenceLinkCoverage|$material',
  hexLength: hexLength,
);
