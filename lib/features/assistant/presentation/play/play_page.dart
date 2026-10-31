import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../app/router/app_router.dart';
import '../../domain/play_ai_disclosure_consent/play_ai_disclosure_consent.dart';
import '../../domain/play_agenda_tools/play_agenda_tools.dart';
import '../../domain/play_agenda_actions/play_agenda_actions.dart';
import '../../domain/play_module_query/play_module_query.dart';
import '../../domain/play_generated_image/play_generated_image_inbox.dart';
import '../../domain/play_generated_image/play_generated_image_saver.dart';
import '../../domain/play_local_photo/play_local_photo.dart';
import '../../domain/play_local_speech/play_local_speech.dart';
import '../../domain/play_voice_output/play_voice_output.dart';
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
    this.voiceOutput,
    this.generatedImageInbox,
    this.generatedImageSaver,
    this.userName,
    this.now,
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

  /// Voz de resposta (TTS). Null = DJ PRO AI só responde por escrito.
  final PlayVoiceOutput? voiceOutput;

  /// IMG-1 — canal de turno por onde a imagem gerada pelo `generate_image`
  /// chega à mensagem certa do chat. Deve ser a **mesma instância** entregue ao
  /// handler no composition root; null apenas desliga a exibição.
  final PlayGeneratedImageInbox? generatedImageInbox;

  /// IMG-1 — gravação em disco da imagem gerada ("Salvar imagem"). Null esconde
  /// o botão, mantendo a bolha apenas visual.
  final PlayGeneratedImageSaver? generatedImageSaver;

  /// Nome já cadastrado (representante legal ou nome fantasia) usado apenas na
  /// saudação curta da abertura. Null mantém a saudação sem nome.
  final String? userName;

  /// Relógio da saudação de abertura. Null segue o aparelho; um instante fixo
  /// serve às capturas de evidência, que precisam ser determinísticas.
  final DateTime? now;

  @override
  State<PlayPage> createState() => _PlayPageState();
}

class _PlayPageState extends State<PlayPage> {
  /// Fundo do DJ PRO AI: PRETO contínuo, do topo ao compositor.
  ///
  /// O `AppColors.background` do app é grafite (`#121212`) e o `surface` é um
  /// cinza mais claro — juntos eles desenhavam a faixa cinza de cabeçalho que
  /// a referência aprovada não tem. Aqui a tela é preta de ponta a ponta e o
  /// cabeçalho é a própria tela (sem barra), para o robô e a conversa
  /// flutuarem no mesmo plano.
  static const Color _djProBlack = Color(0xFF000000);

  /// Preferência de fala do DJ PRO AI nesta sessão. O cabeçalho liga/desliga e
  /// o painel da conversa aplica no controller — uma única fonte de verdade.
  final ValueNotifier<bool> _voiceReplies = ValueNotifier<bool>(true);

  /// `true` quando a conversa saiu da abertura. O controle de voz só aparece
  /// aí: a abertura fica idêntica à referência oficial.
  bool _conversationActive = false;

  @override
  void dispose() {
    _voiceReplies.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final caps = widget.capabilities ?? AssistantCapabilities.localPlayUi();

    return Scaffold(
      backgroundColor: _djProBlack,
      // CABEÇALHO DA REFERÊNCIA APROVADA: voltar, identidade "DJ PRO AI" e o
      // estado "Online". Sem faixa de cor (a barra é transparente) e SEM o
      // lockup OPPER PRO — a marca não é um elemento solto no topo da tela.
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        elevation: 0,
        toolbarHeight: _DjProHeader.height,
        leadingWidth: 0,
        leading: null,
        titleSpacing: 0,
        title: _DjProHeader(
          voiceReplies: _voiceReplies,
          showVoiceToggle:
              _conversationActive && (widget.voiceOutput?.isSupported ?? false),
        ),
        automaticallyImplyLeading: false,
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
        voiceOutput: widget.voiceOutput,
        voiceReplies: _voiceReplies,
        generatedImageInbox: widget.generatedImageInbox,
        generatedImageSaver: widget.generatedImageSaver,
        userName: widget.userName,
        now: widget.now,
        onActiveConversationChanged: (active) {
          if (_conversationActive == active) return;
          setState(() => _conversationActive = active);
        },
      ),
    );
  }
}

/// Faixa de topo do DJ PRO AI — a referência oficial, sem marca solta.
///
/// Três elementos, um só plano preto:
///   • VOLTAR — círculo de aro dourado à esquerda;
///   • "DJ PRO AI" — nome do assistente logo ao lado, em branco;
///   • ONLINE — ponto verde + "Online" alinhados à direita, na MESMA linha.
///
/// O lockup OPPER PRO que existia no centro saiu: a marca da empresa já está
/// na abertura do app e na Home, e aqui ela só empurrava o robô para baixo.
class _DjProHeader extends StatelessWidget {
  const _DjProHeader({
    required this.voiceReplies,
    required this.showVoiceToggle,
  });

  /// Preferência de voz compartilhada com o painel da conversa.
  final ValueNotifier<bool> voiceReplies;

  /// `false` em plataforma sem sintetizador: o controle não aparece.
  ///
  /// Na abertura o controle fica oculto de propósito — a referência oficial
  /// mostra só "DJ PRO AI" e "Online". Ele entra quando a conversa começa,
  /// que é quando silenciar faz sentido.
  final bool showVoiceToggle;

  /// Altura da faixa, a mesma da referência anterior — o que muda é o
  /// conteúdo, não o espaço reservado.
  static const double height = 64;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 26),
        child: Row(
          children: [
            const _DjProBackButton(),
            const SizedBox(width: 14),
            Text(
              'DJ PRO AI',
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 17,
                fontWeight: FontWeight.w600,
                letterSpacing: -0.2,
                height: 1.1,
                color: AppColors.white,
              ),
            ),
            const Spacer(),
            if (showVoiceToggle) ...[
              _DjProVoiceToggle(voiceReplies: voiceReplies),
              const SizedBox(width: 10),
            ],
            const DjProOnlineIndicator(),
          ],
        ),
      ),
    );
  }
}

/// Alto-falante do cabeçalho — o DJ PRO AI fala a resposta e o dono decide se
/// quer ouvir.
///
/// Discreto de propósito: mesmo disco escuro com aro do botão de voltar, ouro
/// só no glifo ativo. Silenciado fica cinza e sem aro, para não competir com a
/// conversa. A preferência vale para a sessão — nada é gravado no aparelho.
class _DjProVoiceToggle extends StatelessWidget {
  const _DjProVoiceToggle({required this.voiceReplies});

  final ValueNotifier<bool> voiceReplies;

  static const double _size = 38;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: voiceReplies,
      builder: (context, enabled, _) {
        return Semantics(
          button: true,
          toggled: enabled,
          label: enabled ? 'Silenciar respostas do DJ PRO AI' : 'Ouvir respostas do DJ PRO AI',
          child: Tooltip(
            message: enabled ? 'Silenciar voz' : 'Ouvir respostas',
            child: InkResponse(
              key: const Key('dj_pro_voice_toggle'),
              onTap: () => voiceReplies.value = !enabled,
              radius: _size / 2 + 3,
              child: Container(
                width: _size,
                height: _size,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.04),
                  border: Border.all(
                    color: enabled
                        ? AppColors.primary.withValues(alpha: 0.45)
                        : Colors.white.withValues(alpha: 0.10),
                    width: 1,
                  ),
                ),
                child: Icon(
                  enabled ? Icons.volume_up_rounded : Icons.volume_off_rounded,
                  size: 18,
                  color: enabled
                      ? AppColors.primary
                      : AppColors.secondaryText.withValues(alpha: 0.65),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Voltar: círculo de aro dourado com chevron fino, como na referência.
///
/// A navegação é a MESMA que já existia (`AppPageLeading`): volta na pilha
/// quando há pilha e, sem pilha, leva ao Painel — o DJ PRO AI é rota de topo.
class _DjProBackButton extends StatelessWidget {
  const _DjProBackButton();

  static const double _size = 38;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Voltar',
      child: Tooltip(
        message: 'Voltar',
        child: InkResponse(
          key: const Key('dj_pro_header_back'),
          onTap: () {
            final router = GoRouter.maybeOf(context);
            if (router != null && context.canPop()) {
              context.pop();
              return;
            }
            if (router != null) {
              context.go(AppRoutes.dashboard);
            }
          },
          radius: _size / 2 + 3,
          child: Padding(
            padding: const EdgeInsets.all(3),
            child: Container(
              width: _size,
              height: _size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.black.withValues(alpha: 0.35),
                border: Border.all(
                  color: AppColors.primary.withValues(alpha: 0.62),
                ),
              ),
              child: Icon(
                Icons.arrow_back_ios_new_rounded,
                size: 15,
                color: AppColors.white.withValues(alpha: 0.92),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
