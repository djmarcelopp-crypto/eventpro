import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/event_pro_back_button.dart';
import '../agendapro_tokens.dart';
import 'agenda_power_mode_switch.dart';
import 'agenda_source_toggle.dart';
import 'agenda_view_mode_toggle.dart';

/// AgendaPRO premium header (PLAY 021 / BLOCO 1).
///
/// Reproduces the acceptance reference:
/// - Overline **HOJE** (gray) + display date line (white, large) = protagonista
///   à esquerda.
/// - Wordmark **OPPER PRO** 11px (gray) no canto — assinatura, nunca compete.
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
    required this.onToday,
    required this.onNewEvent,
    required this.onBack,
    required this.powerModeOn,
    required this.onPowerModeChanged,
    this.powerReadOnly = false,
    required this.viewMode,
    required this.onViewModeChanged,
    required this.shouldShowBack,
    this.commercialSource = false,
    required this.onSourceChanged,
    this.date,
    this.commercialCount,
    this.lifeCount,
    this.rightColumnWidth,
  });

  /// Data a exibir como assinatura da marca (serif técnica). Quando nula
  /// (fallback), usa `DateTime.now()`. Fiel à MASTER REFERENCE: a data é o dia
  /// selecionado na Agenda (ex.: "SÁBADO, 8 DE AGOSTO").
  final DateTime? date;

  /// PLAY 024 §10 — contadores reais de cada modo para o Power Mode Switch.
  final int? commercialCount;
  final int? lifeCount;

  /// Largura (px) da COLUNA DIREITA do corpo — a mesma que hospeda o
  /// calendário. É ela que posiciona a navegação de mês na faixa B: o
  /// controle nasce na borda da coluna que ele governa. Quando nula (telas
  /// médias), a faixa usa a divisão de referência ([_rightColumnPercent]).
  final double? rightColumnWidth;

  /// True when the COMMERCIAL MASTER scenario is the active data source.
  final bool commercialSource;

  /// Notifies that the user switched between REAL and MASTER data sources.
  final ValueChanged<bool> onSourceChanged;

  final String monthLabel;
  final VoidCallback onPreviousMonth;
  final VoidCallback onNextMonth;

  /// §6 — devolve a seleção à DATA ATUAL do sistema (botão "Hoje").
  final VoidCallback onToday;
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
    return LayoutBuilder(
      builder: (context, constraints) {
        // MASTER REFERENCE — DUAS faixas, com alturas MEDIDAS na referência
        // (Mockup da Agenda OPPER PRO.png, 1586×992):
        //
        //   faixa A  y  15 →  57  (42px)  assinatura OPPER PRO + MODOS
        //   vão           57 →  75  (18px)
        //   faixa B  y  75 → 149  (74px)  overline AGENDA + DATA grande
        //                                 + navegação de mês + ação dourada
        //
        // A DATA é o maior elemento tipográfico da tela na MASTER (tinta de
        // y104 a y149, ~45px, em caixa mista COM o ano) — é ela que dá a
        // escala premium e empurra o painel AGENDA DO DIA para y209, altura em
        // que a coluna esquerda passa a preencher a tela inteira.
        if (constraints.maxWidth >= 860) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: _wideRailAHeight,
                child: _wideSignatureRail(),
              ),
              const SizedBox(height: _wideRailGap),
              SizedBox(
                height: _wideRailBHeight,
                child: _wideControlRail(context),
              ),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildSignatureRow(context),
            const SizedBox(height: AgendaProTokens.spaceXs + 2),
            _buildProtagonistRow(context),
            const SizedBox(height: AgendaProTokens.spaceSm + 2),
            _buildStackedControls(context),
          ],
        );
      },
    );
  }

  /// Alturas das faixas do cabeçalho wide, medidas na MASTER REFERENCE.
  ///   faixa A  y 15 → 57  (42px)
  ///   vão          57 → 75  (18px)
  ///   faixa B  y 75 → 149  (74px: overline AGENDA + DATA de ~44px)
  static const double _wideRailAHeight = 42.0;
  static const double _wideRailGap = 18.0;
  static const double _wideRailBHeight = 74.0;

  /// Recuo do texto à esquerda, MEDIDO na MASTER: o conteúdo do cabeçalho
  /// (assinatura, overline e data) começa em x85, alinhado ao CONTEÚDO do
  /// painel do dia — não à borda da fôrma, que fica em x46.
  static const double _leftInset = 38.0;

  /// Wide — faixa A da MASTER: assinatura à esquerda e MODOS à direita
  /// (fonte de dados, Dia/Mês/Lista e OPERAÇÃO|LIFE). Nenhum controle é
  /// removido: muda apenas a faixa em que ele vive, o que mantém a faixa em
  /// UMA linha, como na referência.
  Widget _wideSignatureRail() {
    return Row(
      children: [
        Padding(
          padding: const EdgeInsets.only(left: _leftInset),
          child: Row(children: _signatureLeading()),
        ),
        Expanded(
          child: Align(
            alignment: Alignment.centerRight,
            child: Wrap(
              spacing: AgendaProTokens.spaceMd,
              runSpacing: AgendaProTokens.spaceSm,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                AgendaSourceToggle(
                  commercial: commercialSource,
                  onChanged: onSourceChanged,
                ),
                AgendaViewModeToggle(
                  value: viewMode,
                  onChanged: onViewModeChanged,
                ),
                _powerModule(),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// Wide — faixa B da MASTER (`Mockup da Agenda OPPER PRO.png`, 1586×992):
  ///
  ///   • ESQUERDA (63%): overline AGENDA + DATA grande, recuada 38px;
  ///   • DIREITA (37%, a MESMA largura da coluna do calendário):
  ///       – navegação de mês no INÍCIO da coluna (tinta da MASTER em x1025,
  ///         24px dentro da borda da coluna do calendário);
  ///       – "Hoje" + "+ Novo Evento" no FIM da coluna (tinta em x1422→1532).
  ///
  /// A navegação do mês pertence à COLUNA DO CALENDÁRIO (é ele que ela
  /// governa), por isso nasce na borda esquerda dessa coluna — nunca
  /// centralizada na largura da tela nem agrupada no canto direito.
  Widget _wideControlRail(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // Largura da coluna da direita (a MESMA do corpo) — é ela que hospeda
        // a navegação de mês e as ações na MASTER.
        final rightColumn =
            rightColumnWidth ??
            (constraints.maxWidth - _railColumnGap) *
                _rightColumnPercent /
                100;
        final masterLayout = rightColumn >= _railActionsMinWidth;
        final nav = _monthStepper();
        final actions = Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _todayButton(),
            const SizedBox(width: AgendaProTokens.spaceSm),
            _goldAddButton(),
          ],
        );
        final protagonist = Padding(
          padding: const EdgeInsets.only(left: _leftInset),
          child: _protagonistBlock(context),
        );
        if (!masterLayout) {
          // Janela média: MESMO trio, alinhado à direita, sem estourar (nada
          // é removido — a data apenas cede largura e elipsa).
          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(child: protagonist),
              const SizedBox(width: AgendaProTokens.spaceMd),
              nav,
              const SizedBox(width: AgendaProTokens.spaceSm),
              actions,
            ],
          );
        }
        return Row(
          // O bloco protagonista preenche a faixa e alinha a data no RODAPÉ
          // (MASTER: tinta da data termina em y149); o cluster da direita fica
          // centrado na faixa (tinta da navegação em y98→115).
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(flex: 63, child: protagonist),
            const SizedBox(width: _railColumnGap),
            Expanded(
              flex: 37,
              child: Row(
                // Navegação no INÍCIO da coluna do calendário (MASTER: tinta em
                // x1025) e ações no FIM (x1422→1532). `spaceBetween` mantém
                // exatamente essa distribuição e, com a navegação flexível,
                // janelas médias nunca estouram.
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Padding(
                      padding: const EdgeInsets.only(left: _railNavInset),
                      child: nav,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(right: _railActionsInset),
                    child: actions,
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  /// Percentual da largura do conteúdo que pertence à coluna da direita no
  /// corpo — fallback usado quando o chamador não informa a largura exata da
  /// coluna ([rightColumnWidth]).
  static const double _rightColumnPercent = 42.0;

  /// Vão entre as duas colunas da faixa B — o MESMO 18px medido entre as
  /// colunas do corpo da MASTER.
  static const double _railColumnGap = 18.0;

  /// Recuo da navegação dentro da coluna do calendário (MASTER: tinta em
  /// x1025 para uma coluna que começa em x1001).
  static const double _railNavInset = 18.0;

  /// Recuo das ações no fim da coluna (MASTER: "+ Novo Evento" termina em
  /// x1532, ~20px antes da borda da coluna).
  static const double _railActionsInset = 18.0;

  /// Largura mínima da coluna para a composição da MASTER (navegação no
  /// início + ações no fim) sem sobreposição.
  static const double _railActionsMinWidth = 470.0;

  /// Chevron de retorno + assinatura OPPER PRO — o mesmo par em qualquer faixa.
  List<Widget> _signatureLeading() {
    return [
      if (shouldShowBack) ...[
        EventProBackButton(onBack: onBack),
        const SizedBox(width: AgendaProTokens.spaceSm),
      ],
      const Text('OPPER PRO', style: AgendaProTokens.typoWordmark),
    ];
  }

  /// Módulo OPERAÇÃO | LIFE isolado (sem a ação dourada) — a faixa 1 da MASTER
  /// hospeda o modo; a ação dourada vive na faixa 2.
  Widget _powerModule() {
    return AgendaPowerModeSwitch(
      active: powerModeOn,
      label: powerModeOn ? 'OPERAÇÃO' : 'LIFE',
      readOnly: powerReadOnly,
      commercialCount: commercialCount,
      lifeCount: lifeCount,
      onChanged: onPowerModeChanged,
    );
  }

  /// Top rail — assinatura pura. O wordmark OPPER PRO fica isolado no canto
  /// (silêncio visual). O back affordance é um chevron sutil (padrão oficial
  /// `EventProBackButton`), separado do wordmark por espaço generoso, sem
  /// competir com a assinatura.
  Widget _buildSignatureRow(BuildContext context) {
    return Row(children: _signatureLeading());
  }

  /// Protagonist: overline (runner de produto) + DATA como assinatura da
  /// marca. A data NÃO é um título — é a assinatura do OPPER PRO na tela.
  Widget _buildProtagonistRow(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(left: _leftInset),
            child: _protagonistBlock(context),
          ),
        ),
      ],
    );
  }

  /// Bloco protagonista (overline AGENDA + DATA) usado tanto na faixa de data
  /// da composição wide quanto na composição empilhada de telas estreitas.
  ///
  /// MASTER: a data é a assinatura da marca na tela — caixa MISTA, com o ANO,
  /// em Playfair (serif técnica) e no maior corpo tipográfico da tela. Não é
  /// um título de página; é a data dita por extenso, como no cabeçalho da
  /// referência ("Domingo, 15 de novembro de 2026").
  Widget _protagonistBlock(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        const Text('AGENDA', style: AgendaProTokens.typoOverline),
        const SizedBox(height: AgendaProTokens.spaceXs + 2),
        Text(
          _displayDateLine(context),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AgendaProTokens.typoDataSerifHero,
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
        Align(alignment: Alignment.centerLeft, child: _rightCluster()),
      ],
    );
  }

  /// Navegação de mês + "Hoje" — composição EMPILHADA (telas estreitas), onde
  /// o trio de ações vive em outra faixa.
  Widget _monthNav() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(child: _monthStepper()),
        const SizedBox(width: AgendaProTokens.spaceSm),
        _todayButton(),
      ],
    );
  }

  /// Navegação de mês (chevrons + rótulo), SEM o atalho "Hoje": na faixa B da
  /// MASTER o "Hoje" pertence ao cluster de ações do fim da coluna do
  /// calendário, enquanto os chevrons nascem no INÍCIO dessa coluna.
  Widget _monthStepper() {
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
        Flexible(
          child: Text(
            monthLabel,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AgendaProTokens.typoBody.copyWith(
              color: AppColors.secondaryText,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.4,
            ),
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

  /// §6 — tecla "Hoje": mesma anatomia das teclas de navegação de mês (encoder
  /// emoldurado em chassis), com rótulo curto. Devolve a seleção à data atual
  /// do sistema; nunca abre nova tela, apenas recompõe a própria Agenda.
  Widget _todayButton() {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: const Key('agenda_today_button'),
        onTap: onToday,
        borderRadius: BorderRadius.circular(AgendaProTokens.radiusMachine),
        child: Container(
          height: 30,
          padding: const EdgeInsets.symmetric(
            horizontal: AgendaProTokens.spaceSm + 2,
          ),
          alignment: Alignment.center,
          decoration: AgendaProTokens.machineChassis(
            fill: AgendaProTokens.surfaceVariant,
            radius: AgendaProTokens.radiusMachine,
            edge: AgendaProTokens.border,
            shadows: AgendaProTokens.keyPressDepth(pressed: false),
          ),
          child: Text(
            'Hoje',
            style: AgendaProTokens.typoStatusBar.copyWith(
              color: AppColors.secondaryText,
              fontWeight: FontWeight.w600,
              fontSize: 11.5,
              height: 1.2,
              letterSpacing: 0.4,
            ),
          ),
        ),
      ),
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
        AgendaSourceToggle(
          commercial: commercialSource,
          onChanged: onSourceChanged,
        ),
        AgendaViewModeToggle(value: viewMode, onChanged: onViewModeChanged),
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
      children: [_powerModule(), _goldAddButton()],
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
          // SEM `alignment`: dentro de um `Wrap` o alinhamento faria a tecla
          // reivindicar a largura inteira da linha (cada controle em uma linha
          // → cabeçalho inflado). A largura vem do próprio conteúdo.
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

  /// MASTER REFERENCE: a data é dita por extenso, em CAIXA MISTA e COM o ano
  /// — "Domingo, 15 de novembro de 2026". Não é um rótulo em caixa alta: na
  /// referência ela ocupa ~672×45px e é o maior elemento tipográfico da tela.
  String _displayDateLine(BuildContext context) {
    final base = date ?? DateTime.now();
    const weekDays = [
      'Segunda-feira',
      'Terça-feira',
      'Quarta-feira',
      'Quinta-feira',
      'Sexta-feira',
      'Sábado',
      'Domingo',
    ];
    const months = [
      'janeiro',
      'fevereiro',
      'março',
      'abril',
      'maio',
      'junho',
      'julho',
      'agosto',
      'setembro',
      'outubro',
      'novembro',
      'dezembro',
    ];
    final weekday = weekDays[base.weekday - 1];
    final month = months[base.month - 1];
    return '$weekday, ${base.day} de $month de ${base.year}';
  }
}
