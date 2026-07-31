import '../play_response_builder/play_response_stable_digest.dart';

/// FEATURE-025 — digest namespace over FEATURE-014 helper.
String playModelOutputIntegrityStableDigest(
  String material, {
  int hexLength = 16,
}) =>
    playResponseStableDigest(
      'playModelOutputIntegrity|$material',
      hexLength: hexLength,
    );

final RegExp playModelOutputIntegrityHex16 = RegExp(r'^[0-9a-f]{16}$');

bool isPlayModelOutputIntegrityHex16(String value) =>
    playModelOutputIntegrityHex16.hasMatch(value);

String playModelOutputIntegrityCorrelationKey(String correlationId) =>
    playModelOutputIntegrityStableDigest('correlation|$correlationId');

String playModelOutputIntegrityMessageKey(String messageId) =>
    playModelOutputIntegrityStableDigest('message|$messageId');

String playModelOutputIntegrityPlanKey(String planId) =>
    planId.isEmpty
        ? ''
        : playModelOutputIntegrityStableDigest('plan|$planId');

String playModelOutputIntegrityRecordKey(String recordId) =>
    recordId.isEmpty
        ? ''
        : playModelOutputIntegrityStableDigest('record|$recordId');

String playModelOutputIntegrityOutputKey(String outputId) =>
    outputId.isEmpty
        ? ''
        : playModelOutputIntegrityStableDigest('output|$outputId');

/// Opaque digest of a structural value for expectedDigest/actualDigest fields.
String playModelOutputIntegrityValueDigest(String material) =>
    playModelOutputIntegrityStableDigest('value|$material');

String playModelOutputIntegrityFlagDigest(String name, bool value) =>
    playModelOutputIntegrityValueDigest('flag|$name|${value ? 1 : 0}');

String playModelOutputIntegrityCountDigest(String name, int value) =>
    playModelOutputIntegrityValueDigest('count|$name|$value');

String playModelOutputIntegrityEnumDigest(String name, String value) =>
    playModelOutputIntegrityValueDigest('enum|$name|$value');
