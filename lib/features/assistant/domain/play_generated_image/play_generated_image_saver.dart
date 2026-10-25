import 'play_generated_image.dart';

/// IMG-1 — resultado de uma tentativa de salvar a imagem em disco.
///
/// Cancelar e falhar são estados **distintos**: um usuário que fechou o
/// diálogo de destino não deve ver "não foi possível salvar". O adapter de
/// infraestrutura já distingue os dois; este tipo preserva a distinção até a UI.
class PlayGeneratedImageSaveOutcome {
  const PlayGeneratedImageSaveOutcome({
    this.savedPath,
    this.cancelled = false,
    this.failed = false,
  });

  const PlayGeneratedImageSaveOutcome.saved(String path)
    : savedPath = path,
      cancelled = false,
      failed = false;

  const PlayGeneratedImageSaveOutcome.cancelled()
    : savedPath = null,
      cancelled = true,
      failed = false;

  const PlayGeneratedImageSaveOutcome.failed()
    : savedPath = null,
      cancelled = false,
      failed = true;

  final String? savedPath;
  final bool cancelled;
  final bool failed;

  bool get isSuccess => savedPath != null && !cancelled && !failed;
}

/// IMG-1 — porta de gravação da imagem gerada.
///
/// Declarada pelo assistente e implementada pela infraestrutura de arquivos, o
/// que mantém a camada de conversa sem dependência de `file_picker`/`dart:io`.
/// A imagem só é gravada quando o usuário pede: a geração e a gravação são
/// decisões separadas.
abstract interface class PlayGeneratedImageSaver {
  Future<PlayGeneratedImageSaveOutcome> save(PlayGeneratedImage image);

  /// Nome de arquivo sugerido pelo produto (sem caminho).
  String suggestedFilename(PlayGeneratedImage image);
}
