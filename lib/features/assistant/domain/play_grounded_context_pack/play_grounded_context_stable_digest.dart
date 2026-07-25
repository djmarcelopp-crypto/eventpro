import '../play_response_builder/play_response_stable_digest.dart';

/// FEATURE-021 — digest namespace over FEATURE-014 helper.
String playGroundedContextStableDigest(String material, {int hexLength = 16}) =>
    playResponseStableDigest(
      'playGroundedContext|$material',
      hexLength: hexLength,
    );

String playGroundedOpaqueKey(String material) =>
    playGroundedContextStableDigest('opaque|$material');

/// Opaque source identity (hex16). Upstream ids are digested, never stored.
String playGroundedOpaqueSourceIdentity(String material) =>
    playGroundedContextStableDigest('sourceIdentity|$material');

final RegExp playGroundedHex16 = RegExp(r'^[0-9a-f]{16}$');

bool isPlayGroundedHex16(String value) => playGroundedHex16.hasMatch(value);

List<String> playGroundedCanonicalHexKeys(
  Iterable<String> raw, {
  required String fieldName,
}) {
  final unique = <String>[];
  for (final k in raw) {
    if (!isPlayGroundedHex16(k)) {
      throw ArgumentError.value(k, fieldName, 'hex16 only');
    }
    if (!unique.contains(k)) unique.add(k);
  }
  unique.sort();
  return unique;
}
