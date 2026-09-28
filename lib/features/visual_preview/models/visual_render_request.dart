import 'visual_brief.dart';

/// Pedido de renderização visual.
///
/// Carrega o [brief] completo e as dimensões desejadas da imagem final. O
/// domínio não conhece nenhum provedor concreto — o request é agnóstico.
///
/// O campo [promptOverride] (opcional) carrega o **prompt efetivo** da
/// geração — normalmente derivado do [brief] pela `VisualBriefBuilder`, mas
/// podendo vir de uma edição feita pelo usuário na Etapa 1. Quando presente,
/// [effectivePrompt] o usa; caso contrário, usa `brief.prompt`.
class VisualRenderRequest {
  const VisualRenderRequest({
    required this.brief,
    this.width = 1280,
    this.height = 1024,
    this.promptOverride,
  });

  final VisualBrief brief;
  final int width;
  final int height;

  /// Prompt efetivo para a geração. Se informado, transporta o prompt editado
  /// pela Etapa 1; senão, usa o prompt gerado pela fundação ([brief.prompt]).
  final String? promptOverride;

  /// O prompt textual a ser usado pelo provedor de geração.
  String get effectivePrompt {
    final override = promptOverride?.trim();
    if (override != null && override.isNotEmpty) {
      return override;
    }
    return brief.prompt;
  }
}
