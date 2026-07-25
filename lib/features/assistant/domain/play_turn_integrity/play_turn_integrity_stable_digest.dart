import '../play_response_builder/play_response_stable_digest.dart';

/// FEATURE-020 — opaque relatedArtifactKey length (hex chars).
const int playTurnIntegrityRelatedKeyHexLength = 16;

final RegExp playTurnIntegrityOpaqueRelatedKeyPattern = RegExp(
  r'^[0-9a-f]{16}$',
);

/// FEATURE-020 — digest namespace over the approved FEATURE-014 helper.
String playTurnIntegrityStableDigest(String material, {int hexLength = 16}) =>
    playResponseStableDigest(
      'playTurnIntegrity|$material',
      hexLength: hexLength,
    );

/// Opaque related key — never store raw upstream IDs.
String playTurnIntegrityRelatedKey(String material) =>
    playTurnIntegrityStableDigest(
      'related|$material',
      hexLength: playTurnIntegrityRelatedKeyHexLength,
    );

/// True iff [value] is an official FEATURE-020 opaque related key.
bool isPlayTurnIntegrityOpaqueRelatedKey(String value) =>
    playTurnIntegrityOpaqueRelatedKeyPattern.hasMatch(value);
