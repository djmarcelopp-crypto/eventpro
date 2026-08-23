import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb, visibleForTesting;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../agendapro_tokens.dart';
import '../models/agenda_availability_response.dart';
import '../models/agenda_occupancy.dart';
import '../providers/agenda_block_clock_provider.dart';
import '../providers/agenda_quick_notes_provider.dart';
import '../utils/agenda_availability_assistant_service.dart';
import '../utils/agenda_availability_request_parser.dart';

/// PLAY 024 v1.1 §2 — estados de interação da IA da Agenda. O DJ PRO AI
/// (modelo 3D oficial `DJ PRO AI 3D.png`) indica o estado corrente com
/// micro-animações de ambiente ([_DjAmbientPainter]) ao redor da imagem.
enum AgendaAssistantUiState { idle, listening, processing, responding, error }

const Color _djGold = Color(0xFFD4AF37);
const Color _djGreen = Color(0xFF34C759);

/// "DJ PRO AI" — camada VISUAL premium do card de consulta da Agenda
/// Inteligente (PLAY 021 / BLOCO 4), referência oficial `DJ PRO AI 3D.png`.
///
/// **Somente a apresentação muda**: a lógica de consulta (parser/assistant),
/// o estado e o fluxo permanecem exatamente como antes — a Agenda Inteligente
/// não é removida nem alterada.
///
/// Layout reproduzido:
/// - Avatar DJ PRO AI — IMAGEM 3D ORIGINAL (referência `DJ PRO AI 3D.png`),
///   extraída para `assets/agenda/dj_pro_ai.png`, com micro-animações ao REDOR
///   (glow, ondas, partículas, VU) — nunca redesenhada por CustomPainter.
/// - Label "DJ PRO AI" (tracking aberto).
/// - Saudação "Bom dia, Marcelo." em destaque.
/// - Input quiet premium ("Pergunte sobre sua agenda..."): altura baixa,
///   borda extremamente discreta, fundo levemente distinto, ícone de enviar
///   minimalista.
/// - Muito respiro e silêncio visual.
class AgendaAvailabilityQueryCard extends ConsumerStatefulWidget {
  const AgendaAvailabilityQueryCard({
    super.key,
    required this.occupancies,
    this.dayKey,
  });

  final List<AgendaOccupancy> occupancies;

  /// PLAY 024 §5 — dia civil ISO `YYYY-MM-DD` do dia em foco (selecionado),
  /// usado como destino de NOTAS RÁPIDAS criadas pela IA sem compromisso
  /// explícito.
  final String? dayKey;

  @override
  ConsumerState<AgendaAvailabilityQueryCard> createState() =>
      _AgendaAvailabilityQueryCardState();
}

class _AgendaAvailabilityQueryCardState
    extends ConsumerState<AgendaAvailabilityQueryCard>
    with TickerProviderStateMixin {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();

  /// DJ PRO AI — avatar oficial 3D (SOMENTE A CABEÇA extraída da referência
  /// `DJ PRO AI 3D.png`, recortada para `assets/agenda/dj_pro_ai.png`,
  /// proporção ~1:1). O personagem (cabeça + headphones + colar) é exibido
  /// inteiro e centralizado com `BoxFit.contain` — nunca esticado nem
  /// cortado. O canvas é maior que a imagem para dar espaço às ondas/glow/
  /// partículas ao redor; o [CustomPaint] anima apenas o entorno.
  ///
  /// PRESENÇA — tamanho aumentado (~1,5×) para o personagem ter presença
  /// física real no card, com respiro ao redor (o canvas continua maior que a
  /// imagem em todos os lados).
  static const double _avatarCanvasWidth = 360;
  static const double _avatarCanvasHeight = 225;
  static const double _avatarImageWidth = 150;
  static const double _avatarImageHeight = 150;

  // PLAY 024 v1.1 §2 — voz: reconhecedor nativo (macOS já configurado com
  // audio-input entitlement + NSSpeechRecognitionUsageDescription).
  final SpeechToText _speech = SpeechToText();
  bool _speechInitialized = false;
  AgendaAssistantUiState _uiState = AgendaAssistantUiState.idle;
  bool _greetingHidden = false;

  // Respiro do avatar DJ: finito na entrada (~2.6s) e reacendido no hover —
  // vivo mas quieto. É a assinatura visual (referência DJ PRO AI 3D).
  late final AnimationController _breathController;

  // Loop de ESTADO: animação contínua SOMENTE em estados transitórios
  // (listening/processing/responding). No repouso fica parado — nunca mantém
  // frames infinitos: nem pumpAndSettle dos testes nem consumo de CPU.
  late final AnimationController _stateController;

  // NOTIFICAÇÃO: pulso curto e elegante ao receber nova resposta (finito).
  late final AnimationController _notificationController;

  // Revelação inicial do avatar (fade-in suave, finito).
  late final AnimationController _revealController;

  AgendaAvailabilityResponse? _response;
  bool _isQuerying = false;

  @override
  void initState() {
    super.initState();
    _breathController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3400),
    );
    // PRESENÇA viva porém quieta: uma respiração completa (0→1→0) na
    // entrada; em seguida o avatar se aquieta. Só volta a respirar sob
    // interação (hover/foco). Como a animação é finita e autoterminável, os
    // pumpAndSettle e SnackBars dos testes sempre convergem em ~3.4s.
    _breathController.forward();

    _stateController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    );

    _notificationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );

    _revealController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _revealController.forward();

    // PLAY 024 v1.1 §2 — comportamento similar a ChatGPT: ao focar no campo,
    // a saudação desaparece e o cursor fica pronto para digitação.
    _focusNode.addListener(() {
      final focused = _focusNode.hasFocus;
      if (focused && !_greetingHidden) {
        setState(() => _greetingHidden = true);
      }
    });
  }

  @override
  void dispose() {
    _speech.cancel();
    _revealController.dispose();
    _notificationController.dispose();
    _stateController.dispose();
    _breathController.dispose();
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _onChanged(String _) {
    if (_response != null) {
      setState(() => _response = null);
    }
    // PLAY 024 v1.1 §2 — digitar também esconde a saudação.
    if (!_greetingHidden && _controller.text.trim().isNotEmpty) {
      setState(() => _greetingHidden = true);
    }
  }

  Future<void> _onQuery() async {
    if (_isQuerying) {
      return;
    }

    final phrase = _controller.text.trim();
    if (phrase.isEmpty) {
      return;
    }

    setState(() {
      _isQuerying = true;
      _uiState = AgendaAssistantUiState.processing;
      _greetingHidden = true;
    });
    try {
      // Yields to the event loop so a second, near-simultaneous tap is
      // guarded by `_isQuerying` instead of running a duplicate query —
      // `ask()` itself is synchronous and deterministic (no I/O, no AI).
      await Future<void>.delayed(Duration.zero);

      final assistant = AgendaAvailabilityAssistantService(
        parser: AgendaAvailabilityRequestParser(
          clock: ref.read(agendaBlockClockProvider),
        ),
      );
      final response = assistant.ask(
        phrase: phrase,
        occupancies: widget.occupancies,
      );

      if (!mounted) {
        return;
      }
      setState(() {
        _response = response;
        _uiState = AgendaAssistantUiState.responding;
      });

      // NOTIFICAÇÃO — pulso curto e elegante no avatar ao receber nova
      // resposta. Finito e autoterminável (~900ms).
      _notificationController.forward(from: 0);

      // PLAY 024 §5 — pedido de NOTA RÁPIDA: a IA captura o texto e o
      // persistimos vinculado ao dia em foco (sem formulário). O erro de
      // persistência não derruba a resposta exibida.
      final noteText = response.noteText;
      final dayKey = widget.dayKey;
      if (response.isQuickNote && noteText != null && dayKey != null) {
        await ref
            .read(agendaQuickNotesProvider.notifier)
            .add(dayKey, text: noteText);
      }
    } finally {
      // Retorna ao repouso imediatamente (sem timer pendente) — a janela de
      // "responding" não bloqueia o fluxo nem deixa timers em aberto nos
      // testes.
      if (mounted) {
        setState(() {
          _isQuerying = false;
          _uiState = AgendaAssistantUiState.idle;
        });
      }
    }

    // PLAY 024 §1 — ao enviar: limpar o campo e voltar ao estado inicial,
    // pronto para uma nova pergunta. O hint reaparece automaticamente.
    if (mounted) {
      _controller.clear();
    }
  }

  /// PLAY 024 v1.1 §2 — inicializa o reconhecedor de voz (macOS já possui a
  /// permissão de micro). Chamado sob demanda na primeira ativação.
  Future<void> _ensureSpeechInitialized() async {
    if (_speechInitialized) {
      return;
    }
    try {
      _speechInitialized = await _speech.initialize(
        onStatus: (status) {
          if (!mounted) {
            return;
          }
          if (status == 'listening') {
            setState(() => _uiState = AgendaAssistantUiState.listening);
          } else if (status == 'done') {
            setState(() => _uiState = AgendaAssistantUiState.processing);
          }
        },
        onError: (_) {
          if (!mounted) {
            return;
          }
          // PLAY FINAL §7 — ERRO de captura: estado visual claro, mensagem em
          // pt-BR e opção de tentar novamente (tocar o erro / mic de novo).
          _speechInitialized = false;
          setState(() => _uiState = AgendaAssistantUiState.error);
        },
      );
    } catch (_) {
      _speechInitialized = false;
    }
  }

  void _submitCurrentText() {
    final phrase = _controller.text.trim();
    if (_isQuerying || phrase.isEmpty) {
      Future<void>.delayed(Duration.zero, () {
        if (mounted) {
          setState(() => _uiState = AgendaAssistantUiState.idle);
        }
      });
      return;
    }
    _onQuery();
  }

  @override
  Widget build(BuildContext context) {
    final response = _response;

    // Governa o loop de animação do avatar conforme o estado corrente
    // (contínuo apenas nos estados transitórios).
    _syncStateAnimations();

    return _buildCard(response);
  }

  /// SOMENTE PARA DIAGNÓSTICO VISUAL (testes `.tmp_ref`): força um estado de
  /// animação do avatar para captura de evidência. Não altera a lógica da IA,
  /// voz ou parser — apenas o estado de apresentação.
  @visibleForTesting
  void forceUiStateForDiagnostics(AgendaAssistantUiState state) {
    setState(() => _uiState = state);
  }

  /// SOMENTE PARA DIAGNÓSTICO VISUAL (testes `.tmp_ref`): injeta uma resposta
  /// arbitrária para capturar a área de resposta em evidência (curta/longa).
  /// Não passa pelo parser/assistant — é apenas apresentação.
  @visibleForTesting
  void forceResponseForDiagnostics(
    String message, {
    bool isError = false,
    AgendaAssistantUiState state = AgendaAssistantUiState.idle,
  }) {
    setState(() {
      _response = AgendaAvailabilityResponse(
        kind: isError
            ? AgendaAvailabilityResponseKind.unsupported
            : AgendaAvailabilityResponseKind.success,
        message: message,
      );
      _uiState = state;
      _greetingHidden = true;
    });
    _notificationController.forward(from: 0);
  }

  Widget _buildCard(AgendaAvailabilityResponse? response) {
    // Estado de REPOUSO: painel integrado à superfície, hairline quase
    // invisível, altura compacta, SEM espaço morto. A assinatura é o avatar
    // DJ dourado — "a inteligência está sempre presente e pronta".

    // Estado de REPOUSO: painel integrado à superfície, hairline quase
    // invisível, altura compacta, SEM espaço morto. A assinatura é o avatar
    // DJ dourado — "a inteligência está sempre presente e pronta".
    return Container(
      decoration: BoxDecoration(
        color: Colors.transparent,
        // Borda hairline quase invisível: presente sem parecer caixa/card.
        border: Border.all(
          color: const Color(0xFF2A2A2A).withValues(alpha: 0.55),
          width: 1,
        ),
        borderRadius: BorderRadius.circular(14),
      ),
      padding: const EdgeInsets.symmetric(
        vertical: AgendaProTokens.spaceMd,
        horizontal: AgendaProTokens.spaceLg,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // DJ PRO AI — avatar vivo da assistente (referência DJ PRO AI 3D):
          // imagem original + ambiente animado ao redor (glow, ondas,
          // partículas). Somente a apresentação muda; a IA
          // (parser/voz/fluxo) permanece intacta.
          _buildDjAvatar(),
          // Respiro generoso avatar → título, como na referência `DJ PRO IA`.
          const SizedBox(height: AgendaProTokens.spaceLg - 4),
          // Label "DJ PRO AI" — itálico inclinado com tracking aberto (como na
          // referência `DJ PRO IA.png`): a assistente é um DJ discreto e
          // sofisticado, nunca um widget/chat.
          const Text(
            'DJ PRO AI',
            key: Key('agenda_intelligence_label'),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: AgendaProTokens.primaryAction,
              letterSpacing: 3.2,
              fontStyle: FontStyle.italic,
              height: 1.2,
            ),
          ),
          const SizedBox(height: AgendaProTokens.spaceSm),
          if (!_greetingHidden) ...[
            // PLAY 024 v1.1 §2 — saudação enxuta, conversacional (similar a
            // ChatGPT). Apenas duas linhas; métricas/conflitos/convidativas
            // removidas (já aparecem na própria Agenda).
            const Text(
              'Bom dia, Marcelo.',
              key: Key('agenda_intelligence_greeting'),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w300,
                color: AgendaProTokens.textPrimary,
                letterSpacing: 0.2,
                height: 1.3,
              ),
            ),
            const SizedBox(height: 3),
            const Text(
              'Sua agenda está pronta.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w300,
                color: AgendaProTokens.textSecondary,
                letterSpacing: 0.2,
                height: 1.4,
              ),
            ),
            const SizedBox(height: AgendaProTokens.spaceMd),
          ],
          // PLAY — CARD EXPANSÍVEL: a resposta da IA entra ACIMA do campo de
          // pergunta e cresce verticalmente conforme o conteúdo (textos
          // longos, listas e respostas complexas) sem esmagar nada. O campo
          // permanece sempre acessível logo abaixo.
          if (response != null) ...[
            _buildResponseArea(response),
            const SizedBox(height: AgendaProTokens.spaceMd),
          ],
          _buildInputRow(),
        ],
      ),
    );
  }

  /// Área de resposta da IA — painel inteligente PREMIUM e EXPANSÍVEL: cresce
  /// verticalmente para suportar textos longos, listas e respostas complexas
  /// sem altura fixa. O campo de pergunta permanece acessível logo abaixo.
  ///
  /// O [Text] com a mensagem preserva `key: agenda_query_response` e `data`
  /// (asserções textuais existentes dependem disso). O que muda é o ENVOLTÓRIO:
  /// fundo grafite com gradiente sutil, borda hairline dourada discreta e um
  /// indicador de autoria do DJ com pulso dourado (finito, via notificação).
  Widget _buildResponseArea(AgendaAvailabilityResponse response) {
    final isError = response.isError;
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            isError ? const Color(0xFF221515) : const Color(0xFF1A1917),
            const Color(0xFF141414),
          ],
        ),
        borderRadius: BorderRadius.circular(AgendaProTokens.radiusChassis),
        border: Border.all(
          color:
              (isError
                      ? AgendaProTokens.statusError
                      : AgendaProTokens.primaryAction)
                  .withValues(alpha: isError ? 0.30 : 0.20),
          width: 1,
        ),
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: AgendaProTokens.spaceMd,
        vertical: AgendaProTokens.spaceMd,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Indicador de autoria — discreto, com pulso dourado curto ao
          // receber a resposta (finito, não quebra pumpAndSettle).
          AnimatedBuilder(
            animation: _notificationController,
            builder: (context, _) {
              final pulse = _notificationController.value;
              final glow = pulse > 0
                  ? (1 - Curves.easeOut.transform(pulse)) * 0.8
                  : 0.25;
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AgendaProTokens.primaryAction.withValues(
                        alpha: glow,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: AgendaProTokens.primaryAction.withValues(
                            alpha: glow * 0.6,
                          ),
                          blurRadius: 6,
                          spreadRadius: 1,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 7),
                  Text(
                    'DJ PRO AI',
                    style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 2.4,
                      fontStyle: FontStyle.italic,
                      color: AgendaProTokens.primaryAction.withValues(
                        alpha: 0.85,
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: AgendaProTokens.spaceSm),
          Text(
            response.message,
            key: const Key('agenda_query_response'),
            textAlign: TextAlign.left,
            style: AgendaProTokens.typoBody.copyWith(
              color: isError
                  ? AgendaProTokens.statusError
                  : AgendaProTokens.textSecondary,
              fontSize: 13,
              height: 1.6,
            ),
          ),
        ],
      ),
    );
  }

  /// DJ PRO AI — avatar vivo (referência `DJ PRO AI 3D.png`). A IMAGEM
  /// ORIGINAL é o avatar; o [CustomPaint] desenha SOMENTE o ambiente ao redor
  /// (ondas, glow, partículas e VU), nunca o personagem. Lógica/voz/parser
  /// intactos.
  Widget _buildDjAvatar() {
    return Center(
      child: Semantics(
        label: 'DJ PRO AI',
        button: true,
        child: MouseRegion(
          onEnter: (_) => _reBreath(),
          onHover: (_) => _reBreath(),
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            key: const Key('agenda_intelligence_mark'),
            behavior: HitTestBehavior.opaque,
            // PLAY 025 — clique foca a caixa de diálogo (prepara p/ voz).
            onTap: () {
              _reBreath();
              _focusNode.requestFocus();
            },
            child: SizedBox(
              height: _avatarCanvasHeight,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: SizedBox(
                  width: _avatarCanvasWidth,
                  height: _avatarCanvasHeight,
                  child: AnimatedBuilder(
                    animation: Listenable.merge([
                      _breathController,
                      _stateController,
                      _notificationController,
                      _revealController,
                    ]),
                    builder: (context, _) {
                      final reducedMotion = MediaQuery.disableAnimationsOf(
                        context,
                      );
                      final reveal = Curves.easeOutCubic.transform(
                        _revealController.value,
                      );
                      final breathing = _breathingValue(reducedMotion);
                      final float = _floatValue(reducedMotion);
                      final avatarGlow = _avatarGlowValue(reducedMotion);
                      return Opacity(
                        opacity: reveal.clamp(0.0, 1.0),
                        child: Stack(
                          alignment: Alignment.center,
                          clipBehavior: Clip.none,
                          children: [
                            // Halo/glow ao redor da imagem (ambiente).
                            _buildHaloGlow(breathing, reducedMotion),
                            // Ondas sonoras + partículas + VU ao redor.
                            Positioned.fill(
                              child: CustomPaint(
                                painter: _DjAmbientPainter(
                                  state: _uiState,
                                  breath: _breathController.value,
                                  stateT: _stateController.value,
                                  notification: _notificationController.value,
                                  reducedMotion: reducedMotion,
                                ),
                              ),
                            ),
                            // IMAGEM ORIGINAL do DJ PRO AI — respiração
                            // (scale 1.00 → 1.03 → 1.00) + flutuação vertical
                            // muito sutil (±2px) + BRILHO suave animado
                            // (iluminação muda nos estados ativos). A imagem é
                            // preservada integralmente — sem redesenho/corte.
                            Transform.translate(
                              offset: Offset(0, float),
                              child: Transform.scale(
                                scale: 1.0 + 0.03 * breathing,
                                child: ColorFiltered(
                                  colorFilter: ColorFilter.matrix([
                                    1,
                                    0,
                                    0,
                                    0,
                                    22 * avatarGlow,
                                    0,
                                    1,
                                    0,
                                    0,
                                    22 * avatarGlow,
                                    0,
                                    0,
                                    1,
                                    0,
                                    22 * avatarGlow,
                                    0,
                                    0,
                                    0,
                                    1,
                                    0,
                                  ]),
                                  child: Image.asset(
                                    'assets/agenda/dj_pro_ai.png',
                                    key: const Key(
                                      'agenda_intelligence_avatar',
                                    ),
                                    width: _avatarImageWidth,
                                    height: _avatarImageHeight,
                                    fit: BoxFit.contain,
                                    gaplessPlayback: true,
                                    excludeFromSemantics: true,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Progresso da respiração (0→1→0) usado pela imagem e pelo glow.
  double _breathingValue(bool reducedMotion) {
    final b = reducedMotion ? 0.5 : _breathController.value;
    return 0.5 - 0.5 * math.cos(2 * math.pi * b.clamp(0.0, 1.0));
  }

  /// Flutuação vertical MUITO SUTIL da cabeça (presença viva, porém quieta):
  /// ±2px acompanhando o ciclo de respiração no repouso; em estados ativos
  /// (listening/processing/responding) segue o loop de estado. Respeita
  /// [MediaQuery.disableAnimations].
  double _floatValue(bool reducedMotion) {
    final active =
        _uiState == AgendaAssistantUiState.listening ||
        _uiState == AgendaAssistantUiState.processing ||
        _uiState == AgendaAssistantUiState.responding;
    final b = reducedMotion ? 0.5 : _breathController.value;
    final s = reducedMotion ? 0.5 : _stateController.value;
    final phase = active ? s : b;
    return 2.0 * math.sin(2 * math.pi * phase.clamp(0.0, 1.0));
  }

  /// BRILHO suave do avatar — a iluminação da imagem muda de forma sutil nos
  /// estados ativos (ouvindo/processando/respondendo), como se o personagem
  /// "acendesse" com a atividade: headphones/símbolo captam um brilho dourado
  /// discreto. 0 no repouso; pulsa (0→1→0) acompanhando o loop de estado.
  /// Apenas iluminação sobre a imagem — nunca deforma nem corta o modelo 3D.
  /// Respeita [MediaQuery.disableAnimations].
  double _avatarGlowValue(bool reducedMotion) {
    final active =
        _uiState == AgendaAssistantUiState.listening ||
        _uiState == AgendaAssistantUiState.processing ||
        _uiState == AgendaAssistantUiState.responding;
    if (!active) {
      return 0.0;
    }
    final s = reducedMotion ? 0.5 : _stateController.value;
    return 0.5 + 0.5 * math.sin(2 * math.pi * s.clamp(0.0, 1.0));
  }

  /// Glow/halo atrás da imagem — dourado (verde apenas em OUVINDO);
  /// intensidade acompanha respiração/estado/notificação.
  Widget _buildHaloGlow(double breathing, bool reducedMotion) {
    final active =
        _uiState == AgendaAssistantUiState.listening ||
        _uiState == AgendaAssistantUiState.processing ||
        _uiState == AgendaAssistantUiState.responding;
    final listening = _uiState == AgendaAssistantUiState.listening;
    final responding = _uiState == AgendaAssistantUiState.responding;
    final t = reducedMotion ? 0.5 : _stateController.value;
    final notif = _notificationController.value;
    final sin = math.sin(2 * math.pi * t);
    final notifBoost = notif > 0
        ? (1 - Curves.easeOut.transform(notif)) * 0.35
        : 0.0;
    final base = 0.13 + 0.07 * breathing; // presença viva no repouso
    final activeBoost = active ? 0.14 + 0.10 * sin : 0.0;
    final respondingBoost = responding ? 0.16 : 0.0;
    final alpha = (base + activeBoost + respondingBoost + notifBoost).clamp(
      0.0,
      0.55,
    );
    final radius = 120.0 + 8 * breathing + (active ? 4.0 * sin : 0);
    final color = listening ? _djGreen : _djGold;
    return Container(
      width: radius * 2,
      height: radius * 2,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color.withValues(alpha: alpha * 0.5),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: alpha),
            blurRadius: 34,
            spreadRadius: 10,
          ),
        ],
      ),
    );
  }

  /// Sincroniza o loop de animação de ESTADO com a transição corrente:
  /// animação contínua SOMENTE em listening/processing/responding; repouso e
  /// erro ficam estáticos (finitos), preservando pumpAndSettle dos testes e
  /// o consumo de CPU. Respeita [MediaQuery.disableAnimations].
  void _syncStateAnimations() {
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    final active =
        _uiState == AgendaAssistantUiState.listening ||
        _uiState == AgendaAssistantUiState.processing ||
        _uiState == AgendaAssistantUiState.responding;
    if (reducedMotion || !active) {
      if (_stateController.isAnimating) {
        _stateController.stop();
      }
    } else if (!_stateController.isAnimating) {
      _stateController.repeat();
    }
  }

  /// Reacende o respiro do avatar sob interação (hover/foco) — permanece vivo
  /// sempre que a pessoa se aproxima, sem nunca manter animação infinita.
  void _reBreath() {
    if (!_breathController.isAnimating) {
      _breathController.forward(from: 0);
    }
  }

  /// PLAY AJUSTE FINAL — plataforma touch (mobile/Android) → "pressionar para
  /// falar". Desktop/notebook → clique para ouvir / clique para enviar.
  bool get _isTouchPlatform {
    if (kIsWeb) {
      return false;
    }
    return Platform.isAndroid || Platform.isIOS;
  }

  /// Linha de comando da Intelligence — PLAY AJUSTE FINAL: campo em formato de
  /// CAIXA DE CONVERSA (maior, mais confortável) com botão de envio discreto
  /// e microfone adaptado por plataforma. Mantém a estética premium/hairline;
  /// não altera a MASTER.
  Widget _buildInputRow() {
    final listening = _uiState == AgendaAssistantUiState.listening;
    final processing =
        _uiState == AgendaAssistantUiState.processing ||
        _uiState == AgendaAssistantUiState.responding;
    final error = _uiState == AgendaAssistantUiState.error;
    final micState = listening ? 'listening' : (processing ? 'busy' : 'idle');

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AgendaProTokens.spaceMd,
        vertical: 8,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFF1C1C1C),
        borderRadius: BorderRadius.circular(AgendaProTokens.radiusChassis),
        border: Border.all(
          color: listening
              ? AgendaProTokens.primaryAction.withValues(alpha: 0.6)
              : const Color(0xFF2A2A2A).withValues(alpha: 0.55),
          width: 1,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Semantics(
              label: 'Pergunta',
              textField: true,
              child: TextField(
                key: const Key('agenda_query_field'),
                controller: _controller,
                focusNode: _focusNode,
                onChanged: _onChanged,
                // PLAY AJUSTE FINAL §1/§3 — altura e padding maiores (caixa
                // de conversa); ENTER envia no desktop (onSubmitted).
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _onSendPressed(),
                keyboardType: TextInputType.text,
                style: AgendaProTokens.typoBody.copyWith(
                  color: AgendaProTokens.textPrimary,
                  fontSize: 14,
                  height: 1.4,
                ),
                decoration: InputDecoration(
                  isDense: false,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  // PLAY AJUSTE FINAL §2 — placeholder fixo; some ao focar/digitar.
                  hintText: _focusNode.hasFocus
                      ? ''
                      : 'Pergunte sobre sua agenda...',
                  hintStyle: TextStyle(
                    color: AgendaProTokens.textSecondary.withValues(alpha: 0.8),
                    fontSize: 14,
                    fontWeight: FontWeight.w300,
                    height: 1.4,
                  ),
                  contentPadding: const EdgeInsets.symmetric(vertical: 10),
                ),
              ),
            ),
          ),
          const SizedBox(width: 4),
          // PLAY AJUSTE FINAL §6/§7 — feedback de estado (Escutando/Processando/
          // Respondendo/Erro).
          if (listening || processing || error) _buildStatusPill(listening),
          // PLAY AJUSTE FINAL §4/§5 — microfone adaptado por plataforma.
          _buildMicControl(micState, listening),
          const SizedBox(width: 2),
          // PLAY AJUSTE FINAL §3 — botão de envio discreto (➤), habilitado
          // quando há texto.
          _SendButton(controller: _controller, onSend: _onSendPressed),
        ],
      ),
    );
  }

  /// Envio unificado (texto e voz usam o MESMO pipeline — §8).
  void _onSendPressed() {
    if (_isQuerying) {
      return;
    }
    final phrase = _controller.text.trim();
    if (phrase.isEmpty) {
      return;
    }
    _onQuery();
  }

  Widget _buildStatusPill(bool listening) {
    final error = _uiState == AgendaAssistantUiState.error;
    if (error) {
      return Padding(
        padding: const EdgeInsets.only(right: 8, bottom: 8),
        child: GestureDetector(
          key: const Key('agenda_voice_error'),
          onTap: () => setState(() => _uiState = AgendaAssistantUiState.idle),
          child: Text(
            'Não foi possível capturar áudio. Toque aqui para tentar novamente.',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              letterSpacing: 0.3,
              color: AgendaProTokens.statusConflict,
            ),
          ),
        ),
      );
    }
    final label = listening ? 'Escutando...' : 'Processando...';
    return Padding(
      padding: const EdgeInsets.only(right: 8, bottom: 8),
      child: Text(
        label,
        key: Key(
          listening ? 'agenda_listening_label' : 'agenda_processing_label',
        ),
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w500,
          letterSpacing: 0.4,
          color: listening
              ? AgendaProTokens.primaryAction
              : AgendaProTokens.textSecondary,
        ),
      ),
    );
  }

  /// Microfone: desktop → [IconButton] (clique-toggle); touch → press-hold.
  Widget _buildMicControl(String state, bool listening) {
    if (!_isTouchPlatform) {
      return _MicButton(
        key: const Key('agenda_mic_button'),
        state: state,
        onPressed: _toggleMicrophone,
      );
    }
    // Mobile/Android: PRESSIONAR PARA FALAR → soltar envia (§4).
    return GestureDetector(
      key: const Key('agenda_mic_button'),
      onTapDown: (_) => _startListening(),
      onTapUp: (_) => _stopListeningAndSend(),
      onTapCancel: () => _stopListeningAndSend(),
      child: _MicButton(
        state: state,
        onPressed: () {}, // press-hold gerencia também o clique simples
      ),
    );
  }

  /// Clique-toggle desktop (§5): inicia/para a captura.
  Future<void> _toggleMicrophone() async {
    if (_uiState == AgendaAssistantUiState.listening) {
      await _stopListeningAndSend();
      return;
    }
    await _startListening();
  }

  Future<void> _startListening() async {
    await _ensureSpeechInitialized();
    if (!_speechInitialized ||
        _isQuerying ||
        _uiState == AgendaAssistantUiState.listening) {
      return;
    }
    setState(() {
      _greetingHidden = true;
      _uiState = AgendaAssistantUiState.listening;
    });
    await _speech.listen(
      listenOptions: SpeechListenOptions(
        // PLAY CORREÇÃO §1 — captura/transcrição SEMPRE em português do
        // Brasil, independente do locale do dispositivo. Não usar en-US/en-GB
        // como fallback padrão.
        localeId: 'pt_BR',
        cancelOnError: true,
        listenMode: ListenMode.dictation,
        partialResults: true,
      ),
      onResult: (result) {
        if (!mounted) {
          return;
        }
        if (result.recognizedWords.isNotEmpty) {
          _controller.text = result.recognizedWords;
        }
        if (result.finalResult) {
          _stopListeningAndSend();
        }
      },
    );
  }

  Future<void> _stopListeningAndSend() async {
    if (_uiState == AgendaAssistantUiState.listening) {
      await _speech.stop();
    }
    if (!mounted) {
      return;
    }
    setState(() => _uiState = AgendaAssistantUiState.processing);
    _submitCurrentText();
  }
}

/// Botão de microfone da linha de comando da Intelligence (PLAY 024 v1.1 §2).
///
/// Discreto (quase silencioso em idle) e reflete o estado atual:
/// - idle → contorno fraco, tom dourado sutil;
/// - listening → halo dourado "aceso" (input de voz ativo);
/// - busy (processing/responding) → ânimo curto de pulso, sem loop infinito.
class _MicButton extends StatefulWidget {
  const _MicButton({super.key, required this.state, required this.onPressed});

  /// 'idle' | 'listening' | 'busy'.
  final String state;
  final VoidCallback onPressed;

  @override
  State<_MicButton> createState() => _MicButtonState();
}

class _MicButtonState extends State<_MicButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _busyController;

  @override
  void initState() {
    super.initState();
    _busyController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
  }

  @override
  void didUpdateWidget(_MicButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state != 'busy' && widget.state == 'busy') {
      _busyController.repeat(reverse: true);
    } else if (oldWidget.state == 'busy' && widget.state != 'busy') {
      _busyController
        ..stop()
        ..value = 0;
    }
  }

  @override
  void dispose() {
    _busyController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final listening = widget.state == 'listening';
    final busy = widget.state == 'busy';
    final color = listening
        ? AgendaProTokens.primaryAction
        : (busy
              ? AgendaProTokens.primaryAction.withValues(alpha: 0.7)
              : AgendaProTokens.textSecondary);
    final icon = listening ? Icons.mic : Icons.mic_none;
    return AnimatedBuilder(
      animation: _busyController,
      builder: (context, _) {
        final ring = busy ? 0.6 + 0.4 * _busyController.value : 1.0;
        return MouseRegion(
          cursor: SystemMouseCursors.click,
          child: IconButton(
            onPressed: widget.onPressed,
            visualDensity: VisualDensity.compact,
            iconSize: listening ? 20 : 18,
            tooltip: listening ? 'Parar de ouvir' : 'Falar',
            style: IconButton.styleFrom(
              minimumSize: const Size(30, 30),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              foregroundColor: color,
              hoverColor: AgendaProTokens.primaryAction.withValues(alpha: 0.14),
              highlightColor: Colors.transparent,
            ),
            icon: Opacity(opacity: ring, child: Icon(icon)),
          ),
        );
      },
    );
  }
}

/// PLAY AJUSTE FINAL §3 — botão de envio discreto (➤) dentro do campo. Fica
/// desabilitado enquanto o campo estiver vazio e ativa assim que há texto.
class _SendButton extends StatelessWidget {
  const _SendButton({required this.controller, required this.onSend});

  final TextEditingController controller;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        final hasText = value.text.trim().isNotEmpty;
        return MouseRegion(
          cursor: hasText ? SystemMouseCursors.click : SystemMouseCursors.basic,
          child: IconButton(
            key: const Key('agenda_send_button'),
            onPressed: hasText ? onSend : null,
            visualDensity: VisualDensity.compact,
            iconSize: 18,
            padding: EdgeInsets.zero,
            tooltip: 'Enviar',
            style: IconButton.styleFrom(
              minimumSize: const Size(30, 30),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              foregroundColor: hasText
                  ? AgendaProTokens.primaryAction
                  : AgendaProTokens.textMuted.withValues(alpha: 0.5),
              disabledForegroundColor: AgendaProTokens.textMuted.withValues(
                alpha: 0.5,
              ),
              hoverColor: AgendaProTokens.primaryAction.withValues(alpha: 0.14),
              highlightColor: Colors.transparent,
            ),
            icon: const Icon(Icons.arrow_upward_rounded),
          ),
        );
      },
    );
  }
}

/// Ambiente do DJ PRO AI — desenha SOMENTE o entorno da imagem oficial
/// (`assets/agenda/dj_pro_ai.png`, recorte da referência `DJ PRO AI 3D.png`):
/// ondas sonoras, partículas e VU meter. NUNCA desenha o avatar (cabeça,
/// headphones ou símbolo), que é a própria imagem. Reage a
/// [AgendaAssistantUiState]:
///
/// - idle: ondas douradas quase imperceptíveis que respiram com o avatar.
/// - listening: ondas/VU verdes + partículas em movimento (imagem intacta).
/// - processing: ondas concentradas + anel de energia girando + partículas.
/// - responding: ondas contínuas + anel de confirmação + glow intenso
///   (o glow é [Container]).
/// - notificação: pulso curto no halo (via [_AgendaAvailabilityQueryCardState]).
/// - erro: repouso estático (o pill de erro já comunica o estado).
///
/// Respeita [MediaQuery.disableAnimations] (reduced motion) desenhando o
/// estado intermediário fixo — sem loop.
class _DjAmbientPainter extends CustomPainter {
  _DjAmbientPainter({
    required this.state,
    required this.breath,
    required this.stateT,
    required this.notification,
    required this.reducedMotion,
  });

  final AgendaAssistantUiState state;
  final double breath;
  final double stateT;
  final double notification;
  final bool reducedMotion;

  double get _t => reducedMotion ? 0.5 : stateT;
  double get _b => reducedMotion ? 0.5 : breath;

  bool get _active =>
      state == AgendaAssistantUiState.listening ||
      state == AgendaAssistantUiState.processing ||
      state == AgendaAssistantUiState.responding;
  bool get _listening => state == AgendaAssistantUiState.listening;
  bool get _processing => state == AgendaAssistantUiState.processing;
  bool get _responding => state == AgendaAssistantUiState.responding;

  double _sin(double x) => math.sin(x);

  /// Respiração completa (0→1→0), ciclo vivo e autoterminável.
  double get _breathing =>
      0.5 - 0.5 * math.cos(2 * math.pi * _b.clamp(0.0, 1.0));

  @override
  void paint(Canvas canvas, Size size) {
    // Cabeça do avatar ≈ centro do canvas (a imagem 3D ocupa todo o quadro,
    // o centro do halo é o centro do canvas).
    final center = Offset(size.width / 2, size.height * 0.5);
    final headR = size.height * 0.28;
    _drawWaves(canvas, center, headR);
    _drawParticles(canvas, center, headR);
    _drawStateRings(canvas, center, headR);
    _drawVumeter(canvas, size, center);
  }

  /// Anéis de estado ao redor da imagem:
  /// - PROCESSING: anel de energia dourado girando (2 arcos opostos).
  /// - RESPONDING: anel de confirmação (arco que dá uma volta suave).
  /// Somente ambiente — nunca desenha o personagem.
  void _drawStateRings(Canvas canvas, Offset c, double headR) {
    if (!_processing && !_responding) {
      return;
    }
    final color = _djGold;
    if (_processing) {
      final sweep = 1.9; // ~109° de arco
      for (var i = 0; i < 2; i++) {
        final start = _t * 2 * math.pi + i * math.pi;
        final radius = headR * 1.42;
        canvas.drawArc(
          Rect.fromCircle(center: c, radius: radius),
          start,
          sweep,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.8
            ..strokeCap = StrokeCap.round
            ..color = color.withValues(
              alpha: 0.32 + 0.20 * (0.5 + 0.5 * _sin(_t * 2 * math.pi * 2)),
            ),
        );
      }
    } else {
      // RESPONDING — arco de confirmação que varre o anel uma vez por loop.
      final radius = headR * 1.42;
      final sweep = 0.9 + 0.35 * (0.5 + 0.5 * _sin(_t * 2 * math.pi));
      final start = _t * 2 * math.pi;
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: radius),
        start,
        sweep,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0
          ..strokeCap = StrokeCap.round
          ..color = color.withValues(alpha: 0.45),
      );
    }
  }

  /// Ondas sonoras ao redor da imagem — sutis no IDLE (respiram com o avatar),
  /// contínuas e concentradas em OUVINDO/PROCESSANDO/RESPONDENDO.
  void _drawWaves(Canvas canvas, Offset c, double headR) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    final color = _listening ? _djGreen : _djGold;

    final int count;
    final double intensity;
    final double travel;
    if (_responding) {
      count = 3;
      intensity = 0.45;
      travel = 10;
    } else if (_listening) {
      count = 3;
      intensity = 0.38;
      travel = 10;
    } else if (_processing) {
      count = 2;
      intensity = 0.30;
      travel = 8;
    } else {
      // IDLE: ondas quase imperceptíveis, respiram com o avatar.
      count = 2;
      intensity = 0.16 + 0.08 * _breathing;
      travel = 7;
    }

    for (var i = 0; i < count; i++) {
      final double phase;
      if (_active) {
        phase = (_t + i / count) % 1.0;
      } else {
        phase = ((_b + i / count) % 1.0).clamp(0.0, 1.0);
      }
      final radius = headR * 1.25 + phase * travel;
      final alpha = (1 - phase) * intensity;
      paint.color = color.withValues(alpha: alpha.clamp(0.0, 0.5));
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: radius),
        math.pi,
        math.pi,
        false,
        paint,
      );
    }
  }

  /// Partículas douradas discretas orbitando o halo — presença viva.
  void _drawParticles(Canvas canvas, Offset c, double headR) {
    final count = _active ? 6 : 3;
    for (var i = 0; i < count; i++) {
      final orbit = (i / count + (_active ? _t * 0.5 : _b * 0.2)) % 1.0;
      final angle = 2 * math.pi * orbit - math.pi / 2;
      final r =
          headR * (1.55 + 0.3 * (0.5 + 0.5 * _sin(_t * 2 * math.pi + i * 2.1)));
      final p = Offset(c.dx + r * math.cos(angle), c.dy + r * math.sin(angle));
      final alpha = _active
          ? 0.30 + 0.20 * (0.5 + 0.5 * _sin(_t * 2 * math.pi + i * 1.3))
          : 0.08 + 0.07 * _breathing;
      canvas.drawCircle(
        p,
        headR * 0.055,
        Paint()
          ..color = (_listening ? _djGreen : _djGold).withValues(alpha: alpha),
      );
    }
  }

  /// Mini VU meter (equalizador) na base — reage ao loop de estado.
  void _drawVumeter(Canvas canvas, Size size, Offset c) {
    if (!_active) {
      return;
    }
    const bars = 5;
    final barWidth = 2.2;
    final gap = 2.0;
    final total = bars * barWidth + (bars - 1) * gap;
    final startX = c.dx - total / 2;
    final baseY = size.height - 12;
    for (var i = 0; i < bars; i++) {
      final x = startX + i * (barWidth + gap) + barWidth / 2;
      final v = (_sin(_t * 2 * math.pi + i * 1.7) * 0.5 + 0.5).clamp(0.05, 1.0);
      final height = 3 + v * 10;
      canvas.drawLine(
        Offset(x, baseY),
        Offset(x, baseY - height),
        Paint()
          ..color = (_listening ? _djGreen : _djGold).withValues(
            alpha: 0.25 + 0.55 * v,
          )
          ..strokeWidth = barWidth
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(_DjAmbientPainter oldDelegate) =>
      oldDelegate.state != state ||
      oldDelegate.breath != breath ||
      oldDelegate.stateT != stateT ||
      oldDelegate.notification != notification ||
      oldDelegate.reducedMotion != reducedMotion;
}
