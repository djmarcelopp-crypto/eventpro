import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/event_pro_back_button.dart';
import '../agendapro_tokens.dart';
import 'agenda_power_mode_switch.dart';
import 'agenda_view_mode_toggle.dart';

/// AgendaPRO premium header (PLAY 021 / BLOCO 1).
///
/// Reproduces the acceptance reference:
/// - Overline **HOJE** (gray) + display date line (white, large) = protagonista
///   à esquerda.
/// - Wordmark **EVENTPRO** 11px (gray) no canto — assinatura, nunca compete.
/// - Centro: "◀ AGOSTO 2026 ▶" (gray neutro) para navegação de mês.
/// - Direita: toggle "Dia | Mês | Lista" + Power Mode Switch (módulo graphite,
///   LED gold em OPERAÇÃO) + botão gold "+ Novo Evento".
/// - Luxo e silêncio visual: amplo respiro, espaçamento generoso, nada
///   comprimido.
class AgendaProHeader extends StatelessWidget {
  const AgendaProHeader({
    super.key,
    required this.monthLabel,
    required this.onPreviousMonth,
    required this.onNextMonth,
    required this.onNewEvent,
    required this.onBack,
    required this.powerModeOn,
    required this.onPowerModeChanged,
    this.powerReadOnly = false,
    required this.viewMode,
    required this.onViewModeChanged,
    required this.shouldShowBack,
    this.date,
    this.commercialCount,
    this.lifeCount,
  });

  /// Data a exibir como assinatura da marca (serif técnica). Quando nula
  /// (fallback), usa `DateTime.now()`. Fiel à MASTER REFERENCE: a data é o dia
  /// selecionado na Agenda (ex.: "SÁBADO, 8 DE AGOSTO").
  final DateTime? date;

  /// PLAY 024 §10 — contadores reais de cada modo para o Power Mode Switch.
  final int? commercialCount;
  final int? lifeCount;

  final String monthLabel;
  final VoidCallback onPreviousMonth;
  final VoidCallback onNextMonth;
  final VoidCallback onNewEvent;
  final VoidCallback onBack;
  final bool shouldShowBack;
  final bool powerModeOn;
  final ValueChanged<bool> onPowerModeChanged;

  /// PLAY 022 (estrutural): quando true, o Power Mode é exibido como status
  /// atual (OPERAÇÃO) sem affordance de switch — recurso ainda não disponível.
  final bool powerReadOnly;
  final AgendaViewMode viewMode;
  final ValueChanged<AgendaViewMode> onViewModeChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildSignatureRow(context),
        const SizedBox(height: AgendaProTokens.spaceSm),
        _buildProtagonistRow(context),
        const SizedBox(height: AgendaProTokens.spaceLg - 4),
        LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth < 860) {
              return _buildStackedControls(context);
            }
            return _buildWideControls(context);
          },
        ),
      ],
    );
  }

  /// Top rail — assinatura pura. O wordmark EVENTPRO fica isolado no canto
  /// (silêncio visual). O back affordance é um chevron sutil (padrão oficial
  /// `EventProBackButton`), separado do wordmark por espaço generoso, sem
  /// competir com a assinatura.
  Widget _buildSignatureRow(BuildContext context) {
    return Row(
      children: [
        if (shouldShowBack) ...[
          EventProBackButton(onBack: onBack),
          const SizedBox(width: AgendaProTokens.spaceSm),
        ],
        const Text('EVENTPRO', style: AgendaProTokens.typoWordmark),
      ],
    );
  }

  /// Protagonist: overline (runner de produto) + DATA como assinatura da
  /// marca. A data NÃO é um título — é a assinatura do EventPRO na tela.
  Widget _buildProtagonistRow(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('HOJE', style: AgendaProTokens.typoOverline),
              const SizedBox(height: AgendaProTokens.spaceXs + 2),
              Text(
                _displayDateLine(context),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AgendaProTokens.typoDataSerif,
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Wide: data protagonista à esquerda, nav de mês CENTRALIZADA, ações à
  /// direita — três colunas equilibradas pela largura disponível.
  Widget _buildWideControls(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(flex: 4, child: const SizedBox()),
        Expanded(
          flex: 3,
          child: Center(child: _monthNav()),
        ),
        Expanded(
          flex: 5,
          child: Align(
            alignment: Alignment.centerRight,
            child: _rightCluster(),
          ),
        ),
      ],
    );
  }

  /// Narrow: empilha nav de mês + cluster de ações.
  Widget _buildStackedControls(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(child: _monthNav()),
        const SizedBox(height: AgendaProTokens.spaceSm),
        Align(
          alignment: Alignment.centerLeft,
          child: _rightCluster(),
        ),
      ],
    );
  }

  Widget _monthNav() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _cheapIconButton(
          key: const Key('agenda_previous_month_button'),
          icon: Icons.chevron_left,
          tooltip: 'Mês anterior',
          onPressed: onPreviousMonth,
        ),
        const SizedBox(width: AgendaProTokens.spaceSm),
        Text(
          monthLabel,
          textAlign: TextAlign.center,
          style: AgendaProTokens.typoBody.copyWith(
            color: AppColors.secondaryText,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.4,
          ),
        ),
        const SizedBox(width: AgendaProTokens.spaceSm),
        _cheapIconButton(
          key: const Key('agenda_next_month_button'),
          icon: Icons.chevron_right,
          tooltip: 'Próximo mês',
          onPressed: onNextMonth,
        ),
      ],
    );
  }

  Widget _rightCluster() {
    // PLAY 023 — cluster operacional: Power Module e "+ Novo Evento" formam
    // UMA unidade (mesmo equipamento), nunca componentes independentes. O
    // toggle de modo fica à esquerda, separado por espaçamento maior.
    return Wrap(
      spacing: AgendaProTokens.spaceMd,
      runSpacing: AgendaProTokens.spaceSm,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        AgendaViewModeToggle(
          value: viewMode,
          onChanged: onViewModeChanged,
        ),
        _powerNovoCluster(),
      ],
    );
  }

  /// [OPERAÇÃO | LIFE] [+ Novo Evento] — como dois módulos do mesmo console,
  /// alinhados horizontalmente, com espaçamento curto e constante. Em larguras
  /// muito estreitas recompõe (queixa em linha) em vez de estourar.
  Widget _powerNovoCluster() {
    return Wrap(
      spacing: AgendaProTokens.spaceSm,
      runSpacing: AgendaProTokens.spaceSm,
      runAlignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        AgendaPowerModeSwitch(
          active: powerModeOn,
          label: powerModeOn ? 'OPERAÇÃO' : 'LIFE',
          readOnly: powerReadOnly,
          commercialCount: commercialCount,
          lifeCount: lifeCount,
          onChanged: onPowerModeChanged,
        ),
        _goldAddButton(),
      ],
    );
  }

  Widget _goldAddButton() {
    // Ação UMARNAMENTE importante, NUNCA protagonista (P3 PLAY 024): tecla
    // sóbria de corpo escuro com apenas um filete dourado fino e um piloto
    // "+" discreto. O dourado aqui é precisão de hardware, não marcação de
    // identidade — o dourado da tela pertence ao estado (LED Power Mode,
    // tag CONFLITO) e à assinatura da marca.
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: const Key('agenda_new_commitment_button'),
        onTap: onNewEvent,
        borderRadius: BorderRadius.circular(AgendaProTokens.radiusMachine),
        child: Container(
          height: 30,
          padding: const EdgeInsets.symmetric(
            horizontal: AgendaProTokens.spaceSm + 2,
          ),
          alignment: Alignment.center,
          decoration: AgendaProTokens.machineChassis(
            fill: AgendaProTokens.surface,
            radius: AgendaProTokens.radiusMachine,
            edge: AgendaProTokens.primaryAction.withValues(alpha: 0.45),
            shadows: AgendaProTokens.keyPressDepth(pressed: false),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.add,
                size: 13,
                color: AgendaProTokens.primaryAction,
              ),
              const SizedBox(width: AgendaProTokens.spaceXs),
              Text(
                'Novo Evento',
                style: AgendaProTokens.typoBody.copyWith(
                  color: AgendaProTokens.primaryAction.withValues(alpha: 0.9),
                  fontWeight: FontWeight.w500,
                  fontSize: 11.5,
                  height: 1.2,
                  letterSpacing: 0.8,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _cheapIconButton({
    required Key key,
    required IconData icon,
    required String tooltip,
    required VoidCallback onPressed,
  }) {
    // Teclas de navegação de mês: rotores/encoders discretos emoldurados em
    // chassis, com filete de máquina (não IconButton flutuante de app).
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: key,
        onTap: onPressed,
        borderRadius: BorderRadius.circular(AgendaProTokens.radiusMachine),
        child: Container(
          width: 30,
          height: 30,
          alignment: Alignment.center,
          decoration: AgendaProTokens.machineChassis(
            fill: AgendaProTokens.surfaceVariant,
            radius: AgendaProTokens.radiusMachine,
            edge: AgendaProTokens.border,
            shadows: AgendaProTokens.keyPressDepth(pressed: false),
          ),
          child: Icon(icon, size: 18, color: AppColors.secondaryText),
        ),
      ),
    );
  }

  String _displayDateLine(BuildContext context) {
    final base = date ?? DateTime.now();
    const weekDays = [
      'SEGUNDA',
      'TERÇA',
      'QUARTA',
      'QUINTA',
      'SEXTA',
      'SÁBADO',
      'DOMINGO',
    ];
    const months = [
      'JANEIRO',
      'FEVEREIRO',
      'MARÇO',
      'ABRIL',
      'MAIO',
      'JUNHO',
      'JULHO',
      'AGOSTO',
      'SETEMBRO',
      'OUTUBRO',
      'NOVEMBRO',
      'DEZEMBRO',
    ];
    final weekday = weekDays[base.weekday - 1];
    final month = months[base.month - 1];
    return '$weekday, ${base.day} DE $month';
  }
}
