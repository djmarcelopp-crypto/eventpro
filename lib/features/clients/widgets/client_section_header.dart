import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';

/// Section title used by the clients list (ÚLTIMOS CADASTRADOS, etc.).
class ClientSectionHeader extends StatelessWidget {
  const ClientSectionHeader({super.key, required this.title, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 4,
          height: 16,
          decoration: BoxDecoration(
            color: AppColors.primary,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: FittedBox(
            // Uma linha sempre. Se a largura útil encolher (iPhone com o
            // atalho "Ver todos" ao lado), a fonte reduz o mínimo necessário
            // em vez de quebrar letra por letra ou cortar o título.
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              title.toUpperCase(),
              maxLines: 1,
              softWrap: false,
              style: AppTextStyles.titleSmall.copyWith(
                color: AppColors.primary,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.4,
              ),
            ),
          ),
        ),
        ?trailing,
      ],
    );
  }
}
