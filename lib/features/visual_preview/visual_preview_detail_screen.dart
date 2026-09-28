import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/event_pro_back_button.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/feedback/app_empty_state.dart';
import '../../core/widgets/feedback/app_snackbar.dart';
import 'models/visual_render_result.dart';
import 'models/visual_scene.dart';
import 'providers/visual_preview_providers.dart';
import 'visual_preview_tokens.dart';
import 'widgets/visual_concept_prompt_card.dart';
import 'widgets/visual_direction_selector.dart';
import 'widgets/visual_preview_area.dart';
import 'widgets/visual_scene_summary.dart';

/// Tela premium do módulo Visualização Premium.
///
/// A experiência comercial: seleção de direção artística, resumo da cena com
/// dados reais do orçamento e a ação principal "Gerar Imagem Premium".
class VisualPreviewDetailScreen extends ConsumerStatefulWidget {
  const VisualPreviewDetailScreen({super.key, required this.quoteId});

  final String quoteId;

  @override
  ConsumerState<VisualPreviewDetailScreen> createState() =>
      _VisualPreviewDetailScreenState();
}

class _VisualPreviewDetailScreenState
    extends ConsumerState<VisualPreviewDetailScreen> {
  Future<void> _generate() async {
    // O prompt usado é o PROMPT ATUAL da Etapa 1 (gerado ou editado pelo
    // usuário) — nunca apenas `brief.prompt` quando houve edição.
    final prompt = ref
        .read(visualConceptPromptProvider(widget.quoteId))
        .currentPrompt
        .trim();
    await ref
        .read(visualRenderControllerProvider(widget.quoteId).notifier)
        .generate(prompt: prompt.isEmpty ? null : prompt);
  }

  Future<void> _saveImage(VisualRenderResult result) async {
    final filename =
        'visualizacao_premium_${DateTime.now().millisecondsSinceEpoch}.png';
    final outcome = await ref
        .read(visualPreviewImageExporterProvider)
        .export(bytes: result.imageBytes, filename: filename);
    if (!mounted) {
      return;
    }
    if (outcome.isSuccess && outcome.savedPath != null) {
      AppSnackbar.success('Imagem salva em ${outcome.savedPath}');
    } else if (outcome.cancelled) {
      AppSnackbar.show('Salvamento cancelado');
    } else {
      AppSnackbar.error(
        'Não foi possível salvar a imagem agora. Tente novamente.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final sceneAsync = ref.watch(visualSceneProvider(widget.quoteId));
    final renderState = ref.watch(
      visualRenderControllerProvider(widget.quoteId),
    );

    return Scaffold(
      key: const Key('visual_preview_detail_screen'),
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: EventProBackButton(onBack: () => context.pop()),
        title: Text(
          'Visualização Premium',
          style: AppTextStyles.headlineMedium.copyWith(fontSize: 20),
        ),
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.white,
        elevation: 0,
      ),
      body: sceneAsync.when(
        data: (scene) => _buildSceneBody(context, scene, renderState),
        loading: () => const Center(
          child: CircularProgressIndicator(color: AppColors.primary),
        ),
        error: (_, _) => AppEmptyState(
          key: const Key('visual_preview_scene_error'),
          title: 'Evento não encontrado',
          message:
              'Não foi possível carregar os dados deste orçamento para a '
              'visualização.',
          icon: Icons.event_busy_outlined,
          primaryActionLabel: 'Voltar',
          onPrimaryAction: () => context.pop(),
        ),
      ),
    );
  }

  Widget _buildSceneBody(
    BuildContext context,
    VisualScene scene,
    VisualRenderUiState renderState,
  ) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        VisualPreviewTokens.spaceLg,
        VisualPreviewTokens.spaceMd,
        VisualPreviewTokens.spaceLg,
        VisualPreviewTokens.spaceXl,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 880),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _HeaderCard(scene: scene),
              const SizedBox(height: 28),
              const _SectionTitle(
                title: 'Etapa 1 — Gerar Conceito Visual',
                hint: 'Gere, edite e copie o prompt premium do evento',
              ),
              const SizedBox(height: 14),
              VisualConceptPromptCard(quoteId: widget.quoteId),
              const SizedBox(height: 28),
              const _SectionTitle(
                title: 'Direção artística',
                hint: 'Escolha o visual do render conceitual',
              ),
              const SizedBox(height: 14),
              _DirectionCard(scene: scene),
              const SizedBox(height: 28),
              const _SectionTitle(
                title: 'Resumo da cena',
                hint: 'Dados reais do orçamento',
              ),
              const SizedBox(height: 14),
              _SceneCard(scene: scene),
              const SizedBox(height: 28),
              const _SectionTitle(
                title: 'Preview da visualização',
                hint: 'Imagem conceitual premium do evento',
              ),
              const SizedBox(height: 14),
              VisualPreviewArea(
                state: renderState,
                onGenerate: _generate,
                onRetry: _generate,
                onSave: _saveImage,
              ),
              const SizedBox(height: 24),
              PrimaryButton(
                key: const Key('visual_preview_generate_button'),
                label: _generateLabel(renderState),
                isLoading:
                    renderState is VisualRenderPreparing ||
                    renderState is VisualRenderGenerating,
                onPressed:
                    renderState is VisualRenderPreparing ||
                        renderState is VisualRenderGenerating
                    ? null
                    : _generate,
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _generateLabel(VisualRenderUiState state) {
    return switch (state) {
      VisualRenderReady() => '✨ Gerar novamente',
      VisualRenderFailed() => 'Tentar novamente',
      _ => '✨ Gerar Imagem Premium',
    };
  }
}

class _HeaderCard extends StatelessWidget {
  const _HeaderCard({required this.scene});

  final VisualScene scene;

  @override
  Widget build(BuildContext context) {
    final eventName = scene.eventName?.trim() ?? '';
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: VisualPreviewTokens.surface,
        borderRadius: BorderRadius.circular(VisualPreviewTokens.radiusCard),
        border: Border.all(color: VisualPreviewTokens.border),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: VisualPreviewTokens.gold.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(
              Icons.auto_awesome,
              size: 24,
              color: VisualPreviewTokens.gold,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  eventName.isEmpty ? 'Evento' : eventName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.titleMedium,
                ),
                const SizedBox(height: 2),
                Text(
                  'Visualização premium do evento',
                  style: AppTextStyles.caption.copyWith(
                    color: VisualPreviewTokens.textMuted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DirectionCard extends StatelessWidget {
  const _DirectionCard({required this.scene});

  final VisualScene scene;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: VisualPreviewTokens.surface,
        borderRadius: BorderRadius.circular(VisualPreviewTokens.radiusCard),
        border: Border.all(color: VisualPreviewTokens.border),
      ),
      child: Consumer(
        builder: (context, ref, _) {
          return VisualDirectionSelector(
            direction: ref.watch(visualDirectionProvider),
            onChanged: (direction) {
              ref.read(visualDirectionProvider.notifier).update(direction);
            },
          );
        },
      ),
    );
  }
}

class _SceneCard extends StatelessWidget {
  const _SceneCard({required this.scene});

  final VisualScene scene;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: VisualPreviewTokens.surface,
        borderRadius: BorderRadius.circular(VisualPreviewTokens.radiusCard),
        border: Border.all(color: VisualPreviewTokens.border),
      ),
      child: VisualSceneSummary(scene: scene),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, required this.hint});

  final String title;
  final String hint;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title.toUpperCase(),
          style: AppTextStyles.titleSmall.copyWith(
            color: VisualPreviewTokens.gold,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.4,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          hint,
          style: AppTextStyles.caption.copyWith(
            color: VisualPreviewTokens.textMuted,
          ),
        ),
      ],
    );
  }
}
