import '../models/client.dart';

abstract class ClientInitialsExtractor {
  /// Builds up to two initials from the preferred display name.
  static String from(Client client) {
    final tradeName = client.tradeName?.trim();
    final source = (tradeName != null && tradeName.isNotEmpty)
        ? tradeName
        : client.name;
    return fromText(source);
  }

  /// Builds up to two initials from an arbitrary display name.
  static String fromText(String text) {
    final parts = text
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();

    if (parts.isEmpty) {
      return '?';
    }

    if (parts.length == 1) {
      return _firstChar(parts.first);
    }

    return '${_firstChar(parts.first)}${_firstChar(parts.last)}';
  }

  static String _firstChar(String value) {
    if (value.isEmpty) {
      return '?';
    }
    return value.substring(0, 1).toUpperCase();
  }
}
