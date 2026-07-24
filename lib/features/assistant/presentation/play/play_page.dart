import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../services/assistant_capabilities.dart';
import 'play_widgets.dart';

/// Public PLAY entry page hosted by [AppShell] at `/assistant`.
///
/// FEATURE-003 — wires [PlayWorkspacePanel] with [AssistantCapabilities.localPlayUi]
/// without depending on the parallel AssistantShell (INT-023) experience.
class PlayPage extends StatelessWidget {
  const PlayPage({super.key, this.capabilities});

  /// Override for tests; production uses [AssistantCapabilities.localPlayUi].
  final AssistantCapabilities? capabilities;

  @override
  Widget build(BuildContext context) {
    final caps = capabilities ?? AssistantCapabilities.localPlayUi();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('PLAY', style: AppTextStyles.titleMedium),
            Text(
              'Assistente inteligente do EventPRO',
              style: AppTextStyles.caption.copyWith(
                color: AppColors.secondaryText,
              ),
            ),
          ],
        ),
      ),
      body: PlayWorkspacePanel(capabilities: caps),
    );
  }
}
