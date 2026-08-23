import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../domain/play_ai_disclosure_consent/play_ai_disclosure_consent.dart';
import '../../domain/play_local_photo/play_local_photo.dart';
import '../../domain/play_local_speech/play_local_speech.dart';
import '../../domain/play_quote_summary/play_quote_summary.dart';
import '../../services/assistant_capabilities.dart';
import '../../services/play_local_photo_ingest_service.dart';
import 'play_widgets.dart';

/// Public PLAY entry page hosted by [AppShell] at `/assistant`.
///
/// FEATURE-003 — wires [PlayWorkspacePanel] with [AssistantCapabilities.localPlayUi]
/// without depending on the parallel AssistantShell (INT-023) experience.
///
/// Ports are injected by the app composition root (router); this page never
/// imports `app/providers` or `features/quotes`.
class PlayPage extends StatelessWidget {
  const PlayPage({
    super.key,
    this.capabilities,
    this.quoteSummaryPort,
    this.aiConsentDestination,
    this.photoPicker,
    this.photoStore,
    this.photoIngest,
    this.photoIdGenerator,
    this.speechPort,
  });

  /// Override for tests; production uses [AssistantCapabilities.localPlayUi].
  final AssistantCapabilities? capabilities;

  /// Optional ERP quote-summary port (production injects via router).
  final PlayQuoteSummaryPort? quoteSummaryPort;

  /// Optional AI consent destination (production injects localMock via router).
  final PlayAiConsentDestination? aiConsentDestination;

  final PlayLocalPhotoPickerPort? photoPicker;
  final PlayLocalPhotoStorePort? photoStore;
  final PlayLocalPhotoIngestService? photoIngest;
  final PlayLocalPhotoIdGenerator? photoIdGenerator;
  final PlayLocalSpeechPort? speechPort;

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
            Text('DJ PRO AI', style: AppTextStyles.titleMedium),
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
        aiConsentDestination: aiConsentDestination,
        photoPicker: photoPicker,
        photoStore: photoStore,
        photoIngest: photoIngest,
        photoIdGenerator: photoIdGenerator,
        speechPort: speechPort,
      ),
    );
  }
}
