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
  @override
  Widget build(BuildContext context) {
    final caps = widget.capabilities ?? AssistantCapabilities.localPlayUi();

    return Scaffold(
      backgroundColor: AppColors.background,
      // CABEÇALHO DA REFERÊNCIA OFICIAL
      // (`DJ PRO AI_ Assistente Dourado Futurista-2`): voltar circular à
      // esquerda, lockup metálico OPPER PRO no centro e a identificação
      // "DJ PRO AI · Online" empilhada à direita. Nada é inventado: a navegação
      // é a mesma de antes e a marca é o arquivo oficial.
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        toolbarHeight: _DjProHeader.height,
        // O `Stack` do título desenha o voltar, a marca e a identificação nas
        // posições da referência; por isso o AppBar não reserva `leading` nem
        // `actions` (eles deslocariam o centro da marca).
        leadingWidth: 0,
        leading: null,
        titleSpacing: 0,
        title: const _DjProHeader(),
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
        generatedImageInbox: widget.generatedImageInbox,
        generatedImageSaver: widget.generatedImageSaver,
        userName: widget.userName,
        now: widget.now,
      ),
    );
  }
}

/// Faixa de topo do DJ PRO AI — reprodução da referência oficial
/// `DJ PRO AI_ Assistente Dourado Futurista-2`.
///
/// Três âncoras, medidas na referência (tela de 576 de largura):
///   • VOLTAR — círculo de aro dourado à esquerda, chevron fino;
///   • MARCA — o lockup metálico oficial no centro geométrico da faixa;
///   • IDENTIFICAÇÃO — "DJ PRO AI / Online" empilhado à direita, com o ponto
///     verde de presença.
///
/// Nada aqui é desenho novo: a marca é o arquivo original e as duas palavras da
/// direita já existiam na tela (`DjProOnlineIndicator`).
class _DjProHeader extends StatelessWidget {
  const _DjProHeader();

  /// Altura da faixa. Na referência o círculo do voltar (44 numa tela de 576)
  /// fica centrado numa faixa de ~62 — proporção mantida no iPhone.
  static const double height = 64;

  /// Largura da ARTE da marca: 232 de 576 na referência (40,3%).
  static const double _artWidthFactor = 0.403;

  /// Fração do arquivo ocupada pela arte (o PNG traz margem preta).
  static const double _artShare = 1837 / 2172;

  /// Proporção real do arquivo — nunca distorcida.
  static const double _boxAspect = 2172 / 724;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    // A arte em 40,3% da tela; a caixa cresce porque o PNG tem margem preta.
    final artWidth = width * _artWidthFactor;
    final boxWidth = artWidth / _artShare;
    final boxHeight = boxWidth / _boxAspect;

    return SizedBox(
      height: height,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final rowWidth = constraints.maxWidth;
          // Na referência o grupo todo senta um pouco abaixo do centro da
          // faixa; este deslocamento reproduz essa altura sem mexer na barra.
          const contentOffset = 8.0;
          return Stack(
            // A caixa do PNG é mais alta que a faixa (ela carrega margem
            // preta). O transbordo é PINTADO, nunca cortado.
            clipBehavior: Clip.none,
            children: [
              const Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: EdgeInsets.only(left: 16, top: contentOffset),
                  child: _DjProBackButton(),
                ),
              ),
              Positioned(
                left: (rowWidth - boxWidth) / 2,
                top: (height - boxHeight) / 2 + contentOffset,
                width: boxWidth,
                height: boxHeight,
                child: Semantics(
                  header: true,
                  label: 'OPPER PRO — INTELIGÊNCIA PARA EVENTOS',
                  child: Image.asset(
                    'assets/branding/opper_pro/opper_pro_lockup_metal.png',
                    key: const Key('dj_pro_header_logo'),
                    width: boxWidth,
                    height: boxHeight,
                    fit: BoxFit.contain,
                    filterQuality: FilterQuality.high,
                    excludeFromSemantics: true,
                  ),
                ),
              ),
              const Align(
                alignment: Alignment.centerRight,
                child: Padding(
                  padding: EdgeInsets.only(right: 12, top: contentOffset),
                  child: DjProOnlineIndicator(),
                ),
              ),
            ],
          );
        },
      ),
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
