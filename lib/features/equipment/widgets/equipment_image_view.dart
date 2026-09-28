import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../providers/equipment_image_services_provider.dart';

/// Displays an equipment photo (committed or staged reference) with a premium
/// fallback placeholder when there is no photo or the reference is missing.
class EquipmentImageView extends ConsumerStatefulWidget {
  const EquipmentImageView({
    super.key,
    this.imageReference,
    this.width,
    this.height = 280,
    this.borderRadius = 16,
    this.showAddPhotoAction = false,
    this.onAddPhoto,
  });

  final String? imageReference;
  final double? width;
  final double height;
  final double borderRadius;
  final bool showAddPhotoAction;
  final VoidCallback? onAddPhoto;

  @override
  ConsumerState<EquipmentImageView> createState() => _EquipmentImageViewState();
}

class _EquipmentImageViewState extends ConsumerState<EquipmentImageView> {
  Uint8List? _bytes;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _loadImage();
  }

  @override
  void didUpdateWidget(covariant EquipmentImageView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.imageReference != widget.imageReference) {
      _loadImage();
    }
  }

  Future<void> _loadImage() async {
    final reference = widget.imageReference;
    if (reference == null) {
      if (mounted) {
        setState(() {
          _bytes = null;
          _failed = false;
        });
      }
      return;
    }

    final cache = ref.read(equipmentImageMemoryCacheProvider);
    final cached = cache.get(reference);
    if (cached != null) {
      if (mounted) {
        setState(() {
          _bytes = cached;
          _failed = false;
        });
      }
      return;
    }

    if (mounted) {
      setState(() {
        _failed = false;
        _bytes = null;
      });
    }

    final storage = ref.read(equipmentImageStorageProvider);
    if (!await storage.exists(reference)) {
      if (mounted) {
        setState(() {
          _failed = true;
          _bytes = null;
        });
      }
      return;
    }

    final bytes = await storage.readBytes(reference);
    if (!mounted) {
      return;
    }

    setState(() {
      _bytes = bytes;
      _failed = bytes == null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final width = widget.width ?? double.infinity;

    if (widget.imageReference == null || _failed || _bytes == null) {
      return _Placeholder(
        width: width,
        height: widget.height,
        borderRadius: widget.borderRadius,
        showAddPhotoAction: widget.showAddPhotoAction,
        onAddPhoto: widget.onAddPhoto,
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(widget.borderRadius),
      child: Image.memory(
        _bytes!,
        width: width,
        height: widget.height,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) {
          return _Placeholder(
            width: width,
            height: widget.height,
            borderRadius: widget.borderRadius,
            showAddPhotoAction: widget.showAddPhotoAction,
            onAddPhoto: widget.onAddPhoto,
          );
        },
      ),
    );
  }
}

/// Premium placeholder: equipment glyph on a graphite tile, with an optional
/// discreet "Adicionar foto" affordance for the detail screen hero.
class _Placeholder extends StatelessWidget {
  const _Placeholder({
    required this.width,
    required this.height,
    required this.borderRadius,
    this.showAddPhotoAction = false,
    this.onAddPhoto,
  });

  final double width;
  final double height;
  final double borderRadius;
  final bool showAddPhotoAction;
  final VoidCallback? onAddPhoto;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('equipment_image_placeholder'),
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: AppColors.surfaceVariant,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const AppIcon(
            AppIconGlyph.box,
            size: 44,
            color: AppColors.secondaryText,
          ),
          if (showAddPhotoAction) ...[
            const SizedBox(height: 10),
            TextButton.icon(
              key: const Key('equipment_add_photo_button'),
              onPressed: onAddPhoto,
              icon: const Icon(Icons.add_a_photo_outlined, size: 16),
              label: const Text('Adicionar foto'),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.primary,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
