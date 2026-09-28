import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/primary_button.dart';
import '../models/visual_render_result.dart';
import '../providers/visual_preview_providers.dart';
import '../visual_preview_tokens.dart';

/// Área de preview da visualização premium.
///
/// Exibe os estados da experiência sem nenhum texto técnico: vazio,
/// preparando, gerando, sucesso e erro — sempre em linguagem comercial.
class VisualPreviewArea extends StatelessWidget {
  const VisualPreviewArea({
    super.key,
    required this.state,
    required this.onGenerate,
    required this.onRetry,
    this.onSave,
  });

  final VisualRenderUiState state;
  final VoidCallback onGenerate;
  final VoidCallback onRetry;
  final Future<void> Function(VisualRenderResult result)? onSave;

  @override
  Widget build(BuildContext context) {
    final content = switch (state) {
      VisualRenderIdle() => _IdleState(onGenerate: onGenerate),
      VisualRenderPreparing() => const _WorkingState(
        key: Key('visual_preview_preparing'),
        message: 'Preparando sua visualização...',
      ),
      VisualRenderGenerating() => const _WorkingState(
        key: Key('visual_preview_generating'),
        message: 'Criando a visualização premium do seu evento...',
      ),
      VisualRenderReady(:final result) => _ReadyState(
        result: result,
        onSave: onSave,
      ),
      VisualRenderFailed(:final retryable) => _ErrorState(
        retryable: retryable,
        onRetry: onRetry,
        onGenerate: onGenerate,
      ),
    };

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 240),
      child: content,
    );
  }
}

class _IdleState extends StatelessWidget {
  const _IdleState({required this.onGenerate});

  final VoidCallback onGenerate;

  @override
  Widget build(BuildContext context) {
    return _Frame(
      key: const Key('visual_preview_idle'),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.auto_awesome_outlined,
            size: 40,
            color: VisualPreviewTokens.gold,
          ),
          const SizedBox(height: 14),
          Text(
            'Sua visualização premium está pronta para ser criada',
            textAlign: TextAlign.center,
            style: AppTextStyles.titleMedium,
          ),
          const SizedBox(height: 8),
          Text(
            'Toque em ✨ Gerar Imagem Premium para gerar a visualização '
            'cinematográfica do seu evento.',
            textAlign: TextAlign.center,
            style: AppTextStyles.bodyMedium,
          ),
        ],
      ),
    );
  }
}

class _WorkingState extends StatelessWidget {
  const _WorkingState({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return _Frame(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 34,
            height: 34,
            child: CircularProgressIndicator(
              strokeWidth: 2.5,
              color: VisualPreviewTokens.gold,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            message,
            textAlign: TextAlign.center,
            style: AppTextStyles.titleSmall.copyWith(
              color: VisualPreviewTokens.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _ReadyState extends StatelessWidget {
  const _ReadyState({required this.result, this.onSave});

  final VisualRenderResult result;
  final Future<void> Function(VisualRenderResult result)? onSave;

  @override
  Widget build(BuildContext context) {
    return _Frame(
      key: const Key('visual_preview_ready'),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'VISUALIZAÇÃO PREMIUM',
            style: VisualPreviewTokens.overlineStyle,
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: GestureDetector(
              key: const Key('visual_preview_image_tap'),
              onTap: () => _showZoomed(context),
              child: AspectRatio(
                aspectRatio: 1280 / 1024,
                child: Image.memory(
                  result.imageBytes,
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.auto_awesome,
                size: 14,
                color: VisualPreviewTokens.gold,
              ),
              const SizedBox(width: 6),
              Text(
                result.isMock
                    ? 'Preview conceitual gerado'
                    : 'Visualização gerada',
                style: AppTextStyles.caption.copyWith(
                  color: VisualPreviewTokens.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            alignment: WrapAlignment.center,
            children: [
              OutlinedButton.icon(
                key: const Key('visual_preview_zoom_button'),
                onPressed: () => _showZoomed(context),
                icon: const Icon(Icons.zoom_in, size: 18),
                label: const Text('Ampliar'),
              ),
              if (onSave != null)
                OutlinedButton.icon(
                  key: const Key('visual_preview_save_button'),
                  onPressed: () => onSave!(result),
                  icon: const Icon(Icons.save_alt, size: 18),
                  label: const Text('Salvar'),
                ),
            ],
          ),
        ],
      ),
    );
  }

  void _showZoomed(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        key: const Key('visual_preview_zoomed'),
        backgroundColor: Colors.black,
        insetPadding: const EdgeInsets.all(16),
        child: InteractiveViewer(
          minScale: 1,
          maxScale: 4,
          child: Image.memory(result.imageBytes, fit: BoxFit.contain),
        ),
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({
    required this.retryable,
    required this.onRetry,
    required this.onGenerate,
  });

  final bool retryable;
  final VoidCallback onRetry;
  final VoidCallback onGenerate;

  @override
  Widget build(BuildContext context) {
    return _Frame(
      key: const Key('visual_preview_error'),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.error_outline,
            size: 36,
            color: VisualPreviewTokens.error,
          ),
          const SizedBox(height: 12),
          Text(
            'Não foi possível criar sua visualização agora.',
            textAlign: TextAlign.center,
            style: AppTextStyles.titleSmall,
          ),
          const SizedBox(height: 6),
          Text(
            retryable
                ? 'Tente novamente em instantes.'
                : 'Verifique os dados do evento e tente novamente.',
            textAlign: TextAlign.center,
            style: AppTextStyles.bodyMedium,
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: 220,
            child: PrimaryButton(
              key: const Key('visual_preview_retry_button'),
              label: 'Tentar novamente',
              onPressed: retryable ? onRetry : onGenerate,
            ),
          ),
        ],
      ),
    );
  }
}

class _Frame extends StatelessWidget {
  const _Frame({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Center(child: child),
    );
  }
}
