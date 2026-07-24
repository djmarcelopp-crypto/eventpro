import '../play_response_builder/play_response_stable_digest.dart';

/// FEATURE-015 — digest namespace over the approved FEATURE-014 helper.
String playEvidenceStableDigest(String material, {int hexLength = 16}) =>
    playResponseStableDigest('playEvidence|$material', hexLength: hexLength);

String normalizeEvidenceContent(String raw) =>
    raw.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
