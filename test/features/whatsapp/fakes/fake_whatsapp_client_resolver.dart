import 'package:eventpro/features/whatsapp/models/whatsapp_resolution.dart';
import 'package:eventpro/features/whatsapp/services/whatsapp_client_resolver.dart';

/// D1 — fake do resolvedor determinístico para testes de fluxo do inbox.
class FakeWhatsAppClientResolver implements WhatsAppClientResolver {
  FakeWhatsAppClientResolver(this._onResolve);

  final WhatsAppClientResolution Function(String phone) _onResolve;
  final List<String> resolveCalls = [];

  @override
  Future<WhatsAppClientResolution> resolve({required String phone}) async {
    resolveCalls.add(phone);
    return _onResolve(phone);
  }
}
