import 'image_credential_guard.dart';

/// Credencial do **backend EventPRO** (token de aplicação, não da OpenAI).
///
/// É o mesmo segredo compartilhado que protege `djproai-model`: o app prova
/// quem é para o backend, e o backend guarda a chave da OpenAI. Modelo puro para
/// que a validade seja testável sem `String.fromEnvironment`.
class ImageBackendCredential {
  const ImageBackendCredential({required this.bearer});

  final String bearer;

  /// Fail-closed: vazio ou sentinela de build não é credencial.
  bool get isUsable => ImageCredentialGuard.isReal(bearer);
}

/// Contrato de resolução do token do backend.
abstract interface class ImageBackendSecretProvider {
  ImageBackendCredential? resolve();
}

/// Lê `--dart-define=DJPROAI_SECRET=...` em compile-time.
///
/// O token nunca é hardcoded, nunca entra no repositório e nunca é exibido em
/// log ou diagnóstico. `DJPROAI_SECRET` é o mesmo define que já autentica o
/// backend de modelo — a função de imagem reusa o mesmo segredo de aplicação,
/// então não existe um segundo segredo para o operador gerenciar.
class LocalImageBackendSecretProvider implements ImageBackendSecretProvider {
  const LocalImageBackendSecretProvider();

  /// Nome do define lido em compile-time. Exposto para teste/auditoria.
  static const String defineName = 'DJPROAI_SECRET';

  @override
  ImageBackendCredential? resolve() {
    const token = String.fromEnvironment(defineName);
    if (!ImageCredentialGuard.isReal(token)) {
      return null;
    }
    return ImageBackendCredential(bearer: token.trim());
  }
}
