import 'package:flutter/material.dart';

import '../agendapro_tokens.dart';
import '../models/agenda_occupancy.dart';
import 'agenda_day_sheet.dart';
import 'agenda_notebook_sheet.dart';

/// PAINEL DO DIA EM FORMATO DE CADERNO — referência aprovada
/// (`Mockup da Agenda OPPER PRO`, 1586×992).
///
/// A folha é medida na referência, não interpretada:
///
///   1. PÁGINA — papel quase preto com filete dourado, margem interna
///      esquerda de 62px e a ENCADERNAÇÃO DOURADA na LOMBADA ESQUERDA
///      (faixa contínua de 19px), com a folha crescendo para a direita;
///   2. CABEÇALHO — overline "AGENDA DO DIA" (13px, dourada) em y173, o DIA
///      em serif de 74px (tinta de 55px) em y214, "Quarta-feira" (21px) e o
///      mês/ano em dourado queimado (16px) ao lado; "Hoje" + chevrons à
///      direita;
///   3. RÉGUA — [AgendaDaySheet] com os rótulos de hora alinhados à direita
///      em x624 e as linhas começando em x650.
class AgendaNotebookDayPanel extends StatelessWidget {
  const AgendaNotebookDayPanel({
    super.key,
    required this.day,
    required this.items,
    required this.conflictIds,
    required this.onTapEvent,
    required this.onPreviousDay,
    required this.onNextDay,
    required this.onToday,
    this.now,
    this.emptyAction,
    this.eventCountLabel,
    this.scopeControls,
  });

  final DateTime day;
  final List<AgendaOccupancy> items;
  final Set<String> conflictIds;
  final void Function(AgendaOccupancy occupancy) onTapEvent;
  final VoidCallback onPreviousDay;
  final VoidCallback onNextDay;
  final VoidCallback onToday;
  final DateTime? now;
  final Widget? emptyAction;

  /// CONTAGEM DO DIA — contrato do produto ("contador do dia"), exibida como
  /// legenda discreta ao lado da overline. Ela não compete com a data: a
  /// hierarquia da referência (dia > dia da semana > mês) permanece intacta.
  /// Em dias vazios o chamador envia "Nenhum evento" e o rótulo não é
  /// desenhado — a folha já comunica o vazio no próprio corpo.
  final String? eventCountLabel;

  /// Seletor de escopo/fonte (OPERAÇÃO/LIFE + REAL/MASTER). Não existe na
  /// faixa de comando da referência: vive no espaço livre deste cabeçalho.
  final Widget? scopeControls;

  /// Margem interna da folha (tinta da overline em x572 com a página em x510).
  static const double _insetLeft = 96.0;
  static const double _insetTop = 29.0;
  static const double _insetRight = 52.0;
  static const double _insetBottom = 14.0;

  /// Margens COMPACTAS (celular). As medidas acima são da referência de
  /// 1586px: 96px à esquerda + 52px à direita consomem quase 40% de uma folha
  /// de 369px no iPhone e esmagavam o conteúdo numa tira. No compacto a
  /// lombada continua visível, mas ocupa só o necessário para as argolas.
  static const double _insetLeftCompact = 56.0;
  static const double _insetTopCompact = 26.0;
  static const double _insetRightCompact = 16.0;
  static const double _insetBottomCompact = 12.0;

  /// Largura da folha abaixo da qual a composição compacta entra em vigor.
  static const double _compactWidth = 520.0;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, outer) {
        final compact = outer.maxWidth < _compactWidth;
        return AgendaNotebookSheet(
          key: const Key('agenda_day_details'),
          borderAlpha: 0.30,
          radius: 6,
          padding: EdgeInsets.fromLTRB(
            compact ? _insetLeftCompact : _insetLeft,
            compact ? _insetTopCompact : _insetTop,
            compact ? _insetRightCompact : _insetRight,
            compact ? _insetBottomCompact : _insetBottom,
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final sheet = AgendaDaySheet(
                day: day,
                items: items,
                conflictIds: conflictIds,
                onTapEvent: onTapEvent,
                now: now,
                emptyAction: emptyAction,
              );
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: constraints.maxHeight.isFinite
                    ? MainAxisSize.max
                    : MainAxisSize.min,
                children: [
                  _header(compact: compact),
                  SizedBox(height: compact ? 14 : 22),
                  if (constraints.maxHeight.isFinite)
                    Expanded(child: sheet)
                  else
                    SizedBox(
                      height: AgendaDaySheet.fallbackHeight,
                      child: sheet,
                    ),
                ],
              );
            },
          ),
        );
      },
    );
  }

  /// CABEÇALHO DA FOLHA — duas linhas, como a referência:
  ///
  ///   1. overline "AGENDA DO DIA" à esquerda e o seletor de escopo à direita
  ///      (utilitário quieto, longe da data);
  ///   2. o DIA em serif grande + dia da semana + mês/ano, com "Hoje" e os
  ///      chevrons alinhados à BASE do numeral.
  ///
  /// A separação em duas linhas é o que impede a data de ser espremida em
  /// janelas médias: nenhum elemento é escondido e nada quebra em duas linhas.
  Widget _header({bool compact = false}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            const Flexible(
              child: Text(
                'AGENDA DO DIA',
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10.5,
                  height: 1.2,
                  fontWeight: FontWeight.w600,
                  color: AgendaProTokens.primaryAction,
                  letterSpacing: 2.0,
                  // Halo curto: na referência a overline é ouro sobre papel e
                  // a luz vaza 1px além da tinta.
                  shadows: [
                    Shadow(
                      color: Color(0x55E3B019),
                      blurRadius: 8,
                    ),
                  ],
                ),
              ),
            ),
            if (items.isNotEmpty && eventCountLabel != null) ...[
              const SizedBox(width: 14),
              Text(
                '•',
                style: TextStyle(
                  fontSize: 10,
                  height: 1.0,
                  color: AgendaProTokens.primaryAction.withValues(alpha: 0.55),
                ),
              ),
              const SizedBox(width: 10),
              Flexible(
                child: Text(
                  eventCountLabel!,
                  key: const Key('agenda_day_event_count'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 9.5,
                    height: 1.2,
                    fontWeight: FontWeight.w500,
                    letterSpacing: 1.1,
                    color: AgendaProTokens.textMuted.withValues(alpha: 0.95),
                  ),
                ),
              ),
            ],
            const Spacer(),
            if (scopeControls != null)
              // Encolhe antes de estourar: o controle continua acessível.
              Flexible(
                child: ExcludeSemantics(
                  child: MediaQuery.withNoTextScaling(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: scopeControls!,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        // No compacto a linha da data precisa CEDER: o numeral serif, o dia da
        // semana e a navegação (‹ Hoje ›) são todos de largura natural e, numa
        // folha de ~150px, estouravam a linha (69px no iPhone, 139px no
        // Android 360). Flexíveis com escala reduzem em vez de cortar — a
        // hierarquia da referência (dia > dia da semana > mês) permanece.
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Flexible(
              flex: compact ? 3 : 0,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: _dayNumber(compact: compact),
              ),
            ),
            SizedBox(width: compact ? 12 : 10),
            Expanded(
              flex: compact ? 4 : 1,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _weekday(day),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: compact ? 20 : 27,
                        height: 1.12,
                        fontWeight: FontWeight.w500,
                        color: AgendaProTokens.textPrimary.withValues(
                          alpha: 0.95,
                        ),
                        letterSpacing: 0.1,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      _monthAndYear(day),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: compact ? 13 : 16,
                        height: 1.2,
                        fontWeight: FontWeight.w400,
                        letterSpacing: 0.4,
                        // REFERÊNCIA: mês e ano são CINZA — o ouro da data
                        // pertence ao dia selecionado e à lombada.
                        color: AgendaProTokens.textMuted.withValues(
                          alpha: 0.95,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SizedBox(width: compact ? 8 : 14),
            Flexible(
              flex: compact ? 3 : 0,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _dayNav(),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// O DIA em serif de capa. No compacto o corpo cede para o numeral caber ao
  /// lado da navegação, sem perder a leitura de "data de capa".
  Widget _dayNumber({required bool compact}) {
    return Text(
      day.day.toString().padLeft(2, '0'),
      key: const Key('agenda_notebook_day_number'),
      style: TextStyle(
        fontFamily: 'Playfair Display',
        fontSize: compact ? 54 : 92,
        height: 0.98,
        fontWeight: FontWeight.w400,
        color: AgendaProTokens.textPrimary,
        letterSpacing: -0.5,
        // FIGURAS LINEARES: o Playfair do projeto traz figuras
        // oldstyle por padrão (dígitos na altura do x, ~0,53em). A
        // referência usa o número na altura das MAIÚSCULAS — é essa
        // troca que faz a data ler como data de capa.
        fontFeatures: const [FontFeature.liningFigures()],
      ),
    );
  }

  /// Navegação de DIA da folha: ‹ Hoje ›, com as medidas da referência.
  ///
  /// O "Hoje" é a ASSINATURA MANUSCRITA da referência: caligrafia dourada,
  /// solta sobre o papel (sem pílula, sem caixa), com os chevrons discretos
  /// ao lado. É o único gesto caligráfico da tela — por isso ele não ganha
  /// moldura: o contraste vem do ouro contra o preto.
  Widget _dayNav() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _navKey(
          key: const Key('agenda_previous_day_button'),
          icon: Icons.chevron_left,
          tooltip: 'Dia anterior',
          onPressed: onPreviousDay,
        ),
        const SizedBox(width: 4),
        _todayKey(),
        const SizedBox(width: 4),
        _navKey(
          key: const Key('agenda_next_day_button'),
          icon: Icons.chevron_right,
          tooltip: 'Próximo dia',
          onPressed: onNextDay,
        ),
      ],
    );
  }

  Widget _todayKey() {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: const Key('agenda_today_button'),
        onTap: onToday,
        borderRadius: BorderRadius.circular(AgendaProTokens.radiusPill),
        child: Padding(
          // Assinatura caligráfica: altura de tinta generosa e recuo mínimo —
          // a palavra respira sobre o papel em vez de viver numa tecla.
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
          child: Text(
            'Hoje',
            style: TextStyle(
              fontFamily: 'Great Vibes',
              fontSize: 21,
              height: 1.0,
              color: AgendaProTokens.primaryAction,
              // Sombra curta: dá o relevo de tinta metálica sobre o papel
              // escuro sem virar brilho decorativo.
              shadows: [
                Shadow(
                  color: AgendaProTokens.primaryAction.withValues(alpha: 0.30),
                  blurRadius: 9,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _navKey({
    required Key key,
    required IconData icon,
    required String tooltip,
    required VoidCallback onPressed,
  }) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: key,
          onTap: onPressed,
          borderRadius: BorderRadius.circular(AgendaProTokens.radiusPill),
          child: Container(
            width: 32,
            height: 32,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: AgendaProTokens.primaryAction.withValues(alpha: 0.28),
              ),
            ),
            child: Icon(
              icon,
              size: 18,
              color: AgendaProTokens.textSecondary,
            ),
          ),
        ),
      ),
    );
  }

  static String _weekday(DateTime day) {
    const names = [
      'Segunda-feira',
      'Terça-feira',
      'Quarta-feira',
      'Quinta-feira',
      'Sexta-feira',
      'Sábado',
      'Domingo',
    ];
    return names[day.weekday - 1];
  }

  static String _monthAndYear(DateTime day) {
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
    final month = months[day.month - 1];
    return '${month[0].toUpperCase()}${month.substring(1)} de ${day.year}';
  }
}
