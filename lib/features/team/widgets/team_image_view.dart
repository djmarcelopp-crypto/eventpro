import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../providers/team_image_services_provider.dart';

/// Computes the initials for a person's name ("Carlos Demo" -> "CD").
String teamMemberInitials(String name) {
  final parts = name
      .trim()
      .split(RegExp(r'\s+'))
      .where((part) => part.isNotEmpty)
      .toList(growable: false);
  if (parts.isEmpty) {
    return '?';
  }
  if (parts.length == 1) {
    return parts.first[0].toUpperCase();
  }
  return (parts.first[0] + parts.last[0]).toUpperCase();
}

/// Displays a team member photo (committed or staged reference) with a premium
/// initials avatar fallback when there is no photo or the reference is missing.
class TeamMemberPhotoView extends ConsumerStatefulWidget {
  const TeamMemberPhotoView({
    super.key,
    required this.name,
    this.photoReference,
    this.width,
    this.height = 280,
    this.borderRadius = 16,
    this.showAddPhotoAction = false,
    this.onAddPhoto,
  });

  final String name;
  final String? photoReference;
  final double? width;
  final double height;
  final double borderRadius;
  final bool showAddPhotoAction;
  final VoidCallback? onAddPhoto;

  @override
  ConsumerState<TeamMemberPhotoView> createState() =>
      _TeamMemberPhotoViewState();
}

class _TeamMemberPhotoViewState extends ConsumerState<TeamMemberPhotoView> {
  Uint8List? _bytes;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _loadImage();
  }

  @override
  void didUpdateWidget(covariant TeamMemberPhotoView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.photoReference != widget.photoReference) {
      _loadImage();
    }
  }

  Future<void> _loadImage() async {
    final reference = widget.photoReference;
    if (reference == null) {
      if (mounted) {
        setState(() {
          _bytes = null;
          _failed = false;
        });
      }
      return;
    }

    final cache = ref.read(teamImageMemoryCacheProvider);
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

    final storage = ref.read(teamImageStorageProvider);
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

    if (widget.photoReference == null || _failed || _bytes == null) {
      return _InitialsAvatar(
        name: widget.name,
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
          return _InitialsAvatar(
            name: widget.name,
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

/// Premium initials avatar: gradient tile with the person's initials and an
/// optional discreet "Adicionar foto" affordance for the detail screen hero.
class _InitialsAvatar extends StatelessWidget {
  const _InitialsAvatar({
    required this.name,
    required this.width,
    required this.height,
    required this.borderRadius,
    this.showAddPhotoAction = false,
    this.onAddPhoto,
  });

  final String name;
  final double width;
  final double height;
  final double borderRadius;
  final bool showAddPhotoAction;
  final VoidCallback? onAddPhoto;

  @override
  Widget build(BuildContext context) {
    final initials = teamMemberInitials(name);
    return Container(
      key: const Key('team_member_image_placeholder'),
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
          Container(
            width: 88,
            height: 88,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  AppColors.primary.withValues(alpha: 0.85),
                  AppColors.primary.withValues(alpha: 0.45),
                ],
              ),
              borderRadius: BorderRadius.circular(26),
            ),
            child: Text(
              initials,
              style: AppTextStyles.headlineMedium.copyWith(
                fontSize: 32,
                color: AppColors.background,
                fontWeight: FontWeight.w800,
                letterSpacing: 1,
              ),
            ),
          ),
          if (showAddPhotoAction) ...[
            const SizedBox(height: 12),
            TextButton.icon(
              key: const Key('team_add_photo_button'),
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
