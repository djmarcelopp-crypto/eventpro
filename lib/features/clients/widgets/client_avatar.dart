import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../models/client.dart';
import '../utils/client_initials_extractor.dart';

/// Circular avatar with the client's initials, gold ring and surface fill.
class ClientAvatar extends StatelessWidget {
  const ClientAvatar({
    super.key,
    required this.client,
    this.radius = 22,
  });

  final Client client;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: radius * 2,
      height: radius * 2,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.surfaceVariant,
        border: Border.all(
          color: AppColors.primary.withValues(alpha: 0.45),
          width: 1.2,
        ),
      ),
      alignment: Alignment.center,
      child: Text(
        ClientInitialsExtractor.from(client),
        style: TextStyle(
          color: AppColors.primary,
          fontWeight: FontWeight.w700,
          fontSize: radius * 0.62,
          letterSpacing: 0.4,
        ),
      ),
    );
  }
}
