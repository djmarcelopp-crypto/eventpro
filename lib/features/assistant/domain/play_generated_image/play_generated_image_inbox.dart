import 'play_generated_image.dart';

/// IMG-1 — caixa de entrada de turno para imagens geradas.
///
/// O problema que ela resolve é de **transporte**, não de negócio. A imagem é
/// produzida dentro de um tool handler do Agent Core, mas quem monta a mensagem
/// do chat é a camada de apresentação. Passar `Uint8List` pelo
/// `AgentToolResult` seria errado por dois motivos:
///
/// 1. o resultado do tool é serializado (`jsonEncode(toDataMap())`) para virar
///    evidência do reasoner — alguns megabytes de base64 entrariam no contexto
///    do modelo, encarecendo e degradando cada turno;
/// 2. o contrato do resultado é sobre fatos verificáveis da operação, e não
///    sobre artefatos binários.
///
/// Então a imagem viaja por um canal lateral de escopo **de turno**: o handler
/// deposita, e a apresentação retira logo depois da resposta. A conversa
/// processa um turno por vez (`_sending`), então não há corrida entre depósito
/// e retirada.
///
/// [take] limpa a caixa: uma imagem nunca é anexada a duas mensagens.
class PlayGeneratedImageInbox {
  final List<PlayGeneratedImage> _pending = [];

  /// Quantas imagens aguardam retirada (diagnóstico/teste).
  int get pendingCount => _pending.length;

  void add(PlayGeneratedImage image) {
    _pending.add(image);
  }

  /// Retira e limpa tudo o que foi depositado.
  List<PlayGeneratedImage> take() {
    if (_pending.isEmpty) {
      return const [];
    }
    final taken = List<PlayGeneratedImage>.unmodifiable(_pending);
    _pending.clear();
    return taken;
  }

  /// Descarta o que estiver pendente sem entregar (falha/stale flight).
  void discard() {
    _pending.clear();
  }
}
