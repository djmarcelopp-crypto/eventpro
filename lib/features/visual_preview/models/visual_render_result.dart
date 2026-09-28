import 'dart:typed_data';

/// Resultado de uma renderização visual.
///
/// Carrega os bytes da imagem gerada e metadados de apresentação. `isMock`
/// sinaliza quando a imagem veio de uma implementação local/demonstrativa,
/// permitindo que a UI comunique "preview conceitual" sem expor termos
/// técnicos.
class VisualRenderResult {
  const VisualRenderResult({
    required this.imageBytes,
    required this.mimeType,
    this.isMock = false,
    this.durationMs,
  });

  final Uint8List imageBytes;
  final String mimeType;
  final bool isMock;
  final int? durationMs;
}
