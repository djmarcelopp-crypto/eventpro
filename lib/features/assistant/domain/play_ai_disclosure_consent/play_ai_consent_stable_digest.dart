import '../play_response_builder/play_response_stable_digest.dart';

/// FEATURE-022 — digest namespace over FEATURE-014 helper.
String playAiConsentStableDigest(String material, {int hexLength = 16}) =>
    playResponseStableDigest('playAiConsent|$material', hexLength: hexLength);

final RegExp playAiConsentHex16 = RegExp(r'^[0-9a-f]{16}$');

bool isPlayAiConsentHex16(String value) => playAiConsentHex16.hasMatch(value);

String playAiConsentOpaqueKey(String material) =>
    playAiConsentStableDigest('opaque|$material');
