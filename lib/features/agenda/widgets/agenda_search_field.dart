import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers/play_module_query_provider.dart';
import '../../../app/router/app_router.dart';
import '../../assistant/domain/play_quick_ask/play_quick_ask.dart';
import '../../assistant/services/local_play_quick_ask_service.dart';
import '../agendapro_tokens.dart';

/// CAMPO DE BUSCA DA AGENDA — a caixa da referência aprovada
/// ("Buscar eventos, clientes, locais...").
///
/// Não existe segunda IA nem segundo pipeline: a pergunta entra no MESMO
/// caminho de leitura do DJ PRO AI (planejador determinístico sobre o port de
/// consulta). Esta caixa é apenas a PORTA dessa leitura, agora hospedada na
/// barra superior como na referência aprovada.
///
/// Quando a frase ultrapassa uma consulta rápida de Agenda — outro módulo,
/// ambiguidade, ação de escrita, capability desabilitada ou falha de leitura —
/// a caixa NÃO responde: encaminha para a tela do DJ PRO AI, onde a conversa
/// completa acontece. A resposta nunca é inventada localmente.
class AgendaSearchField extends ConsumerStatefulWidget {
  const AgendaSearchField({
    super.key,
    this.clock,
    this.fallbackDay,
    this.onOpenAssistant,
    this.answerMaxLines = 2,
    this.answerOffset = const Offset(0, 6),
    this.compact = false,
    this.hintText,
  });

  /// Pílula COMPACTA da referência (`Mockup da Agenda OPPER PRO`): a faixa de
  /// comando mostra "BUSCAR" em 150×52 e a dica longa fica só na recomposição
  /// estreita, onde há largura para ela.
  final bool compact;

  /// Texto-guia. Cada tela usa o SEU texto de referência: a Agenda diz
  /// "BUSCAR" (faixa de comando) e a Home mobile diz "O que você precisa?"
  /// (`Painel Premium do Opper Pro`, tela 02). Nulo = texto padrão da Agenda.
  final String? hintText;

  /// Deslocamento do card de resposta em relação ao pé do campo. A faixa de
  /// comando é mais alta que a caixa de busca; o chamador informa a folga para
  /// o card nascer ABAIXO da faixa, sem cobrir a navegação.
  final Offset answerOffset;

  /// Relógio injetável (mesma convenção dos demais componentes da Agenda).
  final DateTime Function()? clock;

  /// Dia em foco na Agenda — âncora das frases SEM data.
  final DateTime? fallbackDay;

  /// Sobrescreve o encaminhamento para a tela do DJ PRO AI (testes).
  final VoidCallback? onOpenAssistant;

  final int answerMaxLines;

  @override
  ConsumerState<AgendaSearchField> createState() => _AgendaSearchFieldState();
}

class _AgendaSearchFieldState extends ConsumerState<AgendaSearchField> {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();

  /// A resposta NÃO empilha dentro da faixa: a barra superior tem altura de
  /// comando (uma linha) e a resposta flutua logo abaixo do campo, alinhada à
  /// esquerda dele. Sem isso, responder uma pergunta empurraria a faixa e
  /// estouraria a altura reservada pelo chamador.
  final _answerLink = LayerLink();
  final _answerPortal = OverlayPortalController();

  double _fieldWidth = 320;

  String? _answer;
  bool _isAsking = false;

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _ask() async {
    final phrase = _controller.text.trim();
    if (phrase.isEmpty || _isAsking) return;

    setState(() {
      _isAsking = true;
      _answer = null;
    });
    _hideAnswer();

    PlayQuickAskOutcome outcome;
    try {
      outcome = await LocalPlayQuickAskService(
        port: ref.read(playModuleQueryPortProvider),
        clock: widget.clock,
        fallbackDay: widget.fallbackDay,
      ).ask(phrase);
    } catch (_) {
      outcome = const PlayQuickAskOutcome.forwardsToAssistant();
    }

    if (!mounted) return;
    setState(() => _isAsking = false);

    if (outcome.forwardsToAssistant) {
      _controller.clear();
      _openAssistant();
      return;
    }

    setState(() => _answer = outcome.answer);
    _showAnswer();
    _controller.clear();
  }

  void _showAnswer() {
    if (!_answerPortal.isShowing) _answerPortal.show();
  }

  void _hideAnswer() {
    if (_answerPortal.isShowing) _answerPortal.hide();
  }

  void _dismissAnswer() {
    setState(() => _answer = null);
    _hideAnswer();
  }

  void _openAssistant() {
    final override = widget.onOpenAssistant;
    if (override != null) {
      override();
      return;
    }
    context.go(AppRoutes.assistant);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth.isFinite && constraints.maxWidth > 0) {
          _fieldWidth = constraints.maxWidth;
        }
        return KeyedSubtree(
          key: const Key('agenda_quick_ask'),
          child: CompositedTransformTarget(
            link: _answerLink,
            child: OverlayPortal(
              controller: _answerPortal,
              overlayChildBuilder: _answerOverlay,
              child: Container(
                // MEDIDO na referência: 335×52, raio 13, preenchimento
                // #232221 e SEM contorno — a caixa é um recesso de painel, não
                // uma pílula. O texto começa 44px à direita da borda.
                height: 52,
                padding: const EdgeInsets.only(left: 20, right: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFF232221),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Row(
                  children: [
                    _mark(),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Semantics(
                        label: 'Buscar na agenda',
                        textField: true,
                        child: TextField(
                          key: const Key('agenda_query_field'),
                          controller: _controller,
                          focusNode: _focusNode,
                          textInputAction: TextInputAction.done,
                          onSubmitted: (_) => _ask(),
                          onChanged: (_) {
                            if (_answer != null) _dismissAnswer();
                          },
                          style: AgendaProTokens.typoBody.copyWith(
                            color: AgendaProTokens.textPrimary,
                            fontSize: 13.5,
                            height: 1.3,
                          ),
                          decoration: InputDecoration(
                            isDense: true,
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            hintText:
                                widget.hintText ??
                                (widget.compact
                                    ? 'BUSCAR'
                                    : 'Buscar eventos, clientes, locais...'),
                            hintStyle: TextStyle(
                              color: AgendaProTokens.textMuted.withValues(
                                alpha: 0.95,
                              ),
                              fontSize: widget.compact ? 10.5 : 13,
                              fontWeight: FontWeight.w400,
                              letterSpacing: widget.compact ? 1.2 : 0,
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              vertical: 9,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    if (_isAsking)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 9),
                        child: Text(
                          '…',
                          key: const Key('agenda_quick_ask_busy'),
                          style: TextStyle(
                            fontSize: 14,
                            height: 1.0,
                            color: AgendaProTokens.primaryAction.withValues(
                              alpha: 0.75,
                            ),
                          ),
                        ),
                      )
                    else
                      _SendButton(controller: _controller, onSend: _ask),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  /// Resposta da busca: card flutuante logo abaixo do campo, alinhado à
  /// esquerda e com a MESMA largura útil da caixa. A barra superior continua
  /// de uma linha — a resposta não empurra a composição.
  Widget _answerOverlay(BuildContext context) {
    final answer = _answer;
    if (answer == null) return const SizedBox.shrink();
    return CompositedTransformFollower(
      link: _answerLink,
      showWhenUnlinked: false,
      targetAnchor: Alignment.bottomLeft,
      followerAnchor: Alignment.topLeft,
      offset: widget.answerOffset,
      child: Align(
        alignment: Alignment.topLeft,
        widthFactor: 1,
        heightFactor: 1,
        child: SizedBox(
          width: _fieldWidth,
          child: Material(
            color: Colors.transparent,
            child: Container(
              key: const Key('agenda_quick_ask_answer'),
              padding: const EdgeInsets.fromLTRB(10, 8, 8, 8),
              decoration: BoxDecoration(
                color: const Color(0xFF191817),
                borderRadius: BorderRadius.circular(
                  AgendaProTokens.radiusMachine,
                ),
                border: Border.all(
                  color: AgendaProTokens.primaryAction.withValues(alpha: 0.34),
                ),
                boxShadow: AgendaProTokens.hardwareDepth(stacks: 1),
              ),
              child: _answerRow(answer),
            ),
          ),
        ),
      ),
    );
  }

  /// Lupa da busca. Tocar a lupa foca o campo — o mesmo gesto que a marca do
  /// DJ PRO AI oferecia na faixa compacta anterior.
  Widget _mark() {
    return Semantics(
      label: 'Buscar na agenda',
      button: true,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          key: const Key('agenda_quick_ask_mark'),
          behavior: HitTestBehavior.opaque,
          onTap: () => _focusNode.requestFocus(),
          child: Icon(
            Icons.search_rounded,
            size: 15,
            color: AgendaProTokens.textMuted,
          ),
        ),
      ),
    );
  }

  Widget _answerRow(String answer) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 5),
          child: Container(
            width: 5,
            height: 5,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AgendaProTokens.primaryAction.withValues(alpha: 0.85),
            ),
          ),
        ),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            answer,
            key: const Key('agenda_query_response'),
            maxLines: widget.answerMaxLines,
            overflow: TextOverflow.ellipsis,
            style: AgendaProTokens.typoBody.copyWith(
              color: AgendaProTokens.textSecondary,
              fontSize: 11.5,
              height: 1.4,
            ),
          ),
        ),
        GestureDetector(
          key: const Key('agenda_quick_ask_dismiss'),
          onTap: _dismissAnswer,
          child: Icon(
            Icons.close_rounded,
            size: 13,
            color: AgendaProTokens.textMuted.withValues(alpha: 0.7),
          ),
        ),
      ],
    );
  }
}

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
            iconSize: 16,
            padding: EdgeInsets.zero,
            tooltip: 'Buscar na agenda',
            style: IconButton.styleFrom(
              minimumSize: const Size(28, 28),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              foregroundColor: AgendaProTokens.primaryAction,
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
