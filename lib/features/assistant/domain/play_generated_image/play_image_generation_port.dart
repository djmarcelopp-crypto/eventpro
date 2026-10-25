import 'play_generated_image.dart';

/// IMG-1 — pedido de geração, no vocabulário do assistente.
///
/// Deliberadamente mínimo: prompt e proporção. Os parâmetros que decidem custo
/// (modelo, qualidade, tamanho aceito) **não** vêm do modelo de linguagem —
/// vêm da configuração do provedor escolhido. Um prompt não pode, por exemplo,
/// pedir qualidade `high` e multiplicar a conta sem que o produto tenha
/// decidido isso.
class PlayImageGenerationRequest {
  const PlayImageGenerationRequest({
    required this.prompt,
    this.width = 1024,
    this.height = 1024,
  });

  final String prompt;
  final int width;
  final int height;
}

/// IMG-1 — resultado da geração.
///
/// Segue o padrão estruturado do módulo (código + mensagem apresentável +
/// retentativa), para que a UI nunca exiba código cru nem texto do fornecedor.
class PlayImageGenerationOutcome {
  const PlayImageGenerationOutcome._({
    required this.succeeded,
    this.image,
    this.errorCode,
    this.errorMessage,
    this.retryable = false,
  });

  factory PlayImageGenerationOutcome.generated(PlayGeneratedImage image) =>
      PlayImageGenerationOutcome._(succeeded: true, image: image);

  factory PlayImageGenerationOutcome.failed({
    required String errorCode,
    required String errorMessage,
    bool retryable = false,
  }) => PlayImageGenerationOutcome._(
    succeeded: false,
    errorCode: errorCode,
    errorMessage: errorMessage,
    retryable: retryable,
  );

  final bool succeeded;
  final PlayGeneratedImage? image;
  final String? errorCode;
  final String? errorMessage;
  final bool retryable;
}

/// IMG-1 — a porta que o Agent Core conhece.
///
/// O assistente **não** importa `visual_preview`: ele declara o que precisa e
/// o módulo de imagem implementa. É o que mantém o domínio do assistente
/// independente do fornecedor escolhido (OpenAI hoje, outro amanhã).
///
/// [isConfigured] e [isAuthorized] são lidos **antes** de qualquer chamada e
/// são o que torna o custo explícito no `prepare`: o usuário confirma sabendo
/// que haverá gasto, ou é informado de que o provedor não está pronto — nunca
/// descobre isso por um erro depois do fato.
abstract interface class PlayImageGenerationPort {
  /// Identificador do provedor selecionado (`openai.gpt-image`, `local.mock`).
  String get providerId;

  /// `true` quando há endpoint/credencial de backend suficientes para gerar.
  bool get isConfigured;

  /// `true` quando o gasto foi autorizado explicitamente na configuração.
  bool get isAuthorized;

  /// `true` quando a geração produzirá preview conceitual em vez de chamada paga.
  bool get isMock;

  /// Estimativa de custo por imagem, em USD, para o provedor/qualidade atuais.
  ///
  /// `null` quando não há custo (preview conceitual) ou quando a estimativa é
  /// desconhecida. É o que permite ao usuário confirmar um gasto **sabendo o
  /// valor aproximado** em vez de descobri-lo na fatura.
  double? get estimatedCostUsd;

  Future<PlayImageGenerationOutcome> generate(
    PlayImageGenerationRequest request,
  );
}
