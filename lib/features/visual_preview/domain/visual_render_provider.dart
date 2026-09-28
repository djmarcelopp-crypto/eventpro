import 'package:eventpro/features/visual_preview/domain/visual_render_error.dart';
import 'package:eventpro/features/visual_preview/models/visual_render_request.dart';
import 'package:eventpro/features/visual_preview/models/visual_render_result.dart';

/// Resultado de uma chamada de renderização.
///
/// Evita exceções atravessando o domínio: [error] preenchido representa uma
/// falha estruturada (ex.: provider não configurado), [result] preenchido
/// representa sucesso.
class VisualRenderResponse {
  const VisualRenderResponse({this.result, this.error});

  final VisualRenderResult? result;
  final VisualRenderError? error;

  bool get isSuccess => result != null && error == null;
}

/// Contrato da interface de renderização visual (Render Provider).
///
/// O domínio depende APENAS desta abstração — nenhuma implementação concreta
/// (motor de IA, API externa, mock local) é conhecida aqui. Futuros provedores
/// devem implementar esta interface sem alterar o domínio.
abstract interface class VisualRenderProvider {
  /// Identificador estável do provedor, ex.: `local.mock`, `openai.dall-e`.
  String get id;

  /// Nome comercial exibido na UI de seleção de provedor.
  String get displayName;

  /// Renderiza a cena descrita em [request] em uma imagem.
  ///
  /// Retorna um [VisualRenderResponse] estruturado — não lança exceções
  /// esperadas. Erros de infraestrutura imprevistos podem ser capturados pelo
  /// chamador.
  Future<VisualRenderResponse> render(VisualRenderRequest request);
}
