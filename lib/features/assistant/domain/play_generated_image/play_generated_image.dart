import 'dart:typed_data';

/// IMG-1 — uma imagem realmente gerada por um provedor, pronta para exibição.
///
/// O nome diz **generated**, e não "preview": uma imagem de `isMock == true`
/// veio do preview conceitual local e é marcada como tal. A UI usa essa flag
/// para nunca apresentar um desenho de demonstração como se fosse o resultado
/// do provedor pago — o defeito que o produto proíbe explicitamente.
///
/// O objeto carrega os **bytes** da imagem. Um caminho de arquivo não serve
/// aqui: a imagem precisa ser exibida na hora, antes de existir em disco, e o
/// usuário decide depois se quer salvar.
class PlayGeneratedImage {
  const PlayGeneratedImage({
    required this.id,
    required this.bytes,
    required this.mimeType,
    required this.prompt,
    required this.providerId,
    required this.createdAt,
    this.model = '',
    this.size = '',
    this.quality = '',
    this.isMock = false,
  });

  /// Identificador estável do artefato nesta conversa.
  final String id;

  final Uint8List bytes;
  final String mimeType;

  /// O prompt efetivamente enviado ao provedor (o que foi cobrado).
  final String prompt;

  /// Provedor que produziu a imagem (`openai.gpt-image`, `local.mock`, …).
  final String providerId;

  final DateTime createdAt;

  final String model;
  final String size;
  final String quality;

  /// `true` quando a imagem é do preview conceitual local, não do provedor pago.
  final bool isMock;

  bool get hasBytes => bytes.isNotEmpty;

  /// Extensão de arquivo derivada do MIME — nunca inventada.
  String get fileExtension => switch (mimeType.toLowerCase()) {
    'image/jpeg' || 'image/jpg' => 'jpg',
    'image/webp' => 'webp',
    _ => 'png',
  };

  /// Rótulo curto para a UI (sem termos técnicos de fornecedor).
  String get originLabelPt =>
      isMock ? 'Preview conceitual (sem custo)' : 'Imagem gerada por IA';

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'mimeType': mimeType,
    'byteLength': bytes.length,
    'providerId': providerId,
    'model': model,
    'size': size,
    'quality': quality,
    'isMock': isMock,
    'promptLength': prompt.length,
  };
}
