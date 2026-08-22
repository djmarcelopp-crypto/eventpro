import '../client_type.dart';
import '../models/client.dart';

/// Normalizes a string for accent-insensitive, case-insensitive matching.
String _normalize(String value) {
  return value
      .toLowerCase()
      .replaceAll(RegExp(r'[áàâãä]'), 'a')
      .replaceAll(RegExp(r'[éèêë]'), 'e')
      .replaceAll(RegExp(r'[íìîï]'), 'i')
      .replaceAll(RegExp(r'[óòôõö]'), 'o')
      .replaceAll(RegExp(r'[úùûü]'), 'u')
      .replaceAll('ç', 'c');
}

/// Checks whether a client matches the given search query.
///
/// The query is matched against name, trade name, CPF/CNPJ, e-mail and phone.
/// Digits-only queries also match document/phone raw digits.
bool clientMatchesQuery(Client client, String query) {
  final normalizedQuery = _normalize(query.trim());
  if (normalizedQuery.isEmpty) {
    return true;
  }

  final digitQuery = normalizedQuery.replaceAll(RegExp(r'\D'), '');

  if (_normalize(client.name).contains(normalizedQuery)) {
    return true;
  }

  final tradeName = client.tradeName;
  if (tradeName != null && tradeName.isNotEmpty) {
    if (_normalize(tradeName).contains(normalizedQuery)) {
      return true;
    }
  }

  final email = client.email;
  if (email != null && email.isNotEmpty) {
    if (_normalize(email).contains(normalizedQuery)) {
      return true;
    }
  }

  if (digitQuery.isNotEmpty) {
    final document = client.document;
    if (document != null && document.isNotEmpty) {
      if (document.contains(digitQuery)) {
        return true;
      }
    }

    final phone = client.phone;
    if (phone != null && phone.isNotEmpty) {
      if (phone.contains(digitQuery)) {
        return true;
      }
    }

    final whatsApp = client.whatsApp;
    if (whatsApp != null && whatsApp.isNotEmpty) {
      if (whatsApp.contains(digitQuery)) {
        return true;
      }
    }
  }

  return false;
}

/// Matches a client against an optional type filter.
bool clientMatchesType(Client client, ClientType? type) {
  if (type == null) {
    return true;
  }
  return client.type == type;
}
