import 'package:flutter/material.dart';

import '../../domain/play_generated_image/play_generated_image.dart';
import '../../domain/play_generated_image/play_generated_image_saver.dart';

/// IMG-1 — a imagem gerada, exibida **dentro** da mensagem do chat.
///
/// Três decisões de produto estão codificadas aqui:
///
/// 1. **A imagem aparece de verdade.** É `Image.memory` sobre os bytes que o
///    provedor devolveu — não um placeholder, não um ícone, não uma promessa.
/// 2. **Preview conceitual nunca se passa por geração real.** Quando
///    `image.isMock` é verdadeiro, uma faixa diz, em texto, que aquilo não é o
///    resultado de um provedor pago.
/// 3. **Salvar é uma ação separada e explícita.** A geração já aconteceu (e foi
///    cobrada); gravar em disco é escolha do usuário, então o botão é o único
///    caminho para tocar o sistema de arquivos.
class PlayGeneratedImageCard extends StatefulWidget {
  const PlayGeneratedImageCard({
    super.key,
    required this.image,
    this.saver,
    this.maxHeight = 420,
  });

  final PlayGeneratedImage image;

  /// Sem saver não há gravação — e o botão não é oferecido, em vez de falhar
  /// depois do toque.
  final PlayGeneratedImageSaver? saver;

  final double maxHeight;

  @override
  State<PlayGeneratedImageCard> createState() => _PlayGeneratedImageCardState();
}

enum _SaveState { idle, saving, saved, cancelled, failed }

class _PlayGeneratedImageCardState extends State<PlayGeneratedImageCard> {
  _SaveState _state = _SaveState.idle;
  String? _savedPath;

  static const String saveLabel = 'Salvar imagem';
  static const String savingLabel = 'Salvando…';
  static const String cancelledLabel = 'Salvamento cancelado.';
  static const String failedLabel =
      'Não foi possível salvar a imagem. Tente novamente.';

  Future<void> _save() async {
    final saver = widget.saver;
    if (saver == null || _state == _SaveState.saving) {
      return;
    }
    setState(() => _state = _SaveState.saving);
    final outcome = await saver.save(widget.image);
    if (!mounted) {
      return;
    }
    setState(() {
      if (outcome.isSuccess) {
        _state = _SaveState.saved;
        _savedPath = outcome.savedPath;
      } else if (outcome.cancelled) {
        _state = _SaveState.cancelled;
      } else {
        _state = _SaveState.failed;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final image = widget.image;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: widget.maxHeight),
              child: Image.memory(
                image.bytes,
                fit: BoxFit.contain,
                gaplessPlayback: true,
                semanticLabel: 'Imagem gerada: ${image.prompt}',
                errorBuilder: (context, error, stackTrace) => Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.red.shade200),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Text(
                    'A imagem foi gerada, mas não pôde ser exibida aqui.',
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          if (image.isMock)
            const _MockNotice()
          else
            Text(
              '${image.originLabelPt}'
              '${image.model.isEmpty ? '' : ' · ${image.model}'}'
              '${image.size.isEmpty ? '' : ' · ${image.size}'}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          const SizedBox(height: 6),
          Row(
            children: [
              FilledButton.tonalIcon(
                onPressed: widget.saver == null || _state == _SaveState.saving
                    ? null
                    : _save,
                icon: const Icon(Icons.download_rounded, size: 18),
                label: Text(
                  _state == _SaveState.saving ? savingLabel : saveLabel,
                ),
              ),
            ],
          ),
          if (_state == _SaveState.saved && _savedPath != null) ...[
            const SizedBox(height: 4),
            Text(
              'Imagem salva em $_savedPath',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
          if (_state == _SaveState.cancelled) ...[
            const SizedBox(height: 4),
            Text(cancelledLabel, style: Theme.of(context).textTheme.bodySmall),
          ],
          if (_state == _SaveState.failed) ...[
            const SizedBox(height: 4),
            Text(
              failedLabel,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Colors.red.shade700,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Aviso permanente para imagem de preview conceitual.
class _MockNotice extends StatelessWidget {
  const _MockNotice();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.amber.shade50,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.amber.shade200),
      ),
      child: Text(
        'Preview conceitual local — não é o resultado do provedor de imagem.',
        style: Theme.of(context).textTheme.bodySmall,
      ),
    );
  }
}
