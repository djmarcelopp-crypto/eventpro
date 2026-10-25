import '../../domain/agent_core/agent_core.dart';
import '../../domain/play_generated_image/play_generated_image_inbox.dart';
import '../../domain/play_generated_image/play_image_generation_port.dart';

/// IMG-1 — handler do `generate_image` no chat do DJ PRO AI.
///
/// É um `AgentWriteToolHandler` porque o ritual é o mesmo das escritas: nada
/// acontece sem confirmação explícita do usuário. Mas há uma diferença que o
/// handler precisa deixar clara em **todo** resultado:
///
/// **o ERP não muda.** Uma imagem gerada é um artefato da conversa. Reportar
/// `mutatesErp: true` faria a UI anunciar uma alteração operacional que não
/// existe, e a política de roteamento trataria o turno como uma escrita
/// confirmada. Por isso os resultados saem com `mutatesErp: false` — e o
/// mesmo vale para `verified`, que aqui significa "existem bytes de imagem de
/// verdade", não "um registro foi lido de volta do banco".
///
/// O `prepare` é o gate de custo visível ao usuário: ele resolve as
/// pré-condições (provedor configurado, gasto autorizado) e monta a frase com a
/// estimativa de valor. Nenhuma chamada de rede acontece nessa fase.
class GenerateImageAgentTool extends AgentWriteToolHandler {
  GenerateImageAgentTool({
    required this.port,
    required this.inbox,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  /// Wire name — precisa bater com o catálogo (`PlayToolRegistry`).
  static const String toolName = 'generate_image';

  /// Proporção padrão do artefato de conversa. A escolha do tamanho aceito pelo
  /// fornecedor é do adapter, não do modelo de linguagem.
  static const int defaultWidth = 1024;
  static const int defaultHeight = 1024;

  /// Porta do módulo de imagem (o assistente não conhece o fornecedor).
  final PlayImageGenerationPort port;

  /// Canal lateral por onde a imagem gerada chega à conversa.
  final PlayGeneratedImageInbox inbox;

  final DateTime Function() _clock;

  @override
  String get name => toolName;

  @override
  Future<AgentWritePreparation> prepare(
    AgentToolCall call,
    AgentToolContext context,
  ) async {
    final prompt = _readPrompt(call.arguments);
    if (prompt == null) {
      return AgentWritePreparation.blocked(
        question:
            'Qual imagem você quer que eu gere? Descreva a cena, o ambiente e '
            'o estilo.',
        missingSlots: const ['prompt'],
      );
    }

    // Gate de custo visível, ANTES de qualquer rede. As duas falhas são
    // distintas de propósito: "não configurado" é problema de instalação,
    // "não autorizado" é decisão de gasto — e o usuário precisa saber qual é.
    if (!port.isConfigured) {
      return AgentWritePreparation.blocked(
        question:
            'A geração de imagem não está configurada neste ambiente. '
            'O backend de imagem precisa estar ativo para eu gerar.',
        conflicts: const ['image_provider_not_configured'],
      );
    }
    if (!port.isAuthorized) {
      return AgentWritePreparation.blocked(
        question:
            'A geração de imagem está pronta, mas o gasto não foi autorizado '
            'neste ambiente. Ligue a autorização de custo para eu gerar.',
        conflicts: const ['image_generation_not_authorized'],
      );
    }

    final cost = port.estimatedCostUsd;
    final costLine = cost == null || port.isMock
        ? _costLineForUnpaid()
        : 'Custo: US\$ ${cost.toStringAsFixed(3)} por imagem (estimativa da '
              'tabela pública do provedor — não é fatura).';

    return AgentWritePreparation(
      canProceed: true,
      summary:
          'Vou gerar uma imagem com esta descrição:\n'
          '"$prompt"\n'
          '$costLine',
      preview: AgentWritePreview(
        operation: toolName,
        module: 'visual',
        parameters: {'prompt': prompt, 'provider': port.providerId},
        changes: [
          'Uma imagem nova será gerada e exibida nesta conversa.',
          'Nenhum dado do ERP é criado, alterado ou apagado.',
          costLine,
        ],
      ),
    );
  }

  @override
  Future<AgentToolResult> handle(
    AgentToolCall call,
    AgentToolContext context,
  ) async {
    final prompt = _readPrompt(call.arguments);
    if (prompt == null) {
      return AgentToolResult.failure(
        callId: call.id,
        name: name,
        error: 'missing_prompt',
      );
    }

    final PlayImageGenerationOutcome outcome;
    try {
      outcome = await port.generate(
        PlayImageGenerationRequest(
          prompt: prompt,
          width: defaultWidth,
          height: defaultHeight,
        ),
      );
    } catch (_) {
      return AgentToolResult.failure(
        callId: call.id,
        name: name,
        error: 'image_generation_failed',
      );
    }

    if (!outcome.succeeded || outcome.image == null) {
      return AgentToolResult.failure(
        callId: call.id,
        name: name,
        error: outcome.errorCode ?? 'image_generation_failed',
        data: {
          'operation': toolName,
          'module': 'visual',
          'provider': port.providerId,
          if (outcome.errorMessage != null)
            'errorMessage': outcome.errorMessage,
          'retryable': outcome.retryable,
        },
      );
    }

    final image = outcome.image!;
    if (!image.hasBytes) {
      // Uma "imagem" sem bytes não é sucesso. Nunca reportar artefato vazio.
      return AgentToolResult.failure(
        callId: call.id,
        name: name,
        error: 'empty_image',
        data: {'operation': toolName, 'module': 'visual'},
      );
    }

    // O artefato viaja pelo canal lateral: o resultado do tool é serializado
    // para o reasoner, e bytes de imagem não têm lugar no contexto do modelo.
    inbox.add(image);

    return AgentToolResult(
      callId: call.id,
      name: name,
      ok: true,
      verified: true,
      // Ver acima: a imagem é real, mas o ERP não foi tocado.
      mutatesErp: false,
      data: {
        'operation': toolName,
        'module': 'visual',
        'imageGenerated': true,
        'isMock': image.isMock,
        'provider': image.providerId,
        'model': image.model,
        'size': image.size,
        'quality': image.quality,
        'byteLength': image.bytes.length,
        'notice': image.isMock
            ? 'Imagem do preview conceitual local (sem custo) — não é o '
                  'resultado de um provedor pago.'
            : 'Imagem real gerada pelo provedor configurado.',
        'generatedAt': _clock().toUtc().toIso8601String(),
      },
    );
  }

  /// Lê e normaliza o prompt. Ausente ou vazio devolve `null` — nunca um
  /// placeholder silencioso.
  String? _readPrompt(Map<String, Object?> arguments) {
    final raw = arguments['prompt'];
    if (raw is! String) {
      return null;
    }
    final trimmed = raw.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  String _costLineForUnpaid() => port.isMock
      ? 'Custo: nenhum — este ambiente usa o preview conceitual local.'
      : 'Custo: não estimado para este provedor.';
}
