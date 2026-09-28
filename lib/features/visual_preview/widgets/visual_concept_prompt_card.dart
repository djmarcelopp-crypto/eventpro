import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/feedback/app_snackbar.dart';
import '../providers/visual_preview_providers.dart';
import '../visual_preview_tokens.dart';

/// Card da Etapa 1 — "✨ Gerar Conceito Visual".
///
/// Exibe o prompt premium gerado a partir dos dados reais do orçamento
/// ([VisualBriefProducer] via [visualBriefProvider]) e permite visualizar,
/// **editar** e **copiar**. Não chama nenhuma API externa: apenas reapresenta
/// o [VisualBrief] produzido pela fundação de prompt.
class VisualConceptPromptCard extends ConsumerStatefulWidget {
  const VisualConceptPromptCard({super.key, required this.quoteId});

  final String quoteId;

  @override
  ConsumerState<VisualConceptPromptCard> createState() =>
      _VisualConceptPromptCardState();
}

class _VisualConceptPromptCardState
    extends ConsumerState<VisualConceptPromptCard> {
  final _draftController = TextEditingController();
  var _isEditing = false;
  var _expanded = false;
  var _hydrated = false;

  @override
  void dispose() {
    _draftController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final briefAsync = ref.watch(visualBriefProvider(widget.quoteId));
    final generated = briefAsync.value?.prompt ?? '';

    // Hidrata o editor com o prompt gerado na primeira renderização com dados.
    // A exposição desse prompt como fonte da geração (Etapa 1 → botão Gerar
    // Imagem) é feita pelo `visualConceptPromptProvider`, sincronizado via
    // `VisualConceptPromptController`.
    if (!_hydrated && generated.isNotEmpty) {
      _hydrated = true;
      _draftController.text = generated;
    }

    return Container(
      key: const Key('visual_concept_prompt_card'),
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: VisualPreviewTokens.surface,
        borderRadius: BorderRadius.circular(VisualPreviewTokens.radiusCard),
        border: Border.all(color: VisualPreviewTokens.border),
      ),
      child: briefAsync.when(
        loading: () => const Center(
          child: Padding(
            padding: EdgeInsets.all(8),
            child: CircularProgressIndicator(
              color: VisualPreviewTokens.gold,
              strokeWidth: 2.5,
            ),
          ),
        ),
        error: (_, _) => Text(
          'Não foi possível gerar o conceito visual a partir deste orçamento.',
          style: AppTextStyles.bodyMedium.copyWith(
            color: VisualPreviewTokens.textSecondary,
          ),
        ),
        data: (_) => _buildContent(generated),
      ),
    );
  }

  Widget _buildContent(String generated) {
    final draft = _draftController.text.isEmpty
        ? generated
        : _draftController.text;

    final header = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: VisualPreviewTokens.gold.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(
            Icons.auto_awesome,
            size: 20,
            color: VisualPreviewTokens.gold,
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '✨ Gerar Conceito Visual',
                style: AppTextStyles.titleMedium.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Prompt premium gerado a partir dos dados reais do orçamento',
                style: AppTextStyles.caption.copyWith(
                  color: VisualPreviewTokens.textMuted,
                ),
              ),
            ],
          ),
        ),
      ],
    );

    if (_isEditing) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          header,
          const SizedBox(height: 18),
          TextField(
            key: const Key('visual_concept_prompt_editor'),
            controller: _draftController,
            maxLines: 10,
            minLines: 6,
            style: AppTextStyles.bodyMedium.copyWith(
              color: VisualPreviewTokens.textPrimary,
            ),
            onChanged: (value) {
              ref
                  .read(visualConceptPromptProvider(widget.quoteId).notifier)
                  .setCurrentPrompt(value);
            },
            decoration: InputDecoration(
              filled: true,
              fillColor: VisualPreviewTokens.surfaceVariant,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(
                  VisualPreviewTokens.radiusCell,
                ),
                borderSide: BorderSide(color: VisualPreviewTokens.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(
                  VisualPreviewTokens.radiusCell,
                ),
                borderSide: BorderSide(color: VisualPreviewTokens.border),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                key: const Key('visual_concept_prompt_cancel_edit'),
                onPressed: () {
                  setState(() {
                    _isEditing = false;
                    _draftController.text = generated;
                  });
                  ref
                      .read(
                        visualConceptPromptProvider(widget.quoteId).notifier,
                      )
                      .resetToGenerated();
                },
                child: const Text('Cancelar'),
              ),
              const SizedBox(width: 8),
              FilledButton.icon(
                key: const Key('visual_concept_prompt_copy_button'),
                onPressed: () => _copy(_draftController.text),
                icon: const Icon(Icons.copy, size: 18),
                label: const Text('Copiar prompt'),
              ),
            ],
          ),
        ],
      );
    }

    final short = _shorten(draft);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        header,
        const SizedBox(height: 18),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: VisualPreviewTokens.surfaceVariant,
            borderRadius: BorderRadius.circular(VisualPreviewTokens.radiusCell),
            border: Border.all(color: VisualPreviewTokens.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _expanded ? draft : short,
                key: const Key('visual_concept_prompt_text'),
                style: AppTextStyles.bodyMedium.copyWith(
                  color: VisualPreviewTokens.textPrimary,
                ),
              ),
              if (draft.length > _maxPreviewLength)
                GestureDetector(
                  onTap: () => setState(() => _expanded = !_expanded),
                  child: Text(
                    _expanded ? 'Ver menos' : 'Ver mais',
                    style: AppTextStyles.labelLarge.copyWith(
                      color: VisualPreviewTokens.gold,
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            TextButton.icon(
              key: const Key('visual_concept_prompt_edit_button'),
              onPressed: () => setState(() => _isEditing = true),
              icon: const Icon(Icons.edit_outlined, size: 18),
              label: const Text('Editar'),
            ),
            const SizedBox(width: 8),
            OutlinedButton.icon(
              key: const Key('visual_concept_prompt_regenerate'),
              onPressed: () {
                setState(() {
                  _draftController.text = generated;
                  _expanded = false;
                });
                ref
                    .read(visualConceptPromptProvider(widget.quoteId).notifier)
                    .resetToGenerated();
              },
              icon: const Icon(Icons.refresh, size: 18),
              label: const Text('Regenerar'),
            ),
            const SizedBox(width: 8),
            FilledButton.icon(
              key: const Key('visual_concept_prompt_copy_button'),
              onPressed: () => _copy(draft),
              icon: const Icon(Icons.copy, size: 18),
              label: const Text('Copiar prompt'),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _copy(String text) async {
    final clean = text.trim();
    if (clean.isEmpty) {
      AppSnackbar.warning('Não há prompt para copiar ainda.');
      return;
    }
    await Clipboard.setData(ClipboardData(text: clean));
    if (!mounted) {
      return;
    }
    AppSnackbar.success('Prompt copiado para a área de transferência.');
  }

  static const int _maxPreviewLength = 320;

  String _shorten(String value) {
    if (value.length <= _maxPreviewLength) {
      return value;
    }
    return '${value.substring(0, _maxPreviewLength)}…';
  }
}
