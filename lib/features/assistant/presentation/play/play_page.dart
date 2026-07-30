import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../domain/play_quote_summary/play_quote_summary.dart';
import '../../services/assistant_capabilities.dart';
import 'play_widgets.dart';

/// Public PLAY entry page hosted by [AppShell] at `/assistant`.
///
/// FEATURE-003 — wires [PlayWorkspacePanel] with [AssistantCapabilities.localPlayUi]
/// without depending on the parallel AssistantShell (INT-023) experience.
///
/// [quoteSummaryPort] is injected by the app composition root (router); this
/// page never imports `app/providers` or `features/quotes`.
class PlayPage extends StatelessWidget {
  const PlayPage({
    super.key,
    this.capabilities,
    this.quoteSummaryPort,
  });

  /// Override for tests; production uses [AssistantCapabilities.localPlayUi].
  final AssistantCapabilities? capabilities;

  /// Optional ERP quote-summary port (production injects via router).
  final PlayQuoteSummaryPort? quoteSummaryPort;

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
      body: PlayWorkspacePanel(
        capabilities: caps,
        quoteSummaryPort: quoteSummaryPort,
      ),
    );
  }
}
