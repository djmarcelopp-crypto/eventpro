import '../play_response_builder/play_response_stable_digest.dart';

/// FEATURE-024 — digest namespace over FEATURE-014 helper.
String playAuthorizedLocalStableDigest(String material, {int hexLength = 16}) =>
    playResponseStableDigest(
      'playAuthorizedLocal|$material',
      hexLength: hexLength,
    );

final RegExp playAuthorizedLocalHex16 = RegExp(r'^[0-9a-f]{16}$');

bool isPlayAuthorizedLocalHex16(String value) =>
    playAuthorizedLocalHex16.hasMatch(value);

String playAuthorizedLocalContentDigest(String exactText) =>
    playAuthorizedLocalStableDigest('content|$exactText');

/// Digests a FEATURE-022 receipt id into a FEATURE-024-only hex16 key.
///
/// Input may be `paic|<hex16>`; output is always bare hex16 (never re-exports
/// the upstream receipt id).
String playAuthorizedLocalConsumedReceiptKey(String receiptId) =>
    playAuthorizedLocalStableDigest('consumedReceipt|$receiptId');

String playAuthorizedLocalRequestContentDigest({
  required int messageCount,
  required int promptScalarCount,
  required String systemDigest,
  required String contextJsonDigest,
  required String taskDigest,
  required String modelId,
}) => playAuthorizedLocalStableDigest(
  'request|$messageCount|$promptScalarCount|$systemDigest|'
  '$contextJsonDigest|$taskDigest|$modelId|'
  '${PlayAuthorizedLocalRequestDigestVersions.executionPolicyVersion}|'
  '${PlayAuthorizedLocalRequestDigestVersions.requestAdapterVersion}',
);

/// Avoid circular import with policy in digest helpers used by maps.
class PlayAuthorizedLocalRequestDigestVersions {
  static const int executionPolicyVersion = 1;
  static const int requestAdapterVersion = 1;
}
