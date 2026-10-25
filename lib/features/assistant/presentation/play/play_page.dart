import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_page_header.dart';
import '../../domain/play_ai_disclosure_consent/play_ai_disclosure_consent.dart';
import '../../domain/play_agenda_tools/play_agenda_tools.dart';
import '../../domain/play_agenda_actions/play_agenda_actions.dart';
import '../../domain/play_module_query/play_module_query.dart';
import '../../domain/play_generated_image/play_generated_image_inbox.dart';
import '../../domain/play_generated_image/play_generated_image_saver.dart';
import '../../domain/play_local_photo/play_local_photo.dart';
import '../../domain/play_local_speech/play_local_speech.dart';
import '../../domain/play_quote_summary/play_quote_summary.dart';
import '../../domain/play_revenue_forecast/play_revenue_forecast.dart';
import '../../services/assistant_capabilities.dart';
import '../../services/agent_core/agent_core_gateway.dart';
import '../../services/play_local_photo_ingest_service.dart';
import '../../services/play_model_orchestrator.dart';
import 'play_widgets.dart';

/// Public PLAY entry page hosted by [AppShell] at `/assistant`.
///
/// FEATURE-003 — wires [PlayWorkspacePanel] with [AssistantCapabilities.localPlayUi]
/// without depending on the parallel AssistantShell (INT-023) experience.
///
/// C5.6 — the approved initial screen keeps its AppBar exactly as homologated
/// (title + subtitle). Once the conversation starts, the AppBar becomes a
/// minimal header (only "DJ PRO AI") so the chat gets the whole vertical
/// space, mimicking a premium ChatGPT-like conversation.
///
/// Ports are injected by the app composition root (router); this page never
/// imports `app/providers` or `features/quotes`.
class PlayPage extends StatefulWidget {
  const PlayPage({
    super.key,
    this.capabilities,
    this.quoteSummaryPort,
    this.revenueForecastPort,
    this.moduleQueryPort,
    this.agendaTools,
    this.agendaActions,
    this.agentCore,
    this.aiConsentDestination,
    this.modelOrchestrator,
    this.photoPicker,
    this.photoStore,
    this.photoIngest,
    this.photoIdGenerator,
    this.speechPort,
    this.generatedImageInbox,
    this.generatedImageSaver,
  });

  /// Override for tests; production uses [AssistantCapabilities.localPlayUi].
  final AssistantCapabilities? capabilities;

  /// Optional ERP quote-summary port (production injects via router).
  final PlayQuoteSummaryPort? quoteSummaryPort;

  /// CP-6 — optional "faturamento previsto" port (production injects via
  /// router). Read-only: sums signed contracts by event date.
  final PlayRevenueForecastPort? revenueForecastPort;

  /// Optional C2 multi-module query port (production injects via router).
  final PlayModuleQueryPort? moduleQueryPort;
  final PlayAgendaToolPort? agendaTools;

  /// CAMADA 2 — optional Agenda mutation port (production injects via router).
  final PlayAgendaActionPort? agendaActions;

  /// FASE 1 — optional Agent Core bridge (production injects via router).
  final AgentCoreConversation? agentCore;

  /// Optional AI consent destination (production injects localMock via router).
  final PlayAiConsentDestination? aiConsentDestination;

  /// Optional C5.3/C5.4 AI Orchestrator (production injects via router).
  final PlayModelOrchestrator? modelOrchestrator;

  final PlayLocalPhotoPickerPort? photoPicker;
  final PlayLocalPhotoStorePort? photoStore;
  final PlayLocalPhotoIngestService? photoIngest;
  final PlayLocalPhotoIdGenerator? photoIdGenerator;
  final PlayLocalSpeechPort? speechPort;

  /// IMG-1 — canal de turno por onde a imagem gerada pelo `generate_image`
  /// chega à mensagem certa do chat. Deve ser a **mesma instância** entregue ao
  /// handler no composition root; null apenas desliga a exibição.
  final PlayGeneratedImageInbox? generatedImageInbox;

  /// IMG-1 — gravação em disco da imagem gerada ("Salvar imagem"). Null esconde
  /// o botão, mantendo a bolha apenas visual.
  final PlayGeneratedImageSaver? generatedImageSaver;

  @override
  State<PlayPage> createState() => _PlayPageState();
}

class _PlayPageState extends State<PlayPage> {
  /// True once the user starts the conversation (first message or voice
  /// capture). Drives the minimal header; cleared back to the approved
  /// initial state when the conversation is cleared.
  bool _conversationActive = false;

  void _onActiveConversationChanged(bool active) {
    if (active == _conversationActive) return;
    setState(() => _conversationActive = active);
  }

  @override
  Widget build(BuildContext context) {
    final caps = widget.capabilities ?? AssistantCapabilities.localPlayUi();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        // Sem este controle o DJ PRO AI ficava sem saída no celular: é uma
        // rota de topo (sem pilha para voltar) e o AppBar não tinha `leading`,
        // então o usuário precisava fechar o app para sair da tela.
        leading: const AppPageLeading(),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('DJ PRO AI', style: AppTextStyles.titleMedium),
            // C5.6 — the subtitle stays exactly as approved on the initial
            // screen and is dropped only while a conversation is active,
            // freeing vertical space for the chat.
            if (!_conversationActive)
              Text(
                'Inteligência integrada à OPPER PRO',
                style: AppTextStyles.caption.copyWith(
                  color: AppColors.secondaryText,
                ),
              ),
          ],
        ),
      ),
      body: PlayWorkspacePanel(
        capabilities: caps,
        quoteSummaryPort: widget.quoteSummaryPort,
        revenueForecastPort: widget.revenueForecastPort,
        moduleQueryPort: widget.moduleQueryPort,
        agendaTools: widget.agendaTools,
        agendaActions: widget.agendaActions,
        agentCore: widget.agentCore,
        aiConsentDestination: widget.aiConsentDestination,
        modelOrchestrator: widget.modelOrchestrator,
        photoPicker: widget.photoPicker,
        photoStore: widget.photoStore,
        photoIngest: widget.photoIngest,
        photoIdGenerator: widget.photoIdGenerator,
        speechPort: widget.speechPort,
        generatedImageInbox: widget.generatedImageInbox,
        generatedImageSaver: widget.generatedImageSaver,
        onActiveConversationChanged: _onActiveConversationChanged,
      ),
    );
  }
}
