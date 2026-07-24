import 'dart:convert';

import 'package:crypto/crypto.dart';

/// FEATURE-014 — cross-platform stable digest (SHA-256 hex prefix).
///
/// Never embeds raw content / PII in identifiers — only a fixed-length digest.
String playResponseStableDigest(String material, {int hexLength = 16}) {
  final digest = sha256.convert(utf8.encode(material));
  final hex = digest.toString(); // lowercase hex, platform-stable
  if (hexLength >= hex.length) return hex;
  return hex.substring(0, hexLength);
}
