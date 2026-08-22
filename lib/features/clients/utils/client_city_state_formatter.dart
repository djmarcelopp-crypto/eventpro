import '../models/client.dart';

/// Formats the "Cidade/UF" summary shown in client list cards.
class ClientCityStateFormatter {
  static String? format(Client client) {
    final address = client.address;
    if (address == null) {
      return null;
    }

    final city = address.city?.trim();
    final state = address.state?.trim();
    final cityOk = city != null && city.isNotEmpty;
    final stateOk = state != null && state.isNotEmpty;

    if (cityOk && stateOk) {
      return '$city/$state';
    }
    if (cityOk) {
      return city;
    }
    if (stateOk) {
      return state;
    }
    return null;
  }
}
