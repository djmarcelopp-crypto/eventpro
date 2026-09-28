import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers/play_module_query_provider.dart';
import '../../../app/router/app_router.dart';
import '../../assistant/domain/play_quick_ask/play_quick_ask.dart';
import '../../assistant/services/local_play_quick_ask_service.dart';
import '../agendapro_tokens.dart';

/// AJUSTE FINAL DA AGENDA — pesquisa rápida da Agenda.
///
/// Substitui o card grande do DJ PRO AI na Agenda por uma caixa compacta
/// ("Pergunte sobre sua agenda..."). A Agenda continua protagonista: a caixa é
/// uma faixa discreta, sem avatar, sem conversa e sem ações.
///
/// Não existe segunda IA nem segundo pipeline: a resposta vem do MESMO caminho
/// de leitura do DJ PRO AI (planejador determinístico C3 sobre o port de
/// consulta C2, que serve a Agenda pelas ferramentas do DJ). Quando a frase
/// ultrapassa uma consulta rápida de Agenda — outro módulo, ambiguidade, ação
/// de escrita, capability desabilitada ou falha de leitura — a caixa NÃO
/// responde: encaminha para a tela principal do DJ PRO AI, onde a conversa
/// completa acontece.
class AgendaQuickAskBar extends ConsumerStatefulWidget {
  const AgendaQuickAskBar({
    super.key,
    this.clock,
    this.fallbackDay,
    this.onOpenAssistant,
  });

  /// Relógio injetável (mesma convenção dos demais componentes da Agenda).
  final DateTime Function()? clock;

  /// Dia em foco na Agenda — âncora das frases SEM data ("tenho evento depois
  /// das 20h?"). Ver [LocalPlayQuickAskService.fallbackDay].
  final DateTime? fallbackDay;

  /// Sobrescreve o encaminhamento para a tela do DJ PRO AI (usado em testes;
  /// em produção abre a rota do assistente).
  final VoidCallback? onOpenAssistant;

  /// Altura natural da faixa em repouso — o piso reservado na coluna direita.
  /// Inclui a moldura (1px de borda em cada lado) e o respiro vertical.
  static const double barHeight = 56.0;

  @override
  ConsumerState<AgendaQuickAskBar> createState() => _AgendaQuickAskBarState();
}

class _AgendaQuickAskBarState extends ConsumerState<AgendaQuickAskBar> {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();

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

    PlayQuickAskOutcome outcome;
    try {
      outcome = await LocalPlayQuickAskService(
        port: ref.read(playModuleQueryPortProvider),
        clock: widget.clock,
        fallbackDay: widget.fallbackDay,
      ).ask(phrase);
    } catch (_) {
      // Uma leitura que falhou nunca vira resposta tranquilizadora.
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
    _controller.clear();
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
    final answer = _answer;
    return KeyedSubtree(
      key: const Key('agenda_quick_ask'),
      child: Container(
        decoration: BoxDecoration(
          gradient: AgendaProTokens.brushedMetalSheen,
          borderRadius: BorderRadius.circular(AgendaProTokens.radiusChassis),
          border: Border.all(color: AgendaProTokens.border),
          boxShadow: [
            ...AgendaProTokens.metalBezel(),
            ...AgendaProTokens.hardwareDepth(),
          ],
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: AgendaProTokens.spaceSm,
          vertical: 6,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Respiração (6+6) + moldura (1+1) ficam FORA da linha: a faixa
            // reservada na coluna fecha exatamente na altura natural.
            SizedBox(
              height: AgendaQuickAskBar.barHeight - 14,
              child: _row(),
            ),
            if (answer != null) ...[
              const SizedBox(height: 6),
              _answerRow(answer),
            ],
          ],
        ),
      ),
    );
  }

  Widget _row() {
    return Row(
      children: [
        _mark(),
        const SizedBox(width: AgendaProTokens.spaceSm),
        Expanded(
          child: Semantics(
            label: 'Pergunte sobre sua agenda',
            textField: true,
            child: TextField(
              key: const Key('agenda_query_field'),
              controller: _controller,
              focusNode: _focusNode,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _ask(),
              // A resposta pertence à pergunta anterior: ao reescrever a
              // pergunta, ela sai de cena (contrato preservado do card antigo).
              onChanged: (_) {
                if (_answer != null) setState(() => _answer = null);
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
                hintText: 'Pergunte sobre sua agenda...',
                hintStyle: TextStyle(
                  color: AgendaProTokens.textSecondary.withValues(alpha: 0.8),
                  fontSize: 13.5,
                  fontWeight: FontWeight.w300,
                ),
                contentPadding: const EdgeInsets.symmetric(vertical: 8),
              ),
            ),
          ),
        ),
        const SizedBox(width: 4),
        if (_isAsking)
          // Indicador ESTÁTICO (sem loop infinito): o repositório responde em
          // poucos frames e o pumpAndSettle dos testes sempre converge.
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 9),
            child: Text(
              '…',
              key: const Key('agenda_quick_ask_busy'),
              style: TextStyle(
                fontSize: 15,
                height: 1.0,
                color: AgendaProTokens.primaryAction.withValues(alpha: 0.75),
              ),
            ),
          )
        else
          _SendButton(controller: _controller, onSend: _ask),
      ],
    );
  }

  /// Marca discreta do DJ PRO AI — a identidade permanece, sem o avatar nem as
  /// animações de ambiente (essa presença completa vive na tela do DJ).
  ///
  /// PLAY 025 — tocar o símbolo foca a caixa de diálogo, exatamente como antes:
  /// o símbolo continua sendo a porta de entrada da pergunta.
  Widget _mark() {
    return Semantics(
      label: 'DJ PRO AI',
      button: true,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          key: const Key('agenda_quick_ask_mark'),
          behavior: HitTestBehavior.opaque,
          onTap: () => _focusNode.requestFocus(),
          child: Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: AgendaProTokens.primaryAction.withValues(alpha: 0.45),
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: Image.asset(
              'assets/agenda/dj_pro_ai.png',
              fit: BoxFit.cover,
              gaplessPlayback: true,
              excludeFromSemantics: true,
            ),
          ),
        ),
      ),
    );
  }

  /// Resposta compacta: no máximo três linhas, sem virar conversa.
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
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: AgendaProTokens.typoBody.copyWith(
              color: AgendaProTokens.textSecondary,
              fontSize: 12.5,
              height: 1.45,
            ),
          ),
        ),
        GestureDetector(
          key: const Key('agenda_quick_ask_dismiss'),
          onTap: () => setState(() => _answer = null),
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

/// Botão de envio discreto da pesquisa rápida.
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
            iconSize: 17,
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
