import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import 'equipment_image_view.dart';

/// Form section for the equipment photo: preview + select / replace / remove
/// actions, mirroring the Catalog image form pattern.
class EquipmentImageFormSection extends StatelessWidget {
  const EquipmentImageFormSection({
    super.key,
    required this.previewReference,
    required this.onSelectPhoto,
    required this.onReplacePhoto,
    required this.onRemovePhoto,
    this.isBusy = false,
  });

  final String? previewReference;
  final VoidCallback onSelectPhoto;
  final VoidCallback onReplacePhoto;
  final VoidCallback onRemovePhoto;
  final bool isBusy;

  bool get _hasPreview => previewReference != null;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: EquipmentImageView(
            key: ValueKey('equipment_form_image_$previewReference'),
            imageReference: previewReference,
            width: 200,
            height: 150,
            borderRadius: 12,
          ),
        ),
        const SizedBox(height: 12),
        if (!_hasPreview)
          OutlinedButton.icon(
            key: const Key('equipment_select_photo_button'),
            onPressed: isBusy ? null : onSelectPhoto,
            icon: const Icon(Icons.photo_outlined),
            label: const Text('Selecionar foto'),
          )
        else ...[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                key: const Key('equipment_replace_photo_button'),
                onPressed: isBusy ? null : onReplacePhoto,
                icon: const Icon(Icons.swap_horiz),
                label: const Text('Trocar foto'),
              ),
              OutlinedButton.icon(
                key: const Key('equipment_remove_photo_button'),
                onPressed: isBusy ? null : onRemovePhoto,
                icon: const Icon(Icons.delete_outline),
                label: const Text('Remover foto'),
              ),
            ],
          ),
        ],
        const SizedBox(height: 4),
        Text(
          'Formatos aceitos: JPG e PNG. Tamanho máximo: 10 MB.',
          style: AppTextStyles.caption.copyWith(
            color: AppColors.secondaryText,
          ),
        ),
      ],
    );
  }
}
