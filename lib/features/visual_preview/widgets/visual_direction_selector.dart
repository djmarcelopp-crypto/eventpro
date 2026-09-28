import 'package:flutter/material.dart';

import '../../../core/theme/app_text_styles.dart';
import '../models/visual_direction.dart';
import '../models/visual_style.dart';
import '../visual_preview_tokens.dart';

/// Seleção de direção artística (estilo, ambiente, período e atmosfera).
///
/// Segue o Design System: rótulos uppercase, seleção dourada discreta e
/// superfícies grafite. É uma escolha comercial do usuário — nunca um dado
/// derivado de produção.
class VisualDirectionSelector extends StatelessWidget {
  const VisualDirectionSelector({
    super.key,
    required this.direction,
    required this.onChanged,
  });

  final VisualDirection direction;
  final ValueChanged<VisualDirection> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Section(
          title: 'Estilo visual',
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final style in VisualStyle.values)
                _ChoiceChip(
                  key: Key('visual_style_${style.name}'),
                  label: style.label,
                  selected: direction.style == style,
                  onSelected: () {
                    onChanged(direction.copyWith(style: style));
                  },
                ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        _Section(
          title: 'Ambiente',
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final environment in VisualEnvironment.values)
                _ChoiceChip(
                  key: Key('visual_environment_${environment.name}'),
                  label: environment.label,
                  selected: direction.environment == environment,
                  onSelected: () {
                    onChanged(direction.copyWith(environment: environment));
                  },
                ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        _Section(
          title: 'Período do evento',
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final moment in VisualMoment.values)
                _ChoiceChip(
                  key: Key('visual_moment_${moment.name}'),
                  label: moment.label,
                  selected: direction.moment == moment,
                  onSelected: () {
                    onChanged(direction.copyWith(moment: moment));
                  },
                ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        _Section(
          title: 'Atmosfera',
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final atmosphere in VisualAtmosphere.values)
                _ChoiceChip(
                  key: Key('visual_atmosphere_${atmosphere.name}'),
                  label: atmosphere.label,
                  selected: direction.atmosphere == atmosphere,
                  onSelected: () {
                    onChanged(direction.copyWith(atmosphere: atmosphere));
                  },
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child});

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

class _ChoiceChip extends StatelessWidget {
  const _ChoiceChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onSelected,
  });

  final String label;
  final bool selected;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onSelected,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
        decoration: BoxDecoration(
          color: selected
              ? VisualPreviewTokens.gold
              : VisualPreviewTokens.surfaceVariant,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected
                ? VisualPreviewTokens.gold
                : VisualPreviewTokens.border,
          ),
        ),
        child: Text(
          label,
          style: AppTextStyles.titleSmall.copyWith(
            fontSize: 13,
            color: selected
                ? VisualPreviewTokens.onGold
                : VisualPreviewTokens.textSecondary,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}
