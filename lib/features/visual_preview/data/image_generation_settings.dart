import 'image_credential_guard.dart';

/// Provedor de geração de imagem efetivamente selecionado.
///
/// A escolha é **explícita** e vem do build (`IMAGE_PROVIDER`). Ela não é
/// inferida por "qual credencial está presente": com dois provedores vivos, uma
/// inferência faria o app escolher silenciosamente o fornecedor errado — e
/// gastar dinheiro nele. Também é por isso que não existe fallback automático de
/// OpenAI para Alibaba: se OpenAI está selecionado e falha, o erro é
/// **reportado**, não mascarado por uma geração em outro provedor.
enum ImageGenerationProviderId {
  /// Nenhum provedor real: usa o preview conceitual ([MockVisualRenderProvider]).
  none('none'),

  /// OpenAI (GPT Image) via backend seguro `djproai-image`.
  openai('openai'),

  /// Alibaba Cloud Model Studio (adapter existente, mantido isolado).
  alibaba('alibaba');

  const ImageGenerationProviderId(this.wireName);

  final String wireName;

  /// Leitura tolerante a caixa/espaço; desconhecido vira [none] (fail-closed).
  static ImageGenerationProviderId parse(String? raw) {
    final value = (raw ?? '').trim().toLowerCase();
    for (final id in ImageGenerationProviderId.values) {
      if (id.wireName == value) {
        return id;
      }
    }
    return ImageGenerationProviderId.none;
  }
}

/// Configuração resolvida da geração de imagem, independente do fornecedor.
///
/// Reúne a seleção de provedor e o **gate de custo** da feature. O gate vive
/// aqui, e não no arquivo de um fornecedor, porque o custo é da *feature*: ao
/// trocar de provedor o gate não pode ser reiniciado por omissão.
class ImageGenerationSettings {
  const ImageGenerationSettings({
    required this.provider,
    required this.paidGenerationAuthorized,
    this.openAiEndpoint,
    this.openAiModel = defaultOpenAiModel,
    this.openAiQuality = defaultOpenAiQuality,
  });

  static const String defaultOpenAiModel = 'gpt-image-1';
  static const String defaultOpenAiQuality = 'medium';

  final ImageGenerationProviderId provider;

  /// `true` somente com autorização explícita e inequívoca de custo.
  final bool paidGenerationAuthorized;

  /// Endpoint do backend seguro `djproai-image` (sem a API key da OpenAI).
  final Uri? openAiEndpoint;

  final String openAiModel;
  final String openAiQuality;

  /// O backend OpenAI está configurado o suficiente para ser usado?
  bool get isOpenAiConfigured =>
      provider == ImageGenerationProviderId.openai &&
      openAiEndpoint != null &&
      openAiModel.trim().isNotEmpty;

  /// Gasto liberado apenas quando o provedor escolhido está configurado **e** o
  /// custo foi autorizado explicitamente.
  bool get canSpend => paidGenerationAuthorized && isOpenAiConfigured;

  ImageGenerationSettings copyWith({
    ImageGenerationProviderId? provider,
    bool? paidGenerationAuthorized,
    Uri? openAiEndpoint,
    String? openAiModel,
    String? openAiQuality,
  }) {
    return ImageGenerationSettings(
      provider: provider ?? this.provider,
      paidGenerationAuthorized:
          paidGenerationAuthorized ?? this.paidGenerationAuthorized,
      openAiEndpoint: openAiEndpoint ?? this.openAiEndpoint,
      openAiModel: openAiModel ?? this.openAiModel,
      openAiQuality: openAiQuality ?? this.openAiQuality,
    );
  }

  /// Interpretação do gate de custo. Exposta para teste: a decisão é pura e não
  /// depende do ambiente de build. Só o literal `true` autoriza.
  static bool parseAuthorization(String? raw) =>
      (raw ?? '').trim().toLowerCase() == 'true';

  /// Deriva o endpoint do backend de imagem a partir do endpoint do modelo.
  ///
  /// `.../functions/v1/djproai-model` → `.../functions/v1/djproai-image`.
  ///
  /// Evita exigir uma segunda configuração de URL para quem já aponta para o
  /// mesmo projeto Supabase. Um endpoint explícito sempre vence a derivação.
  static Uri? deriveImageEndpointFrom(String? modelEndpoint) {
    if (!ImageCredentialGuard.isUsableHttpsUrl(modelEndpoint)) {
      return null;
    }
    final uri = Uri.parse(modelEndpoint!.trim());
    final segments = [...uri.pathSegments];
    if (segments.isEmpty ||
        segments.last != 'djproai-model') {
      return null;
    }
    segments[segments.length - 1] = 'djproai-image';
    return uri.replace(pathSegments: segments);
  }

  /// Dimensão aceita pelos modelos GPT Image.
  ///
  /// Os modelos aceitam exatamente três tamanhos; o pedido do domínio carrega
  /// largura/altura arbitrárias. A conversão **preserva a orientação** e nunca
  /// inventa um valor fora da lista documentada.
  static String sizeFor(int width, int height) {
    if (width > height) {
      return '1536x1024';
    }
    if (height > width) {
      return '1024x1536';
    }
    return '1024x1024';
  }

  /// Tamanhos documentados. Exposto para os testes travarem a lista.
  static const List<String> supportedSizes = [
    '1024x1024',
    '1024x1536',
    '1536x1024',
  ];

  /// Qualidades documentadas.
  static const List<String> supportedQualities = ['low', 'medium', 'high'];

  /// Estimativa de custo **documentada** por imagem, em USD, para o modelo
  /// padrão (`gpt-image-1`) em **1024×1024**.
  ///
  /// Fonte: página oficial de preços da OpenAI (consultada em 2026-10-14),
  /// tabela "Image generation models" — `gpt-image-1`, linhas por qualidade.
  /// Preços de fornecedor mudam: isto é uma **estimativa para dar ao usuário
  /// noção do gasto antes de confirmar**, nunca uma fatura.
  ///
  /// **Esta tabela é do formato quadrado.** Retrato e paisagem custam *mais*
  /// (ex.: `low` custa US$ 0,016 em 1024×1536 contra US$ 0,011 em 1024×1024 —
  /// ~48% acima), então ela **subestima** qualquer pedido não quadrado. Ela é
  /// exata hoje porque `GenerateImageAgentTool` sempre pede 1024×1024
  /// (ver `defaultWidth`/`defaultHeight`), e um teste trava esse acoplamento.
  /// Se um pedido não quadrado for introduzido, esta tabela **precisa** ganhar
  /// a dimensão do tamanho antes — estimar por baixo de um gasto que o usuário
  /// acabou de confirmar é exatamente o que a regra de transparência de custo
  /// existe para impedir.
  ///
  /// A tabela completa (por tamanho) é a do backend, em
  /// `supabase/functions/djproai-image/index.ts` (`outputTokensByQuality` ×
  /// `outputUsdPerMillionTokens`); um teste compara os dois para impedir
  /// divergência entre o número exibido e o número cobrado.
  ///
  /// **Não inclui o prompt.** O prompt é cobrado à parte, como texto de entrada
  /// (US$ 5/1M no `gpt-image-1`), o que para prompts reais é uma fração de
  /// centavo. O teto **do servidor** conta as duas parcelas; este número é a
  /// referência que o usuário vê para decidir, e é apresentado como estimativa.
  static const Map<String, double> estimatedCostUsdPerImage = {
    'low': 0.011,
    'medium': 0.042,
    'high': 0.167,
  };

  /// Estimativa para [quality], ou `null` quando a qualidade é desconhecida.
  static double? estimatedCostUsdFor(String quality) =>
      estimatedCostUsdPerImage[quality.trim().toLowerCase()];

  /// Texto de estimativa para o diálogo de confirmação.
  static String costEstimateLabelPt(String quality) {
    final value = estimatedCostUsdFor(quality);
    if (value == null) {
      return 'custo estimado indisponível para esta qualidade';
    }
    return 'custo estimado ≈ US\$ ${value.toStringAsFixed(3)} por imagem '
        '(tabela pública da OpenAI; valor de referência, não é fatura)';
  }
}

/// Contrato de resolução da configuração de geração de imagem.
abstract interface class ImageGenerationSettingsResolver {
  ImageGenerationSettings resolve();
}

/// Resolve a configuração a partir das variáveis de build.
///
/// Lê, em ordem de precedência:
/// * `IMAGE_PROVIDER` — `openai` | `alibaba` | ausente (= `none`);
/// * `IMAGE_PAID_GENERATION` — só `true` autoriza gasto;
/// * `DJPROAI_IMAGE_ENDPOINT` — backend seguro; se ausente, derivado de
///   `DJPROAI_ENDPOINT`;
/// * `OPENAI_IMAGE_MODEL` / `OPENAI_IMAGE_QUALITY` — opcionais, com padrão
///   documentado.
class EnvImageGenerationSettingsResolver
    implements ImageGenerationSettingsResolver {
  const EnvImageGenerationSettingsResolver();

  /// Nomes dos defines lidos em compile-time. Expostos para que o enlace com o
  /// arquivo de ambiente (`env.image.json`) seja testável e auditável.
  static const String providerDefineName = 'IMAGE_PROVIDER';
  static const String authorizationDefineName = 'IMAGE_PAID_GENERATION';
  static const String endpointDefineName = 'DJPROAI_IMAGE_ENDPOINT';
  static const String modelDefineName = 'OPENAI_IMAGE_MODEL';
  static const String qualityDefineName = 'OPENAI_IMAGE_QUALITY';

  /// Define do backend de modelo, usado para derivar o endpoint de imagem.
  static const String modelEndpointDefineName = 'DJPROAI_ENDPOINT';

  @override
  ImageGenerationSettings resolve() {
    const provider = String.fromEnvironment(providerDefineName);
    const authorization = String.fromEnvironment(authorizationDefineName);
    const endpoint = String.fromEnvironment(endpointDefineName);
    const model = String.fromEnvironment(modelDefineName);
    const quality = String.fromEnvironment(qualityDefineName);
    const modelEndpoint = String.fromEnvironment(modelEndpointDefineName);

    return resolveFrom(
      providerRaw: provider,
      authorizationRaw: authorization,
      endpointRaw: endpoint,
      modelRaw: model,
      qualityRaw: quality,
      modelEndpointRaw: modelEndpoint,
    );
  }

  /// Núcleo puro da resolução — sem `String.fromEnvironment`.
  ///
  /// Separado para que a decisão seja testada diretamente, sem depender do
  /// ambiente de build (o mesmo motivo de `EnvAlibabaCloudCostAuthorization`).
  static ImageGenerationSettings resolveFrom({
    required String providerRaw,
    required String authorizationRaw,
    required String endpointRaw,
    required String modelRaw,
    required String qualityRaw,
    required String modelEndpointRaw,
  }) {
    final provider = ImageGenerationProviderId.parse(providerRaw);

    final explicitEndpoint = ImageCredentialGuard.isUsableHttpsUrl(endpointRaw)
        ? Uri.parse(endpointRaw.trim())
        : null;
    // Fail-closed também para um sentinela no endpoint explícito: ele não vira
    // fallback silencioso para a derivação, senão um build mal preenchido
    // apontaria para o backend por acidente.
    final endpoint = ImageCredentialGuard.isSentinel(endpointRaw)
        ? ImageGenerationSettings.deriveImageEndpointFrom(modelEndpointRaw)
        : explicitEndpoint;

    final normalizedQuality = qualityRaw.trim().toLowerCase();
    final normalizedModel = modelRaw.trim();

    return ImageGenerationSettings(
      provider: provider,
      paidGenerationAuthorized:
          ImageGenerationSettings.parseAuthorization(authorizationRaw),
      openAiEndpoint: endpoint,
      openAiModel: normalizedModel.isEmpty
          ? ImageGenerationSettings.defaultOpenAiModel
          : normalizedModel,
      openAiQuality:
          ImageGenerationSettings.supportedQualities.contains(normalizedQuality)
          ? normalizedQuality
          : ImageGenerationSettings.defaultOpenAiQuality,
    );
  }
}
