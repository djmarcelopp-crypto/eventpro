import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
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

/// PLAY 024 v1.1 §2 — estados de interação da IA da Agenda. O ícone superior
/// (símbolo triangular proprietário) indica o estado corrente com animação
/// discreta.
enum AgendaAssistantUiState { idle, listening, processing, responding, error }

/// "AGENDA PRO IA" — camada VISUAL premium do card de consulta da Agenda
/// Inteligente (PLAY 021 / BLOCO 4).
///
/// Reproduz o Design Freeze (posição 31). **Somente a apresentação muda**: a
/// lógica de consulta (parser/assistant), o estado e o fluxo permanecem
/// exatamente como antes — a Agenda Inteligente não é removida nem alterada.
///
/// Layout reproduzido:
/// - Título pequeno "AGENDA PRO IA" (letter spacing discreto).
/// - Saudação "Bom dia." em destaque.
/// - "Você possui 4 compromissos hoje." + "Existe um conflito às 14h."
///   (com "14h" em dourado).
/// - Sparkle dourado no canto superior direito.
/// - Input quiet premium ("Pergunte qualquer coisa sobre sua agenda"): altura
///   baixa, borda extremamente discreta, fundo levemente distinto, ícone de
///   enviar minimalista.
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

  // PLAY 024 v1.1 §2 — voz: reconhecedor nativo (macOS já configurado com
  // audio-input entitlement + NSSpeechRecognitionUsageDescription).
  final SpeechToText _speech = SpeechToText();
  bool _speechInitialized = false;
  AgendaAssistantUiState _uiState = AgendaAssistantUiState.idle;
  bool _greetingHidden = false;

  // Orbe de PRESENÇA da Intelligence: respiração/pulso extremamente lento
  // (ciclo de 3s) — vivo mas quieto. É a assinatura visual (Design Freeze).
  // O pulso é FINITO (~2 ciclos completos e retorna ao repouso) para nunca
  // manter frames infinitos: nem pumpAndSettle dos testes nem consumo de
  // CPU em repouso.
  late final AnimationController _pulseController;

  // PLAY 024 §2 — MICROINTERAÇÃO: ao abrir a Agenda, o LED "ATIVO" acende
  // suavemente (fade-in do halo verde em ~1s) e permanece estático. Finito e
  // autoterminável: não mantém animação contínua e o estado final é idêntico
  // ao repouso (não altera a MASTER congelada nem o golden).
  late final AnimationController _statusRevealController;
  late final Animation<double> _statusRevealAnimation;

  AgendaAvailabilityResponse? _response;
  bool _isQuerying = false;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
      lowerBound: 0.85,
      upperBound: 1.0,
    );
    // PRESENÇA viva porém quieta: um respiro lento (0.85→1.0 em 2s) na
    // entrada; em seguida o orbe se aquieta. Só volta a respirar sob
    // interação (hover/foco). Como a animação é finita e autoterminável, os
    // pumpAndSettle e SnackBars dos testes sempre convergem em ~2s.
    _pulseController.forward();

    _statusRevealController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 950),
    );
    _statusRevealAnimation = CurvedAnimation(
      parent: _statusRevealController,
      curve: Curves.easeOut,
    );
    _statusRevealController.forward();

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
    _statusRevealController.dispose();
    _pulseController.dispose();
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

    // Estado de REPOUSO: painel integrado à superfície, hairline quase
    // invisível, altura compacta, SEM espaço morto. A assinatura é o orbe
    // dourado pulsante — "a inteligência está sempre presente e pronta".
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
          // ASSINATURA: SÍMBOLO TRIANGULAR PROPRIETÁRIO, dourado, com halo
          // sutil (MASTER REFERENCE FINAL v1.0).
          _buildProprietaryMark(),
          const SizedBox(height: AgendaProTokens.spaceSm),
          // Label em Inter Medium, tracking aberto + LED verde ATIVO (3px,
          // glow sutil) — presença viva, nunca widget/chat. Wrap permite
          // refluir o "ATIVO" para baixo em larguras estreitas (sem overflow).
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              Text(
                'AGENDA PRO INTELLIGENCE',
                key: const Key('agenda_intelligence_label'),
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: AgendaProTokens.textSecondary,
                  letterSpacing: 2.4,
                  height: 1.2,
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // PLAY 024 §2 — LED "ATIVO" acende suavemente ao abrir a
                  // Agenda (~1s, finito) e permanece estático no repouso.
                  FadeTransition(
                    opacity: _statusRevealAnimation,
                    child: Container(
                      width: 3,
                      height: 3,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: const Color(0xFF4CAF50),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(
                              0xFF4CAF50,
                            ).withValues(alpha: 0.9),
                            blurRadius: 6,
                            spreadRadius: 1,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    'ATIVO',
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w600,
                      color: AgendaProTokens.textSecondary,
                      letterSpacing: 1.0,
                      height: 1,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: AgendaProTokens.spaceSm),
          if (response == null && !_greetingHidden) ...[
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
          _buildInputRow(),
          if (response != null) ...[
            const SizedBox(height: AgendaProTokens.spaceMd),
            Text(
              response.message,
              key: const Key('agenda_query_response'),
              style: AgendaProTokens.typoBody.copyWith(
                color: response.isError
                    ? AgendaProTokens.statusError
                    : AgendaProTokens.textSecondary,
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// SÍMBOLO TRIANGULAR PROPRIETÁRIO — a assinatura visual da EventPRO
  /// Intelligence (MASTER REFERENCE FINAL v1.0). Triângulo dourado #D4AF37
  /// com halo macio e respiro no mesmo pulso lentíssimo da antiga presença.
  /// É um glifo desenhado (não um orbe): forma estável, sutil, proprietária.
  Widget _buildProprietaryMark() {
    return Center(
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
          child: AnimatedBuilder(
            animation: _pulseController,
            builder: (context, _) {
              final t = _pulseController.value; // 0.85..1.0 (scale + halo)
              return SizedBox(
                width: AgendaProTokens.orbHaloSize,
                height: AgendaProTokens.orbHaloSize,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    // Halo dourado que respira (triangular suavizado).
                    Container(
                      width: AgendaProTokens.orbHaloSize * t,
                      height: AgendaProTokens.orbHaloSize * t,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AgendaProTokens.primaryAction.withValues(
                          alpha: 0.08 + 0.10 * t,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: AgendaProTokens.primaryAction.withValues(
                              alpha: 0.16 * t,
                            ),
                            blurRadius: 18 * t,
                            spreadRadius: 2 * t,
                          ),
                        ],
                      ),
                    ),
                    // Núcleo: TRIÂNGULO proprietário dourado (32px), glow sutil.
                    SizedBox(
                      width: AgendaProTokens.orbSize * t,
                      height: AgendaProTokens.orbSize * t,
                      child: CustomPaint(
                        painter: _ProprietaryMarkPainter(
                          color: AgendaProTokens.primaryAction,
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
    );
  }

  /// Reacende o respiro do símbolo sob interação (hover) — permanece vivo
  /// sempre que a pessoa se aproxima, sem nunca manter animação infinita.
  void _reBreath() {
    if (!_pulseController.isAnimating) {
      _pulseController.forward();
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

/// Desenha o SÍMBOLO TRIANGULAR PROPRIETÁRIO da EventPRO Intelligence:
/// triângulo dourado apontando para cima, levemente arredondado, com brilho
/// central e filete de luz — a assinatura da MASTER REFERENCE FINAL v1.0.
class _ProprietaryMarkPainter extends CustomPainter {
  _ProprietaryMarkPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final c = Offset(w / 2, h / 2);
    // Triângulo apontando para cima, inscrito no quadrado [w×h].
    final path = Path()
      ..moveTo(c.dx, c.dy - h * 0.44) // ápice
      ..lineTo(c.dx - w * 0.42, c.dy + h * 0.36) // base esquerda
      ..lineTo(c.dx + w * 0.42, c.dy + h * 0.36) // base direita
      ..close();

    // Halo difuso (brilho exterior).
    canvas.drawPath(
      path,
      Paint()
        ..color = color.withValues(alpha: 0.22)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
    );

    // Corpo dourado sólido.
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.fill
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.2),
    );

    // Filete superior iluminado (bisel de luz no ápice).
    final shine = Path()
      ..moveTo(c.dx, c.dy - h * 0.44)
      ..lineTo(c.dx - w * 0.42, c.dy + h * 0.36)
      ..lineTo(c.dx - w * 0.18, c.dy + h * 0.18)
      ..close();
    canvas.drawPath(
      shine,
      Paint()
        ..color = color.withValues(alpha: 0.55)
        ..style = PaintingStyle.fill,
    );
  }

  @override
  bool shouldRepaint(_ProprietaryMarkPainter oldDelegate) =>
      oldDelegate.color != color;
}
