import 'package:eventpro/features/visual_preview/data/image_backend_secret_provider.dart';
import 'package:eventpro/features/visual_preview/data/image_credential_guard.dart';
import 'package:flutter_test/flutter_test.dart';

/// A guarda é a mesma para todos os provedores de imagem.
///
/// O defeito que ela existe para impedir é o build de homologação: os
/// `env*.json` entregam sentinelas de preenchimento (`COLE_SUA_CHAVE_AQUI`,
/// `https://SEU-PROJETO.supabase.co/...`) que **não estão vazias**. Uma checagem
/// de presença aceitaria esse texto como configuração real e o app tentaria uma
/// chamada de rede paga contra um host inexistente.
void main() {
  group('ImageCredentialGuard.isSentinel', () {
    test('ausência, vazio e espaços são sentinela', () {
      expect(ImageCredentialGuard.isSentinel(null), isTrue);
      expect(ImageCredentialGuard.isSentinel(''), isTrue);
      expect(ImageCredentialGuard.isSentinel('   '), isTrue);
    });

    test('sentinela do backend/Supabase é recusada em qualquer caixa', () {
      for (final value in [
        'https://SEU-PROJETO.supabase.co/functions/v1/djproai-image',
        'https://seu_projeto.supabase.co/functions/v1/djproai-image',
        'https://YOUR-PROJECT.supabase.co/functions/v1/djproai-image',
        'COLE_A_URL_AQUI',
        'sua_url',
        'your_endpoint',
      ]) {
        expect(
          ImageCredentialGuard.isSentinel(value),
          isTrue,
          reason: 'deveria ser sentinela: $value',
        );
      }
    });

    test('sentinela do Alibaba continua recusada (lista preservada)', () {
      for (final value in [
        'COLE_SUA_CHAVE_AQUI',
        'COLE_SEU_WORKSPACE_ID_AQUI',
        'PREENCHA_AQUI',
        'sk-your_api_key',
      ]) {
        expect(
          ImageCredentialGuard.isSentinel(value),
          isTrue,
          reason: 'deveria ser sentinela: $value',
        );
      }
    });

    test('valores reais não são sentinela', () {
      expect(ImageCredentialGuard.isReal('sk-abc123'), isTrue);
      expect(
        ImageCredentialGuard.isReal(
          'https://abcdefgh.supabase.co/functions/v1/djproai-image',
        ),
        isTrue,
      );
    });
  });

  group('ImageCredentialGuard.isUsableHttpsUrl', () {
    test('aceita apenas https absoluto com host', () {
      expect(
        ImageCredentialGuard.isUsableHttpsUrl(
          'https://abcdefgh.supabase.co/functions/v1/djproai-image',
        ),
        isTrue,
      );
    });

    test('recusa http, caminho relativo, texto livre e sentinela', () {
      for (final value in [
        'http://abcdefgh.supabase.co/functions/v1/djproai-image',
        '/functions/v1/djproai-image',
        'colar depois',
        'https://SEU-PROJETO.supabase.co/functions/v1/djproai-image',
        '',
        null,
      ]) {
        expect(
          ImageCredentialGuard.isUsableHttpsUrl(value),
          isFalse,
          reason: 'não deveria ser usável: $value',
        );
      }
    });
  });

  group('ImageBackendCredential', () {
    test('sentinela não é credencial utilizável', () {
      const credential = ImageBackendCredential(bearer: 'COLE_AQUI');
      expect(credential.isUsable, isFalse);
    });

    test('token real é utilizável', () {
      const credential = ImageBackendCredential(bearer: 'token-de-aplicacao');
      expect(credential.isUsable, isTrue);
    });
  });
}
