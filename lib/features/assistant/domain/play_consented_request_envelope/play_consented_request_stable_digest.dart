import '../play_response_builder/play_response_stable_digest.dart';

/// FEATURE-023 — digest namespace over FEATURE-014 helper.
String playConsentedRequestStableDigest(
  String material, {
  int hexLength = 16,
}) => playResponseStableDigest(
  'playConsentedRequest|$material',
  hexLength: hexLength,
);

final RegExp playConsentedRequestHex16 = RegExp(r'^[0-9a-f]{16}$');

bool isPlayConsentedRequestHex16(String value) =>
    playConsentedRequestHex16.hasMatch(value);

String playConsentedRequestContentDigest(String exactText) =>
    playConsentedRequestStableDigest('content|$exactText');

String playConsentedRequestInstructionDigest({
  required String purposeName,
  required int instructionCatalogVersion,
  required String catalogText,
}) => playConsentedRequestStableDigest(
  'instruction|$purposeName|$instructionCatalogVersion|$catalogText',
);

/// Opaque keys: hex16 only, unique (duplicates rejected), sorted, immutable.
List<String> playConsentedRequestCanonicalHexKeys(
  Iterable<String> raw, {
  required String fieldName,
}) {
  final seen = <String>{};
  final out = <String>[];
  for (final k in raw) {
    if (!isPlayConsentedRequestHex16(k)) {
      throw ArgumentError.value(k, fieldName, 'hex16 only');
    }
    if (!seen.add(k)) {
      throw ArgumentError.value(k, fieldName, 'duplicate key');
    }
    out.add(k);
  }
  out.sort();
  return List.unmodifiable(out);
}
