import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';

/// Official professional rating scale (1–5).
const Map<int, String> professionalRatingLabels = {
  1: 'INICIANTE',
  2: 'BÁSICO',
  3: 'INTERMEDIÁRIO',
  4: 'AVANÇADO',
  5: 'TOP',
};

/// Interactive / display star rating for a team member's professional level.
///
/// When [onChanged] is provided the stars are tappable (1–5). A long-press or
/// the trailing remove action (when [onRemove]) clears the rating back to
/// "Não avaliado".
class TeamProfessionalRatingStars extends StatelessWidget {
  const TeamProfessionalRatingStars({
    super.key,
    required this.rating,
    this.onChanged,
    this.onRemove,
    this.size = 26,
  });

  /// Current rating from 1 to 5, or `null` when not evaluated.
  final int? rating;

  /// When provided, stars become interactive.
  final ValueChanged<int>? onChanged;

  /// Optional action to clear the rating entirely.
  final VoidCallback? onRemove;

  final double size;

  @override
  Widget build(BuildContext context) {
    final active = onChanged != null;
    final selected = rating ?? 0;

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        for (var i = 1; i <= 5; i++)
          Padding(
            padding: const EdgeInsets.only(right: 2),
            child: GestureDetector(
              key: Key('team_rating_star_$i'),
              onTap: active ? () => onChanged!(i) : null,
              child: Icon(
                i <= selected ? Icons.star_rounded : Icons.star_border_rounded,
                size: size,
                color: i <= selected
                    ? AppColors.warning
                    : AppColors.white.withValues(alpha: 0.35),
              ),
            ),
          ),
        if (onRemove != null && rating != null) ...[
          const SizedBox(width: 8),
          InkWell(
            key: const Key('team_rating_remove'),
            onTap: active ? onRemove : null,
            borderRadius: BorderRadius.circular(6),
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: Icon(
                Icons.close,
                size: size * 0.7,
                color: AppColors.white.withValues(alpha: 0.5),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Displays the textual label for the current rating ("Não avaliado" when
/// null), following the official scale.
class TeamProfessionalRatingLabel extends StatelessWidget {
  const TeamProfessionalRatingLabel({super.key, required this.rating});

  final int? rating;

  @override
  Widget build(BuildContext context) {
    final label = rating == null ? 'Não avaliado' : professionalRatingLabels[rating];
    return Text(
      label ?? 'Não avaliado',
      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: rating == null
                ? AppColors.secondaryText
                : AppColors.warning,
            fontWeight: FontWeight.w600,
          ),
    );
  }
}
