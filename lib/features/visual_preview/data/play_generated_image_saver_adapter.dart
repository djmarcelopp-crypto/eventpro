import '../../assistant/domain/play_generated_image/play_generated_image.dart';
import '../../assistant/domain/play_generated_image/play_generated_image_saver.dart';
import 'visual_preview_image_exporter.dart';

/// IMG-1 — gravação da imagem gerada reusando a infraestrutura existente.
///
/// Não há uma segunda implementação de "salvar arquivo": é o mesmo
/// `VisualPreviewImageExporter` que já salva a visualização premium
/// (diálogo de destino em desktop, `file_picker` no restante). Duplicar isso
/// significaria dois comportamentos de plataforma para divergir.
class PlayGeneratedImageSaverAdapter implements PlayGeneratedImageSaver {
  const PlayGeneratedImageSaverAdapter({VisualPreviewImageExporter? exporter})
    : _exporter = exporter ?? const PlatformVisualPreviewImageExporter();

  final VisualPreviewImageExporter _exporter;

  @override
  String suggestedFilename(PlayGeneratedImage image) {
    // O id do artefato é estável e único na conversa: o nome nunca colide com
    // uma geração anterior da mesma sessão.
    return 'djproai-imagem-${image.id}.${image.fileExtension}';
  }

  @override
  Future<PlayGeneratedImageSaveOutcome> save(PlayGeneratedImage image) async {
    final outcome = await _exporter.export(
      bytes: image.bytes,
      filename: suggestedFilename(image),
    );
    if (outcome.isSuccess) {
      return PlayGeneratedImageSaveOutcome.saved(outcome.savedPath!);
    }
    if (outcome.cancelled) {
      return const PlayGeneratedImageSaveOutcome.cancelled();
    }
    return const PlayGeneratedImageSaveOutcome.failed();
  }
}
