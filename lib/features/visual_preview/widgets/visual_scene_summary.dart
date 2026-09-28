import 'package:flutter/material.dart';

import '../../../core/theme/app_text_styles.dart';
import '../models/visual_scene.dart';
import '../models/visual_scene_element.dart';
import '../visual_preview_tokens.dart';

/// Resumo da cena montada a partir dos dados reais do orçamento.
///
/// Exibe os dados factuais do evento, os elementos de produção utilizados e a
/// direção artística — sem duplicar dados manualmente na UI.
class VisualSceneSummary extends StatelessWidget {
  const VisualSceneSummary({super.key, required this.scene});

  final VisualScene scene;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _FactualRow(scene: scene),
        const SizedBox(height: 16),
        _elementsBlock(),
        const SizedBox(height: 16),
        _directionBlock(),
      ],
    );
  }

  Widget _elementsBlock() {
    final elements = scene.elements;
    if (elements.isEmpty) {
      return _Block(
        title: 'Estrutura da cena',
        child: Text(
          'Nenhum equipamento ou estrutura encontrada neste orçamento.',
          style: AppTextStyles.bodyMedium,
        ),
      );
    }

    final byKind = <VisualElementKind, int>{};
    for (final element in elements) {
      byKind.update(
        element.kind,
        (count) => count + element.quantity,
        ifAbsent: () => element.quantity,
      );
    }

    return _Block(
      title: 'Estrutura da cena',
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final entry in byKind.entries)
            _ElementPill(
              key: Key('visual_element_${entry.key.name}'),
              label: entry.key.label,
              quantity: entry.value,
            ),
        ],
      ),
    );
  }

  Widget _directionBlock() {
    final direction = scene.direction;
    return _Block(
      title: 'Direção visual',
      child: Text(
        [
          direction.style.label,
          '•',
          direction.atmosphere.label,
          '•',
          direction.environment.label,
          '•',
          direction.moment.label,
        ].join(' '),
        style: AppTextStyles.bodyMedium.copyWith(
          color: VisualPreviewTokens.textPrimary,
        ),
      ),
    );
  }
}

class _FactualRow extends StatelessWidget {
  const _FactualRow({required this.scene});

  final VisualScene scene;

  @override
  Widget build(BuildContext context) {
    final parts = <String>[
      if (scene.eventName != null && scene.eventName!.trim().isNotEmpty)
        scene.eventName!,
      if (scene.eventType != null && scene.eventType!.trim().isNotEmpty)
        scene.eventType!,
      if (scene.venueName != null && scene.venueName!.trim().isNotEmpty)
        scene.venueName!,
      if (scene.guestCount != null && scene.guestCount! > 0)
        '${scene.guestCount} convidados',
    ];

    return Text(
      parts.isEmpty ? 'Evento sem dados adicionais' : parts.join(' • '),
      style: AppTextStyles.bodyMedium.copyWith(
        color: VisualPreviewTokens.textSecondary,
      ),
    );
  }
}

class _Block extends StatelessWidget {
  const _Block({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title.toUpperCase(),
          style: AppTextStyles.caption.copyWith(
            color: VisualPreviewTokens.textSecondary,
            fontWeight: FontWeight.w600,
            letterSpacing: 1.2,
          ),
        ),
        const SizedBox(height: 10),
        child,
      ],
    );
  }
}

class _ElementPill extends StatelessWidget {
  const _ElementPill({super.key, required this.label, required this.quantity});

  final String label;
  final int quantity;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: VisualPreviewTokens.surfaceVariant,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: VisualPreviewTokens.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: AppTextStyles.caption.copyWith(
              color: VisualPreviewTokens.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
            decoration: BoxDecoration(
              color: VisualPreviewTokens.gold.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              '$quantity',
              style: AppTextStyles.caption.copyWith(
                color: VisualPreviewTokens.gold,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
