import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../utils/client_count_formatter.dart';

/// Pagination bar used by the clients list, mirroring the approved reference:
/// the "Mostrando X–Y de Z clientes" counter on the left and the navigation
/// controls on the right.
class ClientsPaginationBar extends StatelessWidget {
  const ClientsPaginationBar({
    super.key,
    required this.page,
    required this.pageSize,
    required this.totalItems,
    required this.totalPages,
    required this.onPrevious,
    required this.onNext,
  });

  final int page;
  final int pageSize;
  final int totalItems;
  final int totalPages;
  final VoidCallback onPrevious;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    if (totalItems == 0) {
      return const SizedBox.shrink();
    }

    final start = (page * pageSize) + 1;
    final end = ((page + 1) * pageSize).clamp(1, totalItems);
    final counter =
        'Mostrando $start–$end de ${ClientCountFormatter.format(totalItems)} clientes';

    // Em telas de iPhone a linha única (contador + anterior + "1 de N" +
    // próxima) fica apertada demais: o contador encosta nos controles. O
    // contador desce para a própria linha e os controles ficam à direita.
    return LayoutBuilder(
      builder: (context, constraints) {
        final counterText = Text(
          counter,
          style: AppTextStyles.bodyMedium.copyWith(fontSize: 13),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        );
        final controls = Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              key: const Key('client_pagination_previous'),
              onPressed: page > 0 ? onPrevious : null,
              icon: const Icon(Icons.chevron_left),
              color: AppColors.primary,
              disabledColor: AppColors.border,
              tooltip: 'Página anterior',
            ),
            Text(
              '${page + 1} de $totalPages',
              style: AppTextStyles.bodyMedium.copyWith(fontSize: 13),
            ),
            IconButton(
              key: const Key('client_pagination_next'),
              onPressed: page + 1 < totalPages ? onNext : null,
              icon: const Icon(Icons.chevron_right),
              color: AppColors.primary,
              disabledColor: AppColors.border,
              tooltip: 'Próxima página',
            ),
          ],
        );

        if (constraints.maxWidth < 460) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: counterText,
              ),
              Align(alignment: Alignment.centerRight, child: controls),
            ],
          );
        }

        return Row(
          children: [
            Expanded(child: counterText),
            ...controls.children,
          ],
        );
      },
    );
  }
}
