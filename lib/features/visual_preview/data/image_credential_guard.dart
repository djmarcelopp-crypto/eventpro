/// Guarda de credenciais **genérica** para a geração de imagem.
///
/// Nasceu de um defeito real (D5) do provedor Alibaba, mas o defeito não era do
/// Alibaba: era do *formato dos arquivos de build*. `env*.json` entrega
/// sentinelas de preenchimento — `"COLE_SUA_CHAVE_AQUI"`,
/// `"https://SEU-PROJETO.supabase.co/..."` — que vêm **não vazias**. Uma
/// checagem de presença (`isEmpty`) as aceitava como configuração real e o app
/// tentava uma chamada de rede paga para um host que não existe.
///
/// Com um segundo provedor entrando em cena, a lista de sentinelas não pode
/// viver dentro do arquivo de um fornecedor específico: a regra é sobre o
/// **build**, não sobre o fornecedor. Aqui ela é única, e
/// `AlibabaCloudPlaceholderGuard` delega para cá mantendo sua API pública.
///
/// A regra é falhar **fechado**: texto de sentinela é ausência de credencial,
/// não credencial.
abstract final class ImageCredentialGuard {
  /// Marcadores usados pelos arquivos de build e pelas instruções de setup.
  ///
  /// Comparados em minúsculas e por **contenção**, porque o valor real chega
  /// cercado por texto ("COLE_SUA_CHAVE_AQUI", "https://SEU-PROJETO.supabase.co").
  static const List<String> sentinels = [
    // Alibaba / genéricos (lista original, preservada byte a byte).
    'cole_sua_chave',
    'cole_seu_workspace',
    'sua_chave_aqui',
    'seu_workspace_id_aqui',
    'preencha',
    'your_api_key',
    'your_workspace',
    // Backend / Supabase introduzidos com o provedor OpenAI.
    'seu_projeto',
    'seu-projeto',
    'your_project',
    'your-project',
    'cole_a_url',
    'cole_aqui',
    'sua_url',
    'your_endpoint',
  ];

  /// `true` quando o valor é ausente, vazio ou um sentinela de preenchimento.
  static bool isSentinel(String? value) {
    if (value == null) {
      return true;
    }
    final normalized = value.trim().toLowerCase();
    if (normalized.isEmpty) {
      return true;
    }
    for (final sentinel in sentinels) {
      if (normalized.contains(sentinel)) {
        return true;
      }
    }
    return false;
  }

  /// `true` quando o valor pode ser usado como credencial/configuração real.
  static bool isReal(String? value) => !isSentinel(value);

  /// `true` quando [value] é uma URL `https` absoluta e não um sentinela.
  ///
  /// Um endpoint é configuração de rede: além de não ser sentinela, precisa ser
  /// uma URL utilizável. Sem isso, um valor como `"colar depois"` passaria pelo
  /// guard e viraria uma tentativa de conexão a um host inexistente.
  static bool isUsableHttpsUrl(String? value) {
    if (!isReal(value)) {
      return false;
    }
    final uri = Uri.tryParse(value!.trim());
    if (uri == null) {
      return false;
    }
    return uri.isAbsolute && uri.scheme == 'https' && uri.host.isNotEmpty;
  }
}
