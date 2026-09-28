/// Erro estruturado retornado por um [VisualRenderProvider].
///
/// Segue o mesmo padrão de `AssistantModelError` do módulo de IA: um código
/// estável para decisão programática, uma mensagem apresentável e a flag de
/// retentativa. A UI nunca exibe `code` ou `details` crus.
class VisualRenderError {
  const VisualRenderError({
    required this.code,
    required this.message,
    this.retryable = false,
    this.details = const [],
  });

  /// Código estável, ex.: `provider_not_configured`, `render_failed`.
  final String code;

  /// Mensagem apresentável em PT-BR.
  final String message;

  /// Indica se uma nova tentativa pode resolver o erro.
  final bool retryable;

  final List<String> details;
}
